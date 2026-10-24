"""Stage an immutable, exact-original startup subset for separate cloud hosting.

Does not publish a complete native manifest or modify an APK/account. Unrecovered
files cannot enter the plan. Raw source bytes, including CCZ, remain unchanged.
"""
import argparse
import hashlib
import json
from pathlib import Path
from original_resource_mirror import OriginalResources
from prepare_original_startup_ui import closure
from saomd240_archive import APK_SHA256


def prepare(apk, stores, output):
    if output.exists():
        raise FileExistsError(output)
    resources = OriginalResources(apk, stores)
    records, missing, _ = closure(resources)
    if missing:
        raise ValueError('startup UI closure incomplete')
    entries = []
    output.mkdir(parents=True)
    for logical, record in sorted(records.items()):
        raw, sha = resources.get(record['manifest'], logical)
        pinned = resources.rows[(record['manifest'], logical)]
        (output / sha).write_bytes(raw)
        aliases = sorted(path for path, key in resources.remote.items()
                         if key == (record['manifest'], logical))
        entries.append(dict(logical_path=logical, manifest=record['manifest'],
                            sha256=sha, md5=hashlib.md5(raw).hexdigest(),
                            byte_size=len(raw), aliases=aliases,
                            storage_key='build510-startup-v1/' + sha))
    plan = dict(schema=1, scope='exact-original-startup-ui-subset',
                apk_sha256=APK_SHA256, complete_native_release=False,
                native_startup_integrated=False, files=entries,
                total_bytes=sum(x['byte_size'] for x in entries))
    (output / 'catalog.json').write_text(json.dumps(plan, indent=2)+'\n', encoding='utf-8')
    return plan


if __name__ == '__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--apk', type=Path, required=True)
    p.add_argument('--store', type=Path, action='append', required=True)
    p.add_argument('--output', type=Path, required=True)
    a=p.parse_args()
    plan=prepare(a.apk,a.store,a.output)
    print(json.dumps(dict(files=len(plan['files']),total_bytes=plan['total_bytes'],
                          complete_native_release=False)))
