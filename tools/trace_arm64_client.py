"""Reproduce selected build-555 ARM64 code evidence without modifying the APK.
Requires capstone==5.0.9 and pyelftools==0.33 (analysis tools only).
"""
import argparse
import hashlib
import io
import json
import zipfile
from capstone import Cs, CS_ARCH_ARM64, CS_MODE_LITTLE_ENDIAN
from elftools.elf.elffile import ELFFile

APK_SHA256 = '3bca0af7d4ef762ca7059a4acabd41add75501cf466a3e7ce3c1d8a68ec633e8'
WINDOWS = {
    'offline_predicate': (0xba3f5c, 0xba3f64),
    'driver_selection': (0xdce258, 0xdce2bc),
    'adjust_offline_bridge': (0xb3da98, 0xb3db10),
    'scout_list_builder': (0xdecce0, 0xdece50),
    'scout_draw_builder': (0xded2d8, 0xded4e0),
    'dummy_scout_methods': (0x12c7790, 0x12c779c),
    'function_lock_parse': (0x13387d0, 0x1338860),
}


def inspect(path):
    raw = open(path, 'rb').read()
    if hashlib.sha256(raw).hexdigest() != APK_SHA256:
        raise ValueError('Different APK: fixed addresses are only verified for the supplied ARM64 split.')
    with zipfile.ZipFile(io.BytesIO(raw)) as archive:
        data = archive.read('lib/arm64-v8a/libcocos2dcpp.so')
    elf = ELFFile(io.BytesIO(data))
    reloc = {r['r_offset']: r['r_addend'] for r in elf.get_section_by_name('.rela.dyn').iter_relocations()
             if r['r_info_type'] == 1027}
    drivers = {}
    for name, string_va in [('RealDriver', 0x1c28c10), ('DummyDriver', 0x1c27aa0)]:
        typeinfos = [p - 8 for p, value in reloc.items() if value == string_va]
        tables = [p + 8 for p, value in reloc.items() if value in typeinfos]
        if len(tables) != 1:
            raise ValueError('Ambiguous driver RTTI/vtable layout')
        table = tables[0]
        drivers[name] = {'vtable_address_point': hex(table), 'slots': {
            hex(slot): hex(reloc[table + slot]) for slot in (0x298, 0x2a0, 0x2a8, 0x2c8)}}
    disassembler = Cs(CS_ARCH_ARM64, CS_MODE_LITTLE_ENDIAN)
    windows = {}
    for name, (start, end) in WINDOWS.items():
        segment = next(s for s in elf.iter_segments() if s['p_type'] == 'PT_LOAD'
                       and s['p_vaddr'] <= start and end <= s['p_vaddr'] + s['p_filesz'])
        offset = start - segment['p_vaddr'] + segment['p_offset']
        windows[name] = [{'va': hex(i.address), 'mnemonic': i.mnemonic, 'operands': i.op_str}
                         for i in disassembler.disasm(data[offset:offset + end - start], start)]
    assert [i['mnemonic'] for i in windows['dummy_scout_methods']] == ['ret'] * 3
    return {'apk_sha256': APK_SHA256, 'library_sha256': hashlib.sha256(data).hexdigest(),
            'scope': 'Static evidence only; no patched APK or device test.', 'drivers': drivers, 'disassembly': windows}


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('apk')
    parser.add_argument('--output', required=True)
    args = parser.parse_args()
    with open(args.output, 'w') as output:
        json.dump(inspect(args.apk), output, indent=2)
        output.write('\n')
