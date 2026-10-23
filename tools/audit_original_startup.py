"""Audit the pinned build510 startup and downloadable content, without running it.

Produces a hash-checked local content catalogue, not an invented server response.
Never contacts the historical CDN, modifies an APK, or reads account files.
"""
from __future__ import annotations
import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path, PurePosixPath
import re
import struct
import zipfile

from saomd240_archive import APK_SIZE, APK_SHA256, ELF_PATH, ELF_SHA256, verify
from ccz import decode

STATES = '''INITIALIZE START_API_CALL START_API_CALLING USER_REGISTER
USER_REGISTERING PUSH_INITIALIZE EXISTED_TABLES_CHECK EXISTED_TABLES_CHECKING
TUTORIAL_RELEASE_FETCH TUTORIAL_RELEASE_FETCHING TUTORIAL_CHECK TUTORIAL_CHECKING
DISPLAY_NAME_INPUT NAME_INPUTING DIAMOND_UPDATE DIAMOND_UPDATING BALANCE_FETCH
BALANCE_FETCHING QUEST_CHECK QUEST_CHECKING ASSETS_DOWNLOAD ASSETS_DOWNLOADING
DATA_CHECK DATA_CHECKING QUEST_TUTORIAL_CHECK QUEST_TUTORIAL_CHECKING INITIALIZED'''.split()
ASSETS = [
    'assets/images/tips/picture/image_frame_1.png',
    'assets/ui/download/download_s.csb',
    'assets/ui/download/download_bar_s.csb',
    'assets/ui/name_input/name_input_s.csb',
    'assets/ui/adventure_story/adventure_story_tutorial.csb',
]
PATHS = ['user/register', 'tutorial/all', 'quest/start-tutorial',
         'tutorial/start', 'tutorial/step', 'tutorial/clear',
         'tutorial/clear-evaluation', 'tutorial/evaluation-enabled',
         'tutorial/release', 'lottery/tutorial-draw',
         'lottery/tutorial-equipment-draw', 'equipment/tutorial-strengthen',
         'equipment/tutorial-evolve', 'ability-board/tutorial-unlock-node']


def safe_logical(value):
    if (not isinstance(value, str) or not value or '\\' in value or ':' in value
        or '\x00' in value or value.startswith('/')
        or any(p in ('', '.', '..') for p in value.split('/'))):
        raise ValueError('unsafe logical asset path')
    return str(PurePosixPath(value))


def catalogue(archive, manifest, digests):
    names = set(archive.namelist())
    rows = []
    for logical, meta in sorted(manifest['assets'].items()):
        logical = safe_logical(logical)
        expected_md5 = meta.get('md5')
        expected_size = meta.get('size')
        if (not isinstance(expected_md5, str)
            or not re.fullmatch('[a-fA-F0-9]{32}', expected_md5)
            or type(expected_size) is not int or expected_size < 0):
            raise ValueError(f'invalid manifest digest/size: {logical}')
        candidates = []
        for name in ('assets/en/' + logical, 'assets/' + logical):
            if name not in names:
                continue
            if name not in digests:
                info = archive.getinfo(name)
                md5 = hashlib.md5()
                sha = hashlib.sha256()
                with archive.open(info) as stream:
                    for chunk in iter(lambda: stream.read(1024 * 1024), b''):
                        md5.update(chunk)
                        sha.update(chunk)
                digests[name] = dict(size=info.file_size, md5=md5.hexdigest(), sha256=sha.hexdigest())
            actual = digests[name]
            candidates.append(dict(path=name, **actual,
                                   matches=actual['size'] == expected_size
                                   and actual['md5'] == expected_md5.lower()))
        matched = next((c for c in candidates if c['matches']), None)
        rows.append(dict(logical=logical, expected_size=expected_size,
                         expected_md5=expected_md5.lower(),
                         status='verified' if matched else 'mismatch' if candidates else 'missing',
                         source=matched['path'] if matched else None,
                         source_sha256=matched['sha256'] if matched else None,
                         candidates=candidates, compressed=meta.get('compressed', False),
                         remote_path=meta.get('path'), category=meta.get('category'),
                         subcategory=meta.get('subCategory')))
    return rows


def elf_read(native, va, size):
    if native[:6] != b'\x7fELF\x01\x01':
        raise ValueError('expected ELF32 little endian')
    phoff = struct.unpack_from('<I', native, 28)[0]
    entsize, count = struct.unpack_from('<HH', native, 42)
    for n in range(count):
        kind, offset, start, _, length = struct.unpack_from('<IIIII', native, phoff + n * entsize)
        if kind == 1 and start <= va and va + size <= start + length:
            return native[offset + va - start:offset + va - start + size]
    raise ValueError('address outside file-backed segment')


