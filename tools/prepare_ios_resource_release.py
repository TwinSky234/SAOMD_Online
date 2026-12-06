"""Prepare the static server files for the iOS resource downloader."""
import argparse
from hashlib import sha256
import json
from pathlib import Path, PurePosixPath
from shutil import copyfile
from zipfile import ZipFile

from prepare_ios_external_assets import PREFIX


def write_json(path, value):
    data = json.dumps(value, sort_keys=True, separators=(',', ':')).encode('utf-8')
    temporary = path.with_suffix('.tmp')
    temporary.write_bytes(data)
    temporary.replace(path)
    return sha256(data).hexdigest()


def make_base(ipa, manifest, output):
    inventory = manifest.read_bytes()
    original = json.loads(inventory)
    rows = original['files']
    if original['version'] != 'ios-v8-en-1' or sum(row['bytes'] for row in rows) != original['total_bytes']:
        raise ValueError('Unexpected base inventory')
    if any(not safe_asset_path(row['path']) for row in rows):
        raise ValueError('Unsafe base path')
    packs = output / 'packs'
    packs.mkdir(parents=True, exist_ok=True)
    groups = []
    with ZipFile(ipa) as archive:
        first = 0
        while first < len(rows):
            last, size = first, 0
            while last < len(rows):
                size += rows[last]['bytes']
                if last > first and size > 24 * 1024 * 1024:
                    break
                last += 1
            temporary = packs / 'packing.tmp'
            digest = sha256()
            packed_bytes = 0
            with temporary.open('wb') as pack:
                for row in rows[first:last]:
                    data = archive.read(PREFIX + row['path'])
                    if len(data) != row['bytes'] or sha256(data).hexdigest() != row['sha256']:
                        raise ValueError(f"Archive differs from inventory at {row['path']}")
                    pack.write(data)
                    digest.update(data)
                    packed_bytes += len(data)
            name = digest.hexdigest()
            temporary.replace(packs / name)
            groups.append(dict(first=first, count=last-first, bytes=packed_bytes, sha256=name))
            first = last
    base = dict(schema=1, base_manifest_sha256=sha256(inventory).hexdigest(), packs=groups)
    index = write_json(output / 'base.json', base)
    if not (output / 'patch.json').exists():
        write_json(output / 'patch.json', dict(schema=1, base_manifest_sha256=base['base_manifest_sha256'], files=[]))
    return dict(base_index_sha256=index, files=len(rows), packs=len(groups), bytes=original['total_bytes'])


def safe_asset_path(name):
    path = PurePosixPath(name)
    return (path.as_posix() == name and len(path.parts) > 1 and path.parts[0] == 'en'
            and '..' not in path.parts and len(name) <= 1024
            and not any(ord(char) < 32 or char in '\\:' for char in name))


def make_patch(source, manifest, output):
    inventory = manifest.read_bytes()
    base = {row['path']: row['sha256'] for row in json.loads(inventory)['files']}
    objects = output / 'objects'
    objects.mkdir(parents=True, exist_ok=True)
    files = []
    for asset in sorted(source.rglob('*')):
        if asset.is_symlink():
            raise ValueError(f'Symbolic link in resource patch: {asset}')
        if not asset.is_file():
            continue
        name = asset.relative_to(source).as_posix()
        if not safe_asset_path(name) or asset.stat().st_size > 64 * 1024 * 1024:
            raise ValueError(f'Unsupported resource patch entry: {name}')
        digest = sha256(asset.read_bytes()).hexdigest()
        if base.get(name) == digest:
            continue
        target = objects / digest
        temporary = target.with_suffix('.tmp')
        if not target.exists():
            copyfile(asset, temporary)
            temporary.replace(target)
        files.append(dict(path=name, bytes=asset.stat().st_size, sha256=digest))
    if len(files) > 10000:
        raise ValueError('Resource patch exceeds 10000 files')
    write_json(output / 'patch.json', dict(schema=1, base_manifest_sha256=sha256(inventory).hexdigest(), files=files))
    return dict(files=len(files), bytes=sum(row['bytes'] for row in files))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('manifest', type=Path)
    parser.add_argument('output', type=Path)
    inputs = parser.add_mutually_exclusive_group(required=True)
    inputs.add_argument('--ipa', type=Path)
    inputs.add_argument('--patch-directory', type=Path, help='Directory containing the complete current en/ overlay')
    args = parser.parse_args()
    if args.patch_directory and not args.patch_directory.is_dir():
        parser.error('Patch directory does not exist')
    report = (make_base(args.ipa, args.manifest, args.output) if args.ipa else
              make_patch(args.patch_directory, args.manifest, args.output))
    print(json.dumps(report, indent=2))
