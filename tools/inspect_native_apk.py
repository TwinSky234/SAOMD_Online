"""Read-only evidence inventory; string hits are not verified protocol contracts."""
import argparse
import hashlib
import json
import re
import zipfile
from pathlib import Path


def inspect(path):
    apk = Path(path).read_bytes()
    with zipfile.ZipFile(path) as archive:
        libs = []
        for name in archive.namelist():
            if not name.endswith('.so'):
                continue
            data = archive.read(name)
            hits = []
            for match in re.finditer(rb'[ -~]{4,}', data):
                value = match.group().decode('ascii')
                if len(value) > 180 or value.startswith(('NSt', 'ZN', 'ZZN', '_Z')):
                    continue
                if re.search(r'lottery|ranking|offline|function_lock', value, re.I):
                    hits.append({'file_offset': hex(match.start()), 'text': value})
            libs.append({'name': name, 'bytes': len(data),
                         'sha256': hashlib.sha256(data).hexdigest(), 'string_evidence': hits})
    return {'apk': Path(path).name, 'sha256': hashlib.sha256(apk).hexdigest(),
            'caution': 'Static string evidence only; offsets are file offsets, not function addresses. HTTP methods, schemas and live behavior are unverified.',
            'libraries': libs}


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('apk')
    parser.add_argument('--output', required=True)
    args = parser.parse_args()
    Path(args.output).write_text(json.dumps(inspect(args.apk), indent=2) + '\n')
