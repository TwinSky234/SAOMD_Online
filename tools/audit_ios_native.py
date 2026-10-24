"""Read-only ARM64 Mach-O inventory for the iOS port; never patches an IPA.

Reports image-relative addresses, function starts, and RTTI/vtable candidates.
Candidates are static analysis leads, not validated hook addresses.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import struct


def audit(raw: bytes) -> dict:
    if raw[:4] != bytes.fromhex('cffaedfe'):
        raise ValueError('Expected a thin little-endian ARM64 Mach-O')
    header = struct.unpack_from('<8I', raw)
    if header[1] != 0x100000c:
        raise ValueError('Expected ARM64')
    cursor = 32
    segments, sections, encryption, starts = [], [], [], []
    for _ in range(header[4]):
        cmd, size = struct.unpack_from('<II', raw, cursor)
        if size < 8 or cursor + size > len(raw):
            raise ValueError('Invalid load command')
        if cmd == 0x19:
            name, va, vsize, off, fsize, _, _, count, _ = struct.unpack_from('<16sQQQQIIII', raw, cursor + 8)
            name = name.rstrip(b'\0').decode()
            segments.append(dict(name=name, va=va, size=vsize, offset=off, file_size=fsize))
            for i in range(count):
                sec = struct.unpack_from('<16s16sQQIIIIIIII', raw, cursor + 72 + i * 80)
                sections.append(dict(name=sec[0].rstrip(b'\0').decode(), segment=name, va=sec[2], size=sec[3], offset=sec[4]))
        elif cmd == 0x2c:
            off, length, cryptid = struct.unpack_from('<III', raw, cursor + 8)
            encryption.append(dict(offset=off, size=length, cryptid=cryptid))
        elif cmd == 0x26:
            off, length = struct.unpack_from('<II', raw, cursor + 8)
            starts.append((off, length))
        cursor += size
    text = next(s for s in segments if s['name'] == '__TEXT')
    base = text['va']
    code = next(s for s in sections if s['name'] == '__text')

    def to_va(off):
        for s in segments:
            if s['offset'] <= off < s['offset'] + s['file_size']:
                return s['va'] + off - s['offset']
        raise ValueError('Unmapped file offset')

    def pointers_to(address):
        needle = struct.pack('<Q', address)
        pos = raw.find(needle)
        while pos != -1:
            if pos % 8 == 0:
                yield pos
            pos = raw.find(needle, pos + 1)

    functions = []
    for off, length in starts:
        delta, shift, address = 0, 0, base
        for byte in raw[off:off + length]:
            delta |= (byte & 127) << shift
            if byte & 128:
                shift += 7
                continue
            if delta == 0:
                break
            address += delta
            functions.append(address - base)
            delta, shift = 0, 0
    rtti = []
    for name in ['N8l_client10RealDriverE', 'N8l_client7GameApiE', 'N8l_client9TownSceneE', 'N8l_client10StartSceneE']:
        nameoff = raw.find(name.encode() + b'\0')
        if nameoff < 0:
            continue
        for nameptr in pointers_to(to_va(nameoff)):
            # Itanium type_info: vptr followed by name pointer.
            typeinfo_va = to_va(nameptr - 8)
            for reference in pointers_to(typeinfo_va):
                if reference < 8 or struct.unpack_from('<q', raw, reference - 8)[0] != 0:
                    continue
                methods = []
                at = reference + 8
                while at + 8 <= len(raw):
                    target = struct.unpack_from('<Q', raw, at)[0]
                    if not code['va'] <= target < code['va'] + code['size']:
                        break
                    methods.append(hex(target - base))
                    at += 8
                if methods:
                    rtti.append(dict(type=name, typeinfo=hex(typeinfo_va - base), vtable=hex(to_va(reference + 8) - base), methods=methods))
    return dict(sha256=hashlib.sha256(raw).hexdigest(), image_base=hex(base), encryption=encryption,
                function_start_count=len(functions), function_starts=[hex(x) for x in functions],
                segments=segments, sections=sections, rtti_candidates=rtti,
                warning='Static candidates only. No ABI or on-device hook validation performed.')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('binary', type=Path)
    parser.add_argument('--out', type=Path, required=True)
    args = parser.parse_args()
    report = audit(args.binary.read_bytes())
    args.out.write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    print(json.dumps(dict(sha256=report['sha256'], encryption=report['encryption'],
                         function_start_count=report['function_start_count'],
                         tables=[dict(type=t['type'], vtable=t['vtable'], slots=len(t['methods']))
                                 for t in report['rtti_candidates']]), indent=2))