def original_dispatch(native):
    # Actual Thumb instructions, not just class/state string presence.
    if elf_read(native, 0x62674a, 4) != bytes.fromhex('94f87002'):
        raise ValueError('InitializeScene state load differs')
    entries = struct.unpack('<29H', elf_read(native, 0x62675c, 58))
    targets = [0x62675c + 2 * n for n in entries]
    if targets[11] != 0x6268d2 or targets[19] != 0x626982 or targets[23] != 0x626a06:
        raise ValueError('startup dispatch does not match analysis')
    for name in STATES:
        if (name + '\0').encode() not in native:
            raise ValueError('missing original state label')
    # Follow the name-layer factory's constructor to its RTTI-backed vtable.
    word = lambda a: struct.unpack('<I', elf_read(native, a, 4))[0]
    name_vtable = (word(0x7ba9c8) + 0x7ba9b8 + word(0x7ba9cc) + 8) & 0xffffffff
    if name_vtable != 0x145c9c4 or word(name_vtable - 4) != 0x145ccdc:
        raise ValueError('InputNameLayer constructor/vtable mismatch')
    name_rtti = b'N8l_client14InputNameLayerE\0'
    if elf_read(native, word(0x145ccdc + 4), len(name_rtti)) != name_rtti:
        raise ValueError('InputNameLayer RTTI mismatch')
    return dict(update_thumb='0x62672d', state_byte_offset='0x270',
                name_entry=dict(factory='0x6270d0', constructor='0x7ba9a8',
                    initialize='0x7ba9e4', vtable=hex(name_vtable),
                    rtti='N8l_client14InputNameLayerE',
                    validation_limits_verified=False, submission_schema_verified=False),
                jump_table='0x62675c', states=[dict(index=i, name=n,
                    dispatch_target=hex(targets[i-1]) if i else None)
                    for i, n in enumerate(STATES)],
                unnamed_cases=[dict(index=i, target=hex(targets[i-1])) for i in range(27, 30)],
                caution='State labels align with dispatch cases; callbacks and branch conditions are not all recovered.')


def compare_candidates(rows, directory):
    """File identity only: different encodings may still contain related records."""
    results = []
    for row in rows:
        if not row['logical'].startswith('data/'):
            continue
        relative = safe_logical(row['logical'][5:])
        source = directory / relative
        if not source.is_file():
            continue
        raw = source.read_bytes()
        actual = hashlib.md5(raw).hexdigest()
        results.append(dict(logical=row['logical'], candidate_size=len(raw),
            expected_size=row['expected_size'], candidate_md5=actual,
            expected_md5=row['expected_md5'],
            exact_match=len(raw) == row['expected_size'] and actual == row['expected_md5']))
    return results


def compact(report):
    result = {k: v for k, v in report.items() if k != 'manifests'}
    result['manifests'] = {}
    for name, manifest in report['manifests'].items():
        result['manifests'][name] = {k: v for k, v in manifest.items() if k != 'assets'}
        result['manifests'][name]['startup_and_reward_tables'] = [r for r in manifest['assets']
            if r['logical'] in {'data/tutorial_release.bin', 'data/tutorial_navigation.bin',
                'data/tutorial_battle_cutin.bin', 'data/quest.bin', 'data/stage.bin',
                'data/reward_content.bin', 'data/reward_group.bin'}]
    return result


def audit(apk, output, candidate_dir=None, summary=None):
    verify(apk, APK_SIZE, APK_SHA256)
    with zipfile.ZipFile(apk) as archive:
        if len(archive.namelist()) != len(set(archive.namelist())):
            raise ValueError('duplicate archive paths')
        native = archive.read(ELF_PATH)
        if hashlib.sha256(native).hexdigest() != ELF_SHA256:
            raise ValueError('native hash mismatch')
        manifests = {}
        digests = {}
        for filename in ('project.manifest', 'project_preload.manifest'):
            raw = archive.read('assets/en/' + filename)
            manifest = json.loads(raw)
            rows = catalogue(archive, manifest, digests)
            counts = dict(Counter(r['status'] for r in rows))
            manifests[filename] = dict(sha256=hashlib.sha256(raw).hexdigest(),
                host=manifest.get('host'), manifest_path=manifest.get('manifestPath'),
                counts=counts, records=len(rows),
                unavailable_declared_bytes=sum(r['expected_size'] for r in rows if r['status'] != 'verified'),
                assets=rows)
        assets = []
        for path in ASSETS:
            raw = archive.read(path)
            plain = decode(raw) if raw[:4] in (b'CCZp', b'CCZ!') else raw
            assets.append(dict(path=path, stored_sha256=hashlib.sha256(raw).hexdigest(),
                decoded_sha256=hashlib.sha256(plain).hexdigest(), decoded_size=len(plain),
                widget_strings=[s.decode('ascii') for s in re.findall(rb'[\x20-\x7e]{5,}', plain)]
                    if path.endswith('.csb') else []))
        paths = []
        for path in PATHS:
            offset = native.find(path.encode() + b'\0')
            if offset < 0:
                raise ValueError('missing original endpoint string: ' + path)
            paths.append(dict(path=path, elf_file_offset=hex(offset), schema_verified=False))
        report = dict(scope='original-build510-static-startup-and-content-audit',
            apk_sha256=APK_SHA256, native_sha256=ELF_SHA256,
            installed_clients_changed=False, account_state_changed=False,
            startup=original_dispatch(native), endpoint_strings=paths,
            reference_assets=assets,
            manifests=manifests,
            limits=['Original server response schemas and all tutorial branch conditions are not recovered.',
                'No reward grants, key spending, progression writes or first-login reset are enabled.',
                'Unavailable declared bytes is a record sum; package overlap is not deduplicated.',
                'MD5 checks original content identity, not authenticity; source APK is pinned by SHA-256.',
                'Build510 addresses must not be applied to build555 ARM64.'])
        if candidate_dir:
            report['candidate_master_comparison'] = dict(
                scope='Exact stored bytes only; does not infer decoded semantic equivalence.',
                files=compare_candidates(manifests['project.manifest']['assets'], candidate_dir))
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    if summary:
        summary.parent.mkdir(parents=True, exist_ok=True)
        summary.write_text(json.dumps(compact(report), indent=2) + '\n', encoding='utf-8')
    return {name: {k: v for k, v in data.items() if k != 'assets'} for name, data in manifests.items()}


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('apk', type=Path)
    parser.add_argument('output', type=Path)
    parser.add_argument('--candidate-dir', type=Path)
    parser.add_argument('--summary', type=Path)
    args = parser.parse_args()
    print(json.dumps(audit(args.apk, args.output, args.candidate_dir, args.summary), indent=2))
