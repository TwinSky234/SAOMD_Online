"""Trace actual build555 InitializeScene listener registration in an emulator.

Scene/event-manager, allocation and libc boundaries are isolated fixtures.
Actual registration instructions and static event/function pointers execute.
This never invokes game JNI, modifies a save, or posts a server acknowledgment.
"""
import argparse
import hashlib
import json
from pathlib import Path
import struct
from elftools.elf.elffile import ELFFile
from unicorn import Uc, UC_ARCH_ARM64, UC_MODE_ARM, UC_HOOK_CODE
from unicorn.arm64_const import UC_ARM64_REG_X0, UC_ARM64_REG_X1, UC_ARM64_REG_X2, UC_ARM64_REG_X3, UC_ARM64_REG_SP, UC_ARM64_REG_LR, UC_ARM64_REG_PC

PIN = '16a644657ea2f563145cc84427fdef892720b61f034413e02d61ed23e03de3c6'


def image(path):
    raw = path.read_bytes()
    if hashlib.sha256(raw).hexdigest() != PIN:
        raise ValueError('unexpected build555 engine')
    with path.open('rb') as stream:
        elf = ELFFile(stream)
        u = Uc(UC_ARCH_ARM64, UC_MODE_ARM)
        segments = [s for s in elf.iter_segments() if s['p_type'] == 'PT_LOAD']
        end = max(s['p_vaddr'] + s['p_memsz'] for s in segments)
        u.mem_map(0, (end + 4095) & ~4095)
        for s in segments:
            u.mem_write(s['p_vaddr'], s.data())
        u.mem_map(0x10000000, 0x1000000)
        for section in elf.iter_sections():
            if section['sh_type'] != 'SHT_RELA':
                continue
            symbols = elf.get_section(section['sh_link'])
            for row in section.iter_relocations():
                if row['r_info_type'] not in (1027, 1025, 1026):
                    continue
                sym = symbols.get_symbol(row['r_info_sym']) if row['r_info_sym'] else None
                value = row['r_addend'] + (sym['st_value'] if sym else 0)
                if sym and sym.name == '__stack_chk_guard':
                    value = 0x10001000
                u.mem_write(row['r_offset'], struct.pack('<Q', value))
        u.mem_write(0x10001000, struct.pack('<Q', 0x61b2c3d4))
    return u


def trace(path):
    u = image(path)
    scene, manager, sentinel = 0x10080000, 0x10090000, 0x10002000
    u.mem_write(scene, struct.pack('<Q', 0x2262310))
    u.reg_write(UC_ARM64_REG_X0, scene)
    u.reg_write(UC_ARM64_REG_SP, 0x10060000)
    u.reg_write(UC_ARM64_REG_LR, sentinel)
    heap = 0x10100000
    listeners, other_calls = [], set()

    def cstring(pointer):
        if not pointer:
            raise ValueError('null source string in emulation')
        return bytes(u.mem_read(pointer, 1024)).split(b'\0', 1)[0]

    def word(pointer):
        return struct.unpack('<Q', u.mem_read(pointer, 8))[0]

    def cppstring(pointer):
        first = u.mem_read(pointer, 1)[0]
        if first & 1:
            return bytes(u.mem_read(word(pointer + 16), word(pointer + 8))).decode()
        return bytes(u.mem_read(pointer + 1, first >> 1)).decode()

    def hook(uc, address, _size, _):
        nonlocal heap
        if address == sentinel:
            uc.emu_stop()
            return
        if 0xbe868c <= address < 0xbe9524:
            return
        x0, x1, x2 = [uc.reg_read(r) for r in (UC_ARM64_REG_X0, UC_ARM64_REG_X1, UC_ARM64_REG_X2)]
        result = 0
        if address in (0x97c200, 0x97f660):
            raise ValueError('native initialization hit failure/unwind: ' + hex(address))
        if address == 0xf955a4:
            result = manager
        elif address == 0x983540:
            result = len(cstring(x0))
        elif address == 0x971a90:
            if x2 > 4096:
                raise ValueError('unexpected string copy')
            uc.mem_write(x0, bytes(uc.mem_read(x1, x2)))
            result = x0
        elif address == 0x97aeb0:
            if x0 > 65536:
                raise ValueError('unexpected allocation')
            result = heap
            heap += (x0 + 15) & ~15
        elif address in (0xf958e8, 0xf95988):
            if x0 != manager or uc.reg_read(UC_ARM64_REG_X3) != scene:
                raise ValueError('unexpected event registration owner')
            listeners.append(dict(event=cppstring(x1), callback=hex(word(x2 + 8)),
                                  closure_words=[hex(word(x2 + n)) for n in (0, 8, 16, 24)],
                                  registration=hex(address)))
        else:
            other_calls.add(hex(address))
        uc.reg_write(UC_ARM64_REG_X0, result)
        uc.reg_write(UC_ARM64_REG_PC, uc.reg_read(UC_ARM64_REG_LR))
    u.hook_add(UC_HOOK_CODE, hook)
    u.emu_start(0xbe868c, sentinel + 4, count=30000)
    if not listeners or u.reg_read(UC_ARM64_REG_PC) != sentinel:
        raise ValueError('listener trace did not complete')
    return dict(scope='isolated-build555-startup-listener-registration', elf_sha256=PIN,
                listeners=listeners, stubbed_other_calls=sorted(other_calls),
                actual_server_callbacks_executed=False, account_state_changed=False)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('elf', type=Path)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    report = trace(args.elf)
    args.output.write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    print(json.dumps(report, indent=2))
