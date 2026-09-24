"""Reproduce build-555 scout-to-character hydration evidence, without patching.

Run with the same analysis dependencies as tools.trace_arm64_client.
"""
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
    if reloc[0x21e7400] != 0xe249ec:
        raise ValueError('GameApi draw completion callback changed')
    md = Cs(CS_ARCH_ARM64, CS_MODE_LITTLE_ENDIAN)

    def window(start, end):
        segment = next(s for s in elf.iter_segments() if s['p_type'] == 'PT_LOAD'
                       and s['p_vaddr'] <= start and end <= s['p_vaddr'] + s['p_filesz'])
        offset = start - segment['p_vaddr'] + segment['p_offset']
        return [{'va': hex(i.address), 'mnemonic': i.mnemonic, 'operands': i.op_str}
                for i in md.disasm(data[offset:offset + end - start], start)]

    # The constructor called by the character branch installs this relocated
    # vtable; resolving its RTTI identifies the object without guessing by size.
    table = reloc[0x2489528]
    type_name_va = reloc[reloc[table + 8] + 8]
    segment = next(s for s in elf.iter_segments() if s['p_type'] == 'PT_LOAD'
                   and s['p_vaddr'] <= type_name_va < s['p_vaddr'] + s['p_filesz'])
    offset = type_name_va - segment['p_vaddr'] + segment['p_offset']
    type_name = data[offset:offset + 128].split(b'\0', 1)[0].decode('ascii')
    if type_name != 'N8l_client13UserCharacterE':
        raise ValueError('Unexpected scout character object type')
    return {
        'apk_sha256': APK_SHA256,
        'library_sha256': hashlib.sha256(data).hexdigest(),
        'scope': 'Static evidence only; incomplete character schema, no APK patch or device test',
        'draw_completion_callback': '0xe249ec',
        'character_hydrator': '0xc70dd4',
        'constructed_type_rtti': type_name,
        'fields': {
            'user_id': {'read': '0xc70e44', 'default': 'current character owner at +0x68', 'type': 'unverified 64-bit helper'},
            'id': {'read': '0xc70e7c', 'default': 'owned ID at +0x10', 'type': 'signed 32-bit'},
            'master_character_id': {'read': '0xc70ee0', 'default': 'current master ID', 'type': 'unsigned 32-bit'},
            'level': {'read': '0xc70f38', 'default': 'current level', 'type': 'signed 32-bit'},
        },
        'disassembly': {
            'retained_result_map': window(0x1335e98, 0x1335ef4),
            'owned_id_lookup': window(0xe24f20, 0xe24f70),
            'seed_identity_then_hydrate': window(0xe250ac, 0xe250ec),
            'hydrator_identity_and_level': window(0xc70df4, 0xc70f58),
        },
    }


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('apk')
    parser.add_argument('--output', required=True)
    args = parser.parse_args()
    report = inspect(args.apk)
    with open(args.output, 'w') as output:
        json.dump(report, output, indent=2)
        output.write('\n')
