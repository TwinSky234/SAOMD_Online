"""Extract hash-pinned build-555 offline roster evidence; does not patch APKs."""
import argparse
import hashlib
import io
import json
import zipfile
from capstone import Cs, CS_ARCH_ARM64, CS_MODE_LITTLE_ENDIAN
from elftools.elf.elffile import ELFFile
from .trace_arm64_client import APK_SHA256


def inspect(path):
    raw = open(path, 'rb').read()
    if hashlib.sha256(raw).hexdigest() != APK_SHA256:
        raise ValueError('Only the supplied build-555 ARM64 split is supported')
    with zipfile.ZipFile(io.BytesIO(raw)) as archive:
        data = archive.read('lib/arm64-v8a/libcocos2dcpp.so')
    elf = ELFFile(io.BytesIO(data))
    reloc = {r['r_offset']: r['r_addend'] for r in elf.get_section_by_name('.rela.dyn').iter_relocations()
             if r['r_info_type'] == 1027}
    md = Cs(CS_ARCH_ARM64, CS_MODE_LITTLE_ENDIAN)

    def read(start, size):
        segment = next(s for s in elf.iter_segments() if s['p_type'] == 'PT_LOAD'
                       and s['p_vaddr'] <= start and start + size <= s['p_vaddr'] + s['p_filesz'])
        offset = start - segment['p_vaddr'] + segment['p_offset']
        return data[offset:offset + size]

    tables = []
    for slot, expected in [(0x21d58f0, 'character.bin'),
                           (0x21d5c00, 'character_max_level_rarity.bin'),
                           (0x21d5dc8, 'infinity_used_ids.bin')]:
        name = read(reloc[slot], 64).split(b'\0', 1)[0].decode('ascii')
        if name != 'data/' + expected:
            raise ValueError('Unexpected master table filename')
        tables.append({'pointer_slot': hex(slot), 'name': name,
                       'inferred_master_data_offset': hex(0x50 + ((slot - 0x21d58f0) // 8) * 16)})
    ranges = {
        'roster_selector': (0x12bde08, 0x12bdf04),
        'select_character_type': (0x12be078, 0x12be090),
        'identity_and_missing_master': (0x12be0f0, 0x12be174),
        'offline_level': (0x12be1c0, 0x12be208),
        'increment_only_after_success': (0x12bec1c, 0x12bec44),
        'max_level_formula': (0xc6f930, 0xc6f9a0),
        'character_master_lookup': (0xb31d04, 0xb31d20),
        'rarity_master_lookup': (0xc72e5c, 0xc72e78),
    }
    return {'apk_sha256': APK_SHA256, 'library_sha256': hashlib.sha256(data).hexdigest(),
            'scope': 'Static reconstruction evidence; table-offset mapping is an inference, not device verification',
            'tables': tables, 'disassembly': {
                name: [{'va': hex(i.address), 'mnemonic': i.mnemonic, 'operands': i.op_str}
                       for i in md.disasm(read(start, end - start), start)]
                for name, (start, end) in ranges.items()}}


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('apk')
    parser.add_argument('--output', required=True)
    args = parser.parse_args()
    with open(args.output, 'w') as output:
        json.dump(inspect(args.apk), output, indent=2)
        output.write('\n')
