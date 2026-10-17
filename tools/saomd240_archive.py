"""Pinned SAOMD 2.4.0 archive verification. Offline; never executes APK code."""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import tempfile
import zipfile

APK_SIZE = 772584084
APK_SHA256 = '604fd7eef72410fe6d33d891571c19c93d3accb6e43e52645895948b03e743d8'
ELF_SHA256 = 'dbbda2fdaf401fdf722347f2b6293ccfc7fd68604197b458c7c62bc3778c2b96'
ELF_PATH = 'lib/armeabi-v7a/libcocos2dcpp.so'
PARTS = (
 (209715200, '2b19f36726f2616ce20e7d0f6515ac1fa9f4cb527e061a42c1651558745d599f'),
 (209715200, '58e5506925f24a3979b1b06d268afc074242e31b6f6480e8e250cb8f33a98857'),
 (209715200, '7c9612cf6a21d843601326a8ad6622f232300571ccb1faaa6c5e25b7fe472bd9'),
 (143438484, '4bb0f964ecf7a83d0e8c20a426088c140af52a8c954e77a4b2b4e15c88348dc2'),
)

def verify(path: Path, size: int, digest: str) -> None:
    if path.stat().st_size != size:
        raise ValueError(f'size mismatch: {path.name}')
    with path.open('rb') as stream:
        actual = hashlib.file_digest(stream, 'sha256').hexdigest()
    if actual != digest:
        raise ValueError(f'SHA-256 mismatch: {path.name}')

def validate_manifest(m: dict) -> list[dict]:
    name = 'sword-art-online-memory-defrag-2-4-0.apk'
    if (m.get('format') != 'saomd-original-apk-lossless-chunks-v1'
        or m.get('original_name') != name
        or m.get('original_size_bytes') != APK_SIZE
        or m.get('original_sha256') != APK_SHA256
        or m.get('chunk_size_bytes') != 209715200):
        raise ValueError('manifest does not describe the pinned original archive')
    rows = m.get('parts')
    if type(rows) is not list or len(rows) != 4:
        raise ValueError('exactly four parts required')
    for i, (row, (size, digest)) in enumerate(zip(rows, PARTS), 1):
        if (type(row) is not dict or row.get('name') != f'{name}.part{i:03}'
            or row.get('size_bytes') != size or row.get('sha256') != digest):
            raise ValueError(f'part {i} identity/order mismatch')
    return rows

def reconstruct(manifest: Path, parts_dir: Path, destination: Path) -> None:
    rows = validate_manifest(json.loads(manifest.read_text(encoding='utf-8-sig')))
    # Exclusive publication: preserve every existing file, including the destination.
    if destination.exists():
        raise FileExistsError(destination)
    sources = [parts_dir / row['name'] for row in rows]
    for source, row in zip(sources, rows):
        verify(source, row['size_bytes'], row['sha256'])
    destination.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=destination.parent) as temporary:
        candidate = Path(temporary) / 'verified.apk'
        with candidate.open('wb') as out:
            for source in sources:
                with source.open('rb') as inp:
                    shutil.copyfileobj(inp, out, 1024 * 1024)
        verify(candidate, APK_SIZE, APK_SHA256)
        # Hard-link is atomic, same filesystem, and fails if destination now exists.
        os.link(candidate, destination)

def audit(apk: Path, output: Path) -> dict:
    verify(apk, APK_SIZE, APK_SHA256)
    with zipfile.ZipFile(apk) as archive:
        infos = archive.infolist()
        names = [i.filename for i in infos]
        if len(names) != len(set(names)):
            raise ValueError('ambiguous duplicate ZIP entries')
        native_info = archive.getinfo(ELF_PATH)
        if native_info.file_size != 22363512:
            raise ValueError('unexpected native size')
        native = archive.read(native_info)
        if hashlib.sha256(native).hexdigest() != ELF_SHA256:
            raise ValueError('wrong native library')
        if native[:6] != b'\x7fELF\x01\x01' or int.from_bytes(native[18:20], 'little') != 40:
            raise ValueError('expected little-endian ELF32 ARM')
        corrupt = archive.testzip()
        if corrupt:
            raise ValueError(f'ZIP CRC failure: {corrupt}')
    report = dict(apk_size=APK_SIZE, apk_sha256=APK_SHA256, elf_sha256=ELF_SHA256,
                  architecture='ARMv7 ELF32; incompatible with build555 ARM64 RVAs',
                  zip_entries=len(infos), zip_crc='all passed',
                  asset_entries=sum(n.startswith('assets/') for n in names),
                  lottery_path_entries=sum('lottery' in n for n in names),
                  libraries=[n for n in names if n.startswith('lib/') and n.endswith('.so')],
                  status='archive verified; multiplayer restoration is not runtime validated')
    output.mkdir(parents=True, exist_ok=True)
    (output / 'verification.json').write_text(json.dumps(report, indent=2)+'\n', encoding='utf-8')
    (output / 'apk-inventory.tsv').write_text('path\tsize\tcrc32\n'+''.join(
        f'{i.filename}\t{i.file_size}\t{i.CRC:08x}\n' for i in infos), encoding='utf-8')
    return report

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--apk', required=True, type=Path)
    parser.add_argument('--output', required=True, type=Path)
    parser.add_argument('--manifest', type=Path)
    parser.add_argument('--parts-dir', type=Path)
    args = parser.parse_args()
    if bool(args.manifest) != bool(args.parts_dir):
        parser.error('--manifest and --parts-dir must be supplied together')
    if args.manifest:
        reconstruct(args.manifest, args.parts_dir, args.apk)
    print(json.dumps(audit(args.apk, args.output), indent=2))

if __name__ == '__main__':
    main()
