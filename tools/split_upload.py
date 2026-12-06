"""Split a large APK/ZIP into verified 20 MiB pieces; join without extracting it."""
import argparse
import hashlib
import json
import os
import tempfile
from pathlib import Path

CHUNK_BYTES = 20 * 1024 * 1024


def split(source, directory):
    source, directory = Path(source), Path(directory)
    # Exclusive directory creation prevents overwriting an earlier upload set.
    directory.mkdir(parents=True, exist_ok=False)
    whole = hashlib.sha256()
    parts, total = [], 0
    with source.open('rb') as stream:
        while data := stream.read(CHUNK_BYTES):
            name = f'part-{len(parts) + 1:05d}.bin'
            (directory / name).write_bytes(data)
            whole.update(data); total += len(data)
            parts.append({'name': name, 'bytes': len(data), 'sha256': hashlib.sha256(data).hexdigest()})
    manifest = {'format': 'saomd-upload-parts-v1', 'original_name': source.name,
                'bytes': total, 'sha256': whole.hexdigest(), 'parts': parts}
    (directory / 'manifest.json').write_text(json.dumps(manifest, indent=2) + '\n')
    return manifest


def join(directory, destination):
    directory, destination = Path(directory), Path(destination)
    manifest = json.loads((directory / 'manifest.json').read_text())
    if manifest.get('format') != 'saomd-upload-parts-v1':
        raise ValueError('Unknown upload format')
    if destination.exists():
        raise FileExistsError(destination)
    whole = hashlib.sha256(); total = 0
    fd, temporary = tempfile.mkstemp(prefix='.saomd-join-', dir=destination.parent)
    try:
        with os.fdopen(fd, 'wb') as output:
            for index, part in enumerate(manifest['parts'], 1):
                if part['name'] != f'part-{index:05d}.bin':
                    raise ValueError('Invalid part name or order')
                digest = hashlib.sha256(); size = 0
                path = directory / part['name']
                if path.is_symlink():
                    raise ValueError('Part must be a regular local file')
                with path.open('rb') as source:
                    while chunk := source.read(1024 * 1024):
                        size += len(chunk)
                        if size > CHUNK_BYTES:
                            raise ValueError('Part exceeds supported size')
                        digest.update(chunk); whole.update(chunk); output.write(chunk)
                if size != part['bytes'] or digest.hexdigest() != part['sha256']:
                    raise ValueError(f'Damaged or incorrect part: {part["name"]}')
                total += size
            if total != manifest['bytes'] or whole.hexdigest() != manifest['sha256']:
                raise ValueError('Joined-file fingerprint mismatch')
        # Exclusive publication: never overwrite an existing file, even after a race.
        os.link(temporary, destination)
    finally:
        Path(temporary).unlink(missing_ok=True)
    return manifest


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest='command', required=True)
    s = commands.add_parser('split'); s.add_argument('file'); s.add_argument('output_directory')
    j = commands.add_parser('join'); j.add_argument('parts_directory'); j.add_argument('output_file')
    args = parser.parse_args()
    result = split(args.file, args.output_directory) if args.command == 'split' else join(args.parts_directory, args.output_file)
    print(f'{len(result["parts"])} parts; {result["bytes"]} bytes; SHA-256 {result["sha256"]}')
