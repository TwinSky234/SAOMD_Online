"""Execute the original name input configuration in isolated CPU emulators.

Runs the actual setup instructions and leaf setters from both pinned engines.
No game process, JNI platform instance, native profile, UI or server is used.
"""
import argparse
import hashlib
import json
from pathlib import Path
import struct
from elftools.elf.elffile import ELFFile
from unicorn import Uc, UC_ARCH_ARM, UC_ARCH_ARM64, UC_MODE_THUMB, UC_MODE_ARM, UC_HOOK_CODE
from unicorn.arm_const import UC_ARM_REG_R0, UC_ARM_REG_PC
from unicorn.arm64_const import UC_ARM64_REG_X0, UC_ARM64_REG_X1, UC_ARM64_REG_PC, UC_ARM64_REG_LR, UC_ARM64_REG_SP

PINS = {'original': 'dbbda2fdaf401fdf722347f2b6293ccfc7fd68604197b458c7c62bc3778c2b96',
        'offline': '16a644657ea2f563145cc84427fdef892720b61f034413e02d61ed23e03de3c6'}


def check(path, kind):
    raw = path.read_bytes()
    if hashlib.sha256(raw).hexdigest() != PINS[kind]:
        raise ValueError('unexpected game ELF: ' + kind)
    with path.open('rb') as stream:
        elf = ELFFile(stream)
        segments = [dict(s.header) for s in elf.iter_segments() if s['p_type'] == 'PT_LOAD']

    def read(va, size):
        segment = next(s for s in segments if s['p_vaddr'] <= va and va + size <= s['p_vaddr'] + s['p_filesz'])
        start = segment['p_offset'] + va - segment['p_vaddr']
        return raw[start:start + size]

    original = kind == 'original'
    emulator = Uc(UC_ARCH_ARM if original else UC_ARCH_ARM64, UC_MODE_THUMB if original else UC_MODE_ARM)
    start, end = (0xb10d80, 0xb10d98) if original else (0x13bdb44, 0x13bdb6c)
    setters = [0xcfe544, 0xcfe558, 0xcfe588] if original else [0x16da0a4, 0x16da0c4, 0x16da10c]
    pages = {address & ~0xfff for address in [start, *setters]}
    for page in pages:
        emulator.mem_map(page, 0x1000)
        emulator.mem_write(page, read(page, 0x1000))
    target = 0x10020000
    emulator.mem_map(target, 0x1000)
    emulator.reg_write(UC_ARM_REG_R0 if original else UC_ARM64_REG_X0, target)
    calls = []

    def observe(uc, address, _size, _):
        if address in setters:
            calls.append(hex(address))
    emulator.hook_add(UC_HOOK_CODE, observe)
    emulator.emu_start(start | (1 if original else 0), end, count=100)
    max_offset = 0x3cc if original else 0x590
    input_offset = 0x37c if original else 0x508
    maximum = struct.unpack('<I', emulator.mem_read(target + max_offset, 4))[0]
    mode = struct.unpack('<I', emulator.mem_read(target + input_offset, 4))[0]
    if maximum != 10 or mode != 6 or calls != list(map(hex, setters)):
        raise AssertionError('native name configuration does not match evidence')
    report = dict(elf_sha256=PINS[kind], block=[hex(start), hex(end)], setters=calls,
                configured_maximum=maximum, input_mode_raw=mode,
                maximum_object_offset=hex(max_offset),
                limit_scope='EditBox configuration; Unicode counting and server validation not certified',
                native_ui_rendered=False, account_state_changed=False)
    if not original:
        cases = []
        for name in ['Alice', 'abcdefghij', 'abcdefghijk', '\u6850\u4eba', '\U0001f600' * 10, '\U0001f600' * 11, 'e\u0301']:
            u = Uc(UC_ARCH_ARM64, UC_MODE_ARM)
            for page in (0x13be000, 0x181a000, 0x1847000, 0x1cf5000, 0x1cf6000, 0x971000, 0x983000):
                u.mem_map(page, 0x1000)
                u.mem_write(page, read(page, 0x1000))
            u.mem_map(0x10000000, 0x40000)
            sp, string, text = 0x10010000, 0x10020000, 0x10021000
            encoded = name.encode('utf-8')
            if len(encoded) <= 22:
                u.mem_write(string, bytes([len(encoded) << 1]) + encoded + b'\0')
            else:
                u.mem_write(string, struct.pack('<QQQ', 0x101, len(encoded), text))
                u.mem_write(text, encoded + b'\0')
            state = {}
            def hook(uc, address, _size, _):
                if address == 0x971f40:
                    # Resolve the imported, ELF-defined getUTF8StringLength;
                    # its real validator and byte-skip table run unchanged.
                    uc.reg_write(UC_ARM64_REG_PC, 0x1847dd4)
                elif address == 0x983540:
                    pointer = uc.reg_read(UC_ARM64_REG_X0)
                    length = bytes(uc.mem_read(pointer, 256)).index(0)
                    uc.reg_write(UC_ARM64_REG_X0, length)
                    uc.reg_write(UC_ARM64_REG_PC, uc.reg_read(UC_ARM64_REG_LR))
                elif address in (0x13be810, 0x13be7ec):
                    state['count'] = uc.reg_read(UC_ARM64_REG_X0)
                    state['length_accepted'] = address == 0x13be810
                    uc.emu_stop()
            u.hook_add(UC_HOOK_CODE, hook)
            u.reg_write(UC_ARM64_REG_SP, sp)
            u.reg_write(UC_ARM64_REG_X1, string)
            u.emu_start(0x13be7dc, 0x13be814, count=10000)
            if state != dict(count=len(name), length_accepted=len(name) <= 10):
                raise AssertionError('native UTF-8 length check differs')
            cases.append(dict(utf8_bytes=len(encoded), expected_codepoints=len(name), **state))
        report['utf8_length_branch_cases'] = cases
        report['limit_scope'] = 'Native UTF-8 codepoint count and <=10 branch verified; server filtering and full submit callback remain unverified'
    return report


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--original', type=Path, required=True)
    parser.add_argument('--offline', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    report = {kind: check(getattr(args, kind), kind) for kind in PINS}
    args.output.write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    print(json.dumps(report, indent=2))
