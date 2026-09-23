"""Reproduce selected build-555 ARM64 code evidence without modifying the APK.
Requires capstone==5.0.9 and pyelftools==0.33 (analysis tools only).
"""
import argparse
import hashlib
import io
import json
import struct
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
    'footer_touch_dispatch': (0x1176e44, 0x1176e9c),
    'feature_release_offline': (0xfc4fc0, 0xfc5020),
    'feature_lock_saved': (0xfc50e8, 0xfc519c),
    'feature_available': (0xdeffb4, 0xdefff4),
    'scene_available': (0xe80e30, 0xe80f3c),
    'scout_list_response': (0x1338560, 0x1338910),
    'lottery_info_parse': (0xc5e14c, 0xc5e250),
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
    def read_va(va, length):
        segment = next(s for s in elf.iter_segments() if s['p_type'] == 'PT_LOAD'
                       and s['p_vaddr'] <= va and va + length <= s['p_vaddr'] + s['p_filesz'])
        offset = va - segment['p_vaddr'] + segment['p_offset']
        return data[offset:offset + length]

    buttons = {}
    for tag in range(10, 26):
        pointer = reloc[0x21faf18 + tag * 8]
        buttons[str(tag)] = read_va(pointer, 128).split(b'\0', 1)[0].decode('ascii')
    release_ids = struct.unpack('<7I', read_va(0x1bac720, 28))
    mask_instruction = struct.unpack('<I', read_va(0xfc5010, 4))[0]
    if mask_instruction & 0xffe0001f != 0x52800009:
        raise ValueError('Offline feature mask instruction changed')
    mask = (mask_instruction >> 5) & 0xffff
    features = {
        'footer_button_tags': buttons,
        'scene_release_ids': {str(19 + i): value for i, value in enumerate(release_ids)},
        'offline_release_mask': hex(mask),
        'offline_release_ids_1_to_18': {
            str(i): bool(mask & (1 << (i - 1))) for i in range(1, 19)},
        'saved_lock_key_template': 'function_lock_{0}',
        'availability_rule': 'release check succeeds AND saved function lock is false; scene checks may impose additional restrictions',
        'equipment_scout': {'footer_tag': 22, 'release_id': release_ids[3],
                            'offline_release_allowed': bool(mask & (1 << (release_ids[3] - 1)))},
        'character_scout': {'footer_tag': 23,
                            'note': 'Do not apply the equipment release ID to this separate scene branch.'},
    }
    return {'apk_sha256': APK_SHA256, 'library_sha256': hashlib.sha256(data).hexdigest(),
            'scope': 'Static evidence only; no patched APK or device test.', 'drivers': drivers,
            'features': features, 'disassembly': windows}


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('apk')
    parser.add_argument('--output', required=True)
    args = parser.parse_args()
    with open(args.output, 'w') as output:
        json.dump(inspect(args.apk), output, indent=2)
        output.write('\n')
