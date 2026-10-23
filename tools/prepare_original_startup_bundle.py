"""Stage original name/download UI and recovered tutorial tables separately.

This prepares resources only. No native first-login code or existing save is
activated. Unavailable preload packages stay explicitly missing.
"""
import argparse
import hashlib
import json
from pathlib import Path
import tempfile

from audit_original_startup import safe_logical
from original_resource_mirror import OriginalResources

CORE = {'data/tips_download.bin', 'data/tutorial_release.bin',
        'data/tutorial_navigation.bin', 'data/tutorial_battle_cutin.bin',
        'ui/adventure_story/adventure_story_tutorial.csb'}


def prepare(resources, destination):
    destination = destination.resolve()
    if destination.exists():
        raise FileExistsError('candidate destination already exists')
    text = destination.as_posix().lower()
    if '/android/data/' in text or '/data/data/' in text:
        raise ValueError('refusing a game data destination')
    destination.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=destination.parent) as directory:
        staged = Path(directory) / 'bundle'
        staged.mkdir()
        rows, missing = [], []
        for (manifest, logical), metadata in resources.rows.items():
            selected = (manifest == 'project_preload.manifest' or logical in CORE
                        or logical.startswith('images/tips/picture/image_frame_'))
            if not selected:
                continue
            safe_logical(logical)
            try:
                raw, sha = resources.get(manifest, logical)
            except KeyError:
                missing.append(dict(manifest=manifest, logical=logical,
                                    expected_size=metadata['expected_size'],
                                    expected_md5=metadata['expected_md5']))
                continue
            target = staged / logical
            if target.exists() and hashlib.sha256(target.read_bytes()).hexdigest() != sha:
                raise ValueError('conflicting language/version resource')
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(raw)
            rows.append(dict(manifest=manifest, logical=logical, size=len(raw),
                             md5=metadata['expected_md5'], sha256=sha))
        report = dict(scope='original-startup-resource-candidate', resources=rows,
                      missing_preload_or_core=missing, native_startup_integrated=False,
                      full_tutorial_restored=False, installed_clients_changed=False,
                      account_state_changed=False,
                      note='Resource staging is not proof of complete scene dependencies or recovered server callbacks.')
        (staged / 'candidate.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
        staged.rename(destination)
    return report


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--apk', type=Path, required=True)
    parser.add_argument('--stores', type=Path, nargs='+', required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    result = prepare(OriginalResources(args.apk, args.stores), args.output)
    print(json.dumps(dict(staged=len(result['resources']), missing=len(result['missing_preload_or_core']),
                          native_startup_integrated=False), indent=2))
