"""Reproduce build-555 Scout footer lock evidence without modifying the client."""
import argparse
import hashlib
import io
import json
import struct
import zipfile
from capstone import Cs, CS_ARCH_ARM64, CS_MODE_LITTLE_ENDIAN
from elftools.elf.elffile import ELFFile
from .trace_arm64_client import APK_SHA256


def inspect(path):
    raw = open(path, 'rb').read()
    if hashlib.sha256(raw).hexdigest() != APK_SHA256:
        raise ValueError('Only the original build-555 ARM64 split is supported')
    with zipfile.ZipFile(io.BytesIO(raw)) as archive:
        data = archive.read('lib/arm64-v8a/libcocos2dcpp.so')
    elf = ELFFile(io.BytesIO(data))
    reloc = {r['r_offset']: r['r_addend'] for r in elf.get_section_by_name('.rela.dyn').iter_relocations()
             if r['r_info_type'] == 1027}

    def read(va, size):
        segment = next(s for s in elf.iter_segments() if s['p_type'] == 'PT_LOAD'
                       and s['p_vaddr'] <= va and va + size <= s['p_vaddr'] + s['p_filesz'])
        offset = va - segment['p_vaddr'] + segment['p_offset']
        return data[offset:offset + size]

    names = {tag: read(reloc[0x21faf18 + tag * 8], 80).split(b'\0', 1)[0].decode('ascii')
             for tag in range(10, 26)}
    if names[13] != 'button_home_shop' or names[23] != 'button_character_lottery':
        raise ValueError('Unexpected footer mapping')
    md = Cs(CS_ARCH_ARM64, CS_MODE_LITTLE_ENDIAN)
    ranges = {
        'footer_touch_callback': (0x1176e44, 0x1176e9c),
        'unconditional_scout_footer_lock': (0x1174668, 0x117474c),
        'footer_tag_remapping_and_scene_gate': (0xe7fe1c, 0xe7fe58),
        'scene_availability': (0xe80e30, 0xe80f3c),
        'empty_dummy_scout_handlers': (0x12c7790, 0x12c779c),
    }
    return {
        'apk_sha256': APK_SHA256,
        'library_sha256': hashlib.sha256(data).hexdigest(),
        'scope': 'Static evidence only; does not unlock Scout or implement draw callbacks',
        'footer_names': names,
        'scene_availability_jump_targets': {
            scene: hex(0xe80f3c + struct.unpack('<i', read(0xe80f3c + (scene - 11) * 4, 4))[0])
            for scene in range(11, 26)},
        'disassembly': {name: [{'va': hex(i.address), 'mnemonic': i.mnemonic, 'operands': i.op_str}
                               for i in md.disasm(read(start, end - start), start)]
                        for name, (start, end) in ranges.items()},
    }


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('apk')
    parser.add_argument('--output', required=True)
    args = parser.parse_args()
    result = inspect(args.apk)
    with open(args.output, 'w') as output:
        json.dump(result, output, indent=2)
        output.write('\n')
