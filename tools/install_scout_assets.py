"""Verify and install all supplied original images; no APK rebuild required."""
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import subprocess
import tempfile
import zipfile


def install(archives, adb, serial, root):
    rows = json.loads((root / 'catalog/extracted_art_index.json').read_text())
    sources = [zipfile.ZipFile(p) for p in archives]
    try:
        members = {}
        for source in sources:
            for entry in source.infolist():
                if not entry.is_dir():
                    if entry.filename in members:
                        raise ValueError('Duplicate archive member: ' + entry.filename)
                    members[entry.filename] = (source, entry)
        with tempfile.TemporaryDirectory(prefix='saomd-art-') as staging:
            folder = Path(staging) / 'historical-assets'
            catalogue = []
            for row in rows:
                member = row['entry']
                if member not in members:
                    raise ValueError('Missing image: ' + member)
                source, entry = members[member]
                if entry.file_size != row['bytes']:
                    raise ValueError('Size mismatch: ' + member)
                data = source.read(entry)
                if hashlib.sha256(data).hexdigest() != row['sha256']:
                    raise ValueError('Checksum mismatch: ' + member)
                relative = PurePosixPath('images/' + member.split('/images/', 1)[1])
                if relative.is_absolute() or '..' in relative.parts:
                    raise ValueError('Unsafe image path')
                target = folder.joinpath(*relative.parts)
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(data)
                if row['kind'] in ('scout_top', 'weapon_top'):
                    catalogue.append(dict(file=row['name'], kind=row['kind'],
                        image_path='/sdcard/Android/data/com.bandainamcoent.saomdeu/files/historical-assets/' + relative.as_posix(),
                        sha256=row['sha256'], width=row['width'], height=row['height']))
            catalogue.sort(key=lambda x: (x['kind'], x['image_path']))
            print(f'Verified {len(rows)} originals; uploading to {serial}...', flush=True)
            def run(*args):
                subprocess.run([str(adb), '-s', serial, *args], check=True)
            subprocess.run([str(adb), 'connect', serial], check=True)
            destination = '/sdcard/Android/data/com.bandainamcoent.saomdeu/files'
            run('shell', 'mkdir', '-p', destination)
            run('push', str(folder), destination + '/')
            # Publish the preview catalogue only after the complete upload succeeds.
            out = root / 'catalog/installed_scout_art.json'
            out.write_text(json.dumps(catalogue, indent=2) + '\n')
            print(f'Installed {len(rows)} images; catalogued {len(catalogue)} Scout/weapon layouts.')
    finally:
        for source in sources:
            source.close()


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--archives', nargs=2, type=Path, required=True)
    parser.add_argument('--adb', type=Path, required=True)
    parser.add_argument('--serial', default='127.0.0.1:5575')
    args = parser.parse_args()
    install(args.archives, args.adb, args.serial, Path(__file__).resolve().parents[1])
