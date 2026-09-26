"""Index supplied PNG archives and copy the three exact pilot images (stdlib only)."""
import argparse
import hashlib
import json
from pathlib import Path
import struct
import zipfile


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('archives', type=Path, nargs='+')
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[1]
    selected = json.loads((root / 'catalog/banner_pilot/scout_top_manifest.json').read_text())
    expected = {item['file']: item for item in selected}
    rows, found = [], set()
    for archive in sorted(args.archives):
        with zipfile.ZipFile(archive) as source:
            for entry in source.infolist():
                if entry.is_dir():
                    continue
                if entry.file_size > 32 * 1024 * 1024:
                    raise ValueError(f'Unexpected oversized image: {entry.filename}')
                data = source.read(entry)
                if data[:8] != b'\x89PNG\r\n\x1a\n' or data[12:16] != b'IHDR':
                    raise ValueError(f'Expected PNG: {entry.filename}')
                name = Path(entry.filename).name
                width, height = struct.unpack('>II', data[16:24])
                digest = hashlib.sha256(data).hexdigest()
                kind = ('scout_top' if 'scout_top' in name else
                        'weapon_top' if 'weapon_top' in name else
                        'announcement' if 'banner' in name else 'other')
                rows.append(dict(archive=archive.name, entry=entry.filename, name=name,
                                 kind=kind, width=width, height=height,
                                 sha256=digest, bytes=len(data)))
                if name in expected:
                    if digest != expected[name]['sha256']:
                        raise ValueError(f'Pilot image hash mismatch: {name}')
                    (root / 'catalog/banner_pilot' / name).write_bytes(data)
                    found.add(name)
    if found != set(expected):
        raise ValueError(f'Missing pilot images: {sorted(set(expected) - found)}')
    (root / 'catalog/extracted_art_index.json').write_text(json.dumps(rows, indent=2) + '\n')
    print(f'Indexed {len(rows)} PNG entries; verified {len(found)} pilot originals.')


if __name__ == '__main__':
    main()
