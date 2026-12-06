"""Inventory original static assets for persistent phone storage, not saves."""
import argparse
import hashlib
import json
from pathlib import Path
import stat
import zipfile

PREFIX = 'Payload/QAGL.app/'
APP_DISPLAY_NAME = 'SAOMD_Revive'
VERSION = 'ios-v8-en-1'
EXECUTABLE_SHA = '3073798751e1d3e66a7797e3c41318f2f76dc7bab037bec4bcfca6208df89b6d'


def prepare(ipa, out):
    out = Path(out)
    out.mkdir(parents=True, exist_ok=False)
    rows = []
    with zipfile.ZipFile(ipa) as z:
        assert hashlib.sha256(z.read(PREFIX + 'QAGL')).hexdigest() == EXECUTABLE_SHA
        for i in z.infolist():
            if not i.filename.startswith(PREFIX + 'en/') or i.is_dir():
                continue
            name = i.filename[len(PREFIX):]
            if '..' in name.split('/') or stat.S_ISLNK(i.external_attr >> 16):
                raise ValueError('Unsafe original asset entry')
            h = hashlib.sha256()
            with z.open(i) as src:
                while block := src.read(1024 * 1024):
                    h.update(block)
            rows.append(dict(path=name, bytes=i.file_size, sha256=h.hexdigest()))
            if len(rows) % 5000 == 0:
                print('Verified original assets:', len(rows), flush=True)
    rows.sort(key=lambda r: r['path'])
    manifest = dict(schema=1, scope='original-ios-v8-static-resources', version=VERSION,
                    files=rows, total_bytes=sum(r['bytes'] for r in rows))
    data = json.dumps(manifest, sort_keys=True, separators=(',', ':'), ensure_ascii=False).encode('utf-8')
    (out / 'SAOMDAssetManifest.json').write_bytes(data)
    sha = hashlib.sha256(data).hexdigest()
    report = dict(version=VERSION, manifest_sha256=sha, files=len(rows), bytes=manifest['total_bytes'],
                  accounts_accessed=False, phone_modified=False)
    (out / 'asset-inventory.json').write_text(json.dumps(report, indent=2) + '\n')
    return report


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--ipa', type=Path, required=True)
    p.add_argument('--out', type=Path, required=True)
    a = p.parse_args()
    print(json.dumps(prepare(a.ipa, a.out), indent=2))
