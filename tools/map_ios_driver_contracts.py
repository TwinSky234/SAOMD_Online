"""Recover driver-slot identities through original iOS callback RTTI references.

Read-only static evidence. Never treat a same-index Android slot as sufficient
proof: require a named RealDriver closure referenced by the iOS method itself.
"""
import argparse
import bisect
import hashlib
import json
from pathlib import Path
import re
import struct
import lief
from capstone import Cs, CS_ARCH_ARM64, CS_MODE_LITTLE_ENDIAN


def recover(path):
    raw = path.read_bytes()
    assert hashlib.sha256(raw).hexdigest() == '30e8c558f98cb9aa59d932324c10f21e8349ecc051e716edbc0d7820f7dd1d3e'
    module = lief.MachO.parse(str(path)).at(0)
    base = module.imagebase
    segments = [s for s in module.segments if s.file_size]
    text = next(s for s in module.sections if s.name == '__text')

    def va(off):
        s = next(s for s in segments if s.file_offset <= off < s.file_offset + s.file_size)
        return s.virtual_address + off - s.file_offset

    def off(address):
        s = next(s for s in segments if s.virtual_address <= address < s.virtual_address + s.file_size)
        return s.file_offset + address - s.virtual_address

    names = {}
    for m in re.finditer(rb'[ -~]{8,}', raw):
        value = m.group().decode('ascii')
        if 'RealDriver' in value or 'GameApi' in value or value == 'N8l_client11DummyDriverE':
            names[va(m.start())] = value
    words = {}
    references = {}
    for segment in segments:
        if segment.name not in ['__DATA', '__DATA_CONST']:
            continue
        data = raw[segment.file_offset:segment.file_offset + segment.file_size]
        for i in range(0, len(data) - 7, 8):
            address, value = segment.virtual_address + i, struct.unpack_from('<Q', data, i)[0]
            words[address] = value
            references.setdefault(value, []).append(address)
    typeinfos = {p - 8: name for value, name in names.items() for p in references.get(value, [])}
    tables = {}
    for info, name in typeinfos.items():
        for p in references.get(info, []):
            if words.get(p - 8) == 0:
                tables[p + 8] = name
    drivers = {}
    for name in ['RealDriver', 'DummyDriver']:
        point = next(p for p, value in tables.items() if value == f'N8l_client{len(name)}{name}E')
        methods = []
        while text.virtual_address <= words.get(point + len(methods) * 8, 0) < text.virtual_address + text.size:
            methods.append(words[point + len(methods) * 8])
        drivers[name] = (point, methods)
    assert len(drivers['RealDriver'][1]) == len(drivers['DummyDriver'][1]) == 199
    parents = {name: words[words[point - 8] + 16] for name, (point, _) in drivers.items()}
    assert parents['RealDriver'] == parents['DummyDriver'], 'Drivers do not share an original base class'
    parent_name_at = off(words[parents['RealDriver'] + 8])
    parent_name = raw[parent_name_at:parent_name_at + 128].split(b'\0', 1)[0].decode('ascii')
    assert parent_name == 'N8l_client10BaseDriverE', parent_name
    functions = next(c for c in module.commands if isinstance(c, lief.MachO.FunctionStarts)).functions
    starts = [base + n for n in functions]
    cs = Cs(CS_ARCH_ARM64, CS_MODE_LITTLE_ENDIAN)
    cs.detail = True
    rows = []
    for slot, address in enumerate(drivers['RealDriver'][1]):
        end = starts[bisect.bisect_right(starts, address)]
        registers, evidence = {}, []
        for insn in cs.disasm(raw[off(address):off(address) + end - address], address):
            parts = insn.op_str.split(', ')
            updates = {}
            if insn.mnemonic == 'adrp':
                updates[parts[0]] = int(parts[1].lstrip('#'), 0)
            elif insn.mnemonic == 'add' and len(parts) == 3 and parts[1] in registers and parts[2].startswith('#'):
                target = registers[parts[1]] + int(parts[2][1:], 0)
                updates[parts[0]] = target
                if target in tables and 'RealDriver' in tables[target] and '__function' in tables[target]:
                    evidence.append(dict(instruction=hex(insn.address - base), callback_vtable=hex(target - base), rtti=tables[target]))
            elif insn.mnemonic == 'mov' and len(parts) == 2 and parts[1] in registers:
                updates[parts[0]] = registers[parts[1]]
            for reg in insn.regs_access()[1]:
                registers.pop(cs.reg_name(reg), None)
            if insn.mnemonic in ['bl', 'blr']:
                for n in range(19):
                    registers.pop(f'x{n}', None)
            registers.update(updates)
        methods = sorted(set(item['rtti'][m.end():m.end() + int(m.group(1))]
                             for item in evidence for m in re.finditer(r'RealDriver(\d+)', item['rtti'])))
        rows.append(dict(slot=slot, real_driver=hex(address - base),
                         dummy_driver=hex(drivers['DummyDriver'][1][slot] - base),
                         methods=methods, evidence=evidence,
                         confidence='named-closure-reference' if len(methods) == 1 else 'ambiguous' if evidence else 'unresolved'))
    callbacks = []
    for point, name in tables.items():
        if '__function' not in name:
            continue
        owner = 'GameApi' if 'l_client7GameApi' in name else 'RealDriver'
        match = re.search(owner + r'(\d+)', name)
        if not match:
            continue
        methods = [words.get(point + index * 8, 0) for index in [2, 5, 6]]
        if not all(text.virtual_address <= addr < text.virtual_address + text.size for addr in methods):
            continue
        callbacks.append(dict(owner=owner, method=name[match.end():match.end() + int(match.group(1))],
                              vtable=hex(point - base), clone=hex(methods[0] - base),
                              destroy=hex(methods[1] - base), invoke=hex(methods[2] - base), rtti=name))
    return dict(native_sha256=hashlib.sha256(raw).hexdigest(), native_build=609,
                shared_driver_base_rtti=parent_name,
                rows=rows, resolved_slots=sum(bool(r['evidence']) for r in rows),
                total_slots=len(rows), callbacks=callbacks, runtime_validated=False)


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('binary', type=Path)
    p.add_argument('--out', type=Path, required=True)
    a = p.parse_args()
    result = recover(a.binary)
    a.out.write_text(json.dumps(result, indent=2) + '\n')
    print(json.dumps({'resolved_slots': result['resolved_slots'], 'total_slots': result['total_slots'],
                      'unambiguous_slots': sum(r['confidence'] == 'named-closure-reference' for r in result['rows'])}))
