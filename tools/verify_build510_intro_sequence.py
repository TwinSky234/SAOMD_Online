"""Execute the original 2.4.0 ARMv7 intro dispatcher with isolated boundaries.

Only the original dispatcher executes. Event delivery, saved-step lookup and
game-stage selection are recorded fixtures. No native clear flag is changed.
"""
import argparse
import hashlib
import io
import json
from pathlib import Path
import struct
import zipfile
from elftools.elf.elffile import ELFFile
from unicorn import Uc, UC_ARCH_ARM, UC_MODE_THUMB, UC_HOOK_CODE
from unicorn.arm_const import UC_ARM_REG_R0, UC_ARM_REG_R1, UC_ARM_REG_SP, UC_ARM_REG_LR, UC_ARM_REG_PC
from audit_online_feature_surface import APK_SHA, ELF_SHA, ELF_ENTRY


def verify(apk):
    with apk.open('rb') as stream:
        if hashlib.file_digest(stream, 'sha256').hexdigest() != APK_SHA:
            raise ValueError('unexpected original APK')
    with zipfile.ZipFile(apk) as archive:
        raw = archive.read(ELF_ENTRY)
    if hashlib.sha256(raw).hexdigest() != ELF_SHA:
        raise ValueError('unexpected original ARMv7 engine')
    elf = ELFFile(io.BytesIO(raw))
    segments = [s for s in elf.iter_segments() if s['p_type'] == 'PT_LOAD']
    u = Uc(UC_ARCH_ARM, UC_MODE_THUMB)
    end = max(s['p_vaddr'] + s['p_memsz'] for s in segments)
    u.mem_map(0, (end + 4095) & ~4095)
    for segment in segments:
        u.mem_write(segment['p_vaddr'], segment.data())
    u.mem_map(0x10000000, 0x1000000)
    for section in elf.iter_sections():
        if section['sh_type'] != 'SHT_REL':
            continue
        symbols = elf.get_section(section['sh_link'])
        for relocation in section.iter_relocations():
            if relocation['r_info_sym']:
                symbol = symbols.get_symbol(relocation['r_info_sym'])
                if symbol.name == '__stack_chk_guard':
                    u.mem_write(relocation['r_offset'], struct.pack('<I', 0x10001000))
                elif relocation['r_info_type'] in (21, 22) and symbol['st_value']:
                    u.mem_write(relocation['r_offset'], struct.pack('<I', symbol['st_value']))
    u.mem_write(0x10001000, struct.pack('<I', 0x61b2c3d4))
    manager, sentinel = 0x10080000, 0x10002000
    u.mem_write(manager + 0xc, struct.pack('<I', 1))
    rows, current = [], None

    def hook(cpu, address, size, user):
        if address == sentinel:
            cpu.emu_stop()
            return
        if 0x7bc414 <= address < 0x7bc528:
            return
        r0, r1 = cpu.reg_read(UC_ARM_REG_R0), cpu.reg_read(UC_ARM_REG_R1)
        result = 0
        if address == 0x8806d0:
            result = current['step']
        elif address == 0x709c34:
            result = 0x10090000
        elif address == 0x70a8d4:
            current['selected_stage_ids'].append(r1)
        elif address == 0x599be8:
            data = bytes(cpu.mem_read(r0, 12))
            current['events'].append({'kind': data[0], 'payload': list(struct.unpack('<II', data[4:12]))})
        elif address == 0x7bc09c:
            current['requests_tutorial_clear'] = True
        else:
            raise ValueError('unmodeled original dispatcher boundary ' + hex(address))
        cpu.reg_write(UC_ARM_REG_R0, result)
        cpu.reg_write(UC_ARM_REG_PC, cpu.reg_read(UC_ARM_REG_LR))

    u.hook_add(UC_HOOK_CODE, hook)
    for step in range(8):
        current = {'step': step, 'events': [], 'selected_stage_ids': [], 'requests_tutorial_clear': False}
        u.reg_write(UC_ARM_REG_R0, manager)
        u.reg_write(UC_ARM_REG_SP, 0x10060000)
        u.reg_write(UC_ARM_REG_LR, sentinel | 1)
        u.emu_start(0x7bc415, sentinel, count=2000)
        if u.reg_read(UC_ARM_REG_PC) != sentinel:
            raise ValueError('original dispatcher did not return')
        rows.append(current)
    return {'scope': 'original-build510-intro-dispatch-cpu-fixture',
            'original_apk_sha256': APK_SHA, 'original_armv7_sha256': ELF_SHA,
            'dispatcher_rva': '0x7bc414', 'steps': rows,
            'limits': ['Event consumers and server clear response are outside this fixture.',
                       'Menu target numbers are not screen names until their consumer is traced.',
                       'This does not execute a live tutorial or mark a main-story quest complete.'],
            'device_writes': 0, 'account_writes': 0}


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--apk', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    proof = verify(args.apk)
    with args.output.open('x', encoding='utf-8') as stream:
        json.dump(proof, stream, indent=2)
        stream.write('\n')
    print(json.dumps(proof, indent=2))
