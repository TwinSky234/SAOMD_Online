"""Run the actual ARM64 iOS Gum hook-table reader in Unicorn.

The only modeled external call is libc bsearch; its stride comes from the real
compiled reader, not this fixture. Reproduces the Windows24/iOS20 lookup failure.
"""
import argparse
import hashlib
import json
from pathlib import Path
import struct
import lief
from capstone import Cs, CS_ARCH_ARM64, CS_MODE_LITTLE_ENDIAN
from unicorn import Uc, UC_ARCH_ARM64, UC_MODE_ARM, UC_HOOK_CODE
from unicorn.arm64_const import UC_ARM64_REG_X0, UC_ARM64_REG_X1, UC_ARM64_REG_X2, UC_ARM64_REG_X3, UC_ARM64_REG_X17, UC_ARM64_REG_X30, UC_ARM64_REG_SP, UC_ARM64_REG_PC
from normalize_ios_graft import normalize


def check(bridge_path, graft_path, offsets=None):
    offsets=sorted(offsets or [0x140858,0x32a320])
    module = lief.MachO.parse(str(bridge_path)).at(0)
    reader = next(s.value for s in module.symbols if s.name == '_gum_claim_hook_if_found_in_pair')
    code = bytes(module.get_content_from_virtual_address(reader, 192))
    cs = Cs(CS_ARCH_ARM64, CS_MODE_LITTLE_ENDIAN)
    call = next(int(i.op_str.lstrip('#'), 0) for i in cs.disasm(code, reader) if i.mnemonic == 'bl')
    original = Path(graft_path).read_bytes()
    fixed, reports = normalize(original, offsets)
    graft = lief.MachO.parse(str(graft_path)).at(0)
    segment = next(s for s in graft.segments if s.name.startswith('__FRIDA_DATA'))
    results = []
    for variant, raw in [('windows24', original), ('darwin20', fixed)]:
        table = raw[segment.file_offset:segment.file_offset + 32 + len(offsets)*24]
        for offset in offsets:
            u = Uc(UC_ARCH_ARM64, UC_MODE_ARM)
            image, data, stack = 0x10000000, 0x30000000, 0x70000000
            # The linked libc stub can move beyond 2 MB as the bridge grows.
            # Map its actual address as well as the reader before intercepting
            # the external call; Unicorn fetches the page before code hooks.
            image_size=(max(reader+len(code),call+4,0x200000)+4095)&~4095
            u.mem_map(image, image_size)
            u.mem_map(data, 0x10000)
            u.mem_map(stack, 0x10000)
            u.mem_write(image + reader, code)
            details, op, ctx, header = data, data + 0x100, data + 0x200, data + 0x1000
            u.mem_write(header, table)
            u.mem_write(details, struct.pack('<QQQI4xQI4x', 0x50000000, header, header + 32, len(offsets), 0, 0))
            u.mem_write(op, struct.pack('<QII', ctx, offset, 0))
            u.reg_write(UC_ARM64_REG_X0, details)
            u.reg_write(UC_ARM64_REG_X1, op)
            u.reg_write(UC_ARM64_REG_SP, stack + 0xf000)
            stop = image + 0x1ff000
            u.reg_write(UC_ARM64_REG_X30, stop)
            observed_stride = []

            def external(machine, address, size, _):
                if address == image + call:
                    keyp = machine.reg_read(UC_ARM64_REG_X0)
                    rows = machine.reg_read(UC_ARM64_REG_X1)
                    count = machine.reg_read(UC_ARM64_REG_X2)
                    stride = machine.reg_read(UC_ARM64_REG_X3)
                    observed_stride.append(stride)
                    key = struct.unpack('<I', machine.mem_read(keyp, 4))[0]
                    lo, hi, match = 0, count, 0
                    while lo < hi:
                        mid = (lo + hi) // 2
                        value = struct.unpack('<I', machine.mem_read(rows + mid * stride, 4))[0]
                        if value == key:
                            match = rows + mid * stride
                            break
                        if value < key:
                            lo = mid + 1
                        else:
                            hi = mid
                    machine.reg_write(UC_ARM64_REG_X0, match)
                    machine.reg_write(UC_ARM64_REG_PC, machine.reg_read(UC_ARM64_REG_X30))

            u.hook_add(UC_HOOK_CODE, external)
            u.emu_start(image + reader, stop, count=1000)
            found = struct.unpack('<I', u.mem_read(op + 12, 4))[0] == 1
            if variant=='darwin20' or len(offsets)==2:
                assert found == (variant == 'darwin20'), (variant, offset, found)
            assert observed_stride == [20], observed_stride
            if found and variant=='darwin20':
                index = offsets.index(offset)
                assert struct.unpack('<Q', u.mem_read(header + 32 + index * 20 + 12, 8))[0] == ctx
                trampoline = struct.unpack('<I', u.mem_read(header + 32 + index * 20 + 4, 4))[0]
                assert struct.unpack('<Q', u.mem_read(ctx + 0x38, 8))[0] == 0x50000000 + trampoline
            elif found:
                # A larger wrong-stride table can accidentally find an early
                # row, but writes its context into the wrong host ABI field.
                assert struct.unpack('<Q',u.mem_read(header+32+offsets.index(offset)*24+16,8))[0]!=ctx
            results.append(dict(layout=variant, offset=hex(offset), reader_stride=observed_stride[0], found=found))
    trampolines = []
    for index, offset in enumerate(offsets):
        for phase in ['enter', 'leave']:
            u = Uc(UC_ARCH_ARM64, UC_MODE_ARM)
            base = graft.imagebase
            u.mem_map(base, 0x2000000)
            for seg in graft.segments:
                if seg.file_size:
                    u.mem_write(seg.virtual_address, fixed[seg.file_offset:seg.file_offset + seg.file_size])
            u.mem_map(0x60000000, 0x1000)
            u.mem_map(0x70000000, 0x10000)
            record = segment.virtual_address + 32 + index * 20
            trampoline, flags = struct.unpack('<II', u.mem_read(record + 4, 8))
            u.mem_write(record + 8, struct.pack('<I', flags | 1))
            marker = 0x30000200 + index * 0x100
            u.mem_write(record + 12, struct.pack('<Q', marker))
            u.mem_write(segment.virtual_address + 16, struct.pack('<QQ', 0x60000000, 0x60000000))
            u.reg_write(UC_ARM64_REG_SP, 0x7000f000)
            start = base + offset if phase == 'enter' else base + trampoline + 20
            u.emu_start(start, 0x60000000, count=20)
            assert u.reg_read(UC_ARM64_REG_X17) == marker, (offset, phase)
            trampolines.append(dict(offset=hex(offset), phase=phase, context_delivered=True))
    return dict(verification='actual-compiled-iOS-reader',
                bridge_sha256=hashlib.sha256(Path(bridge_path).read_bytes()).hexdigest(),
                original_graft_sha256=hashlib.sha256(original).hexdigest(),
                normalized_graft_sha256=hashlib.sha256(fixed).hexdigest(),
                cases=results, trampoline_cases=trampolines, normalization=reports,
                device_verified=False)


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--bridge', type=Path, required=True)
    p.add_argument('--graft', type=Path, required=True)
    p.add_argument('--out', type=Path, required=True)
    p.add_argument('--photon-runtime',action='store_true')
    a = p.parse_args()
    if a.photon_runtime:
        from prepare_ios_photon_hooks import HOOKS
        offsets=list(HOOKS.values())
    else:offsets=None
    report = check(a.bridge, a.graft, offsets)
    a.out.write_text(json.dumps(report, indent=2) + '\n')
    print(json.dumps(report, indent=2))
