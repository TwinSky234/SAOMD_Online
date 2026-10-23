"""Try a pinned public asset snapshot; publish only exact original-manifest matches.

Sources are non-executable resource bytes. Git identity is checked before the
original size/MD5 gate; no credentials, game saves or account APIs are accessed.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
import io
import json
from pathlib import Path
import re
from urllib.parse import quote
from urllib.request import Request, urlopen

from audit_original_startup import safe_logical
from ccz import encode_for_recovery
from recover_original_resources import Recovery, load_targets


def fetch(url, limit):
    with urlopen(Request(url, headers={'User-Agent': 'SAOMD-resource-recovery/1'}), timeout=20) as stream:
        raw = stream.read(limit + 1)
    if len(raw) > limit:
        raise ValueError('public source exceeds bound')
    return raw


def recover(apk, output, repository, known_stores):
    if not re.fullmatch(r'[A-Za-z0-9_-]+/[A-Za-z0-9_.-]+', repository) or '..' in repository:
        raise ValueError('invalid repository')
    base = 'https://api.github.com/repos/' + repository
    commit = json.loads(fetch(base + '/commits/main', 2 * 1024 * 1024))
    revision, tree_sha = commit['sha'], commit['commit']['tree']['sha']
    tree = json.loads(fetch(base + '/git/trees/' + tree_sha + '?recursive=1', 16 * 1024 * 1024))
    if tree['sha'] != tree_sha or tree.get('truncated'):
        raise ValueError('incomplete public source tree')
    recovery = Recovery(load_targets(apk), output)
    known = set()
    for root in known_stores:
        report = json.loads((root / 'recovery.json').read_text(encoding='utf-8'))
        if report['apk_sha256'] != '604fd7eef72410fe6d33d891571c19c93d3accb6e43e52645895948b03e743d8':
            raise ValueError('known store belongs to another APK')
        known.update((r['manifest'], r['logical']) for r in report['resources'])
    recovery.targets = {key: [r for r in rows if (r['manifest'], r['logical']) not in known]
                        for key, rows in recovery.targets.items()}
    recovery.targets = {key: rows for key, rows in recovery.targets.items() if rows}
    recovery.sizes = {size for size, _ in recovery.targets}
    paths = {r['logical'] for rows in recovery.targets.values() for r in rows}
    candidates = [row for row in tree['tree'] if row['type'] == 'blob' and row['path'] in paths
                  and 0 < row['size'] <= 128 * 1024 * 1024]
    recovery.sources.append(dict(kind='pinned-public-resource-snapshot', repository=repository,
                                 commit=revision, tree=tree_sha))
    errors = []

    def candidate(row):
        path = safe_logical(row['path'])
        try:
            raw = fetch('https://raw.githubusercontent.com/' + repository + '/' + revision + '/'
                        + quote(path, safe='/'), row['size'])
            if len(raw) != row['size'] or hashlib.sha1(b'blob ' + str(len(raw)).encode() + b'\0' + raw).hexdigest() != row['sha']:
                raise ValueError('public Git blob identity mismatch')
            results = [(raw, 'stored')]
            if raw[:4] not in (b'CCZp', b'CCZ!'):
                for level in (7, 8, 9):
                    packed = encode_for_recovery(raw, level)
                    if len(packed) in recovery.sizes:
                        results.append((packed, 'CCZp-zlib-' + str(level)))
            return path, results, None
        except Exception as error:
            return path, [], type(error).__name__

    print(json.dumps(dict(public_candidates=len(candidates), commit=revision)), flush=True)
    with ThreadPoolExecutor(max_workers=2) as pool:
        for i, (path, results, error) in enumerate(pool.map(candidate, candidates), 1):
            if error:
                errors.append(dict(path=path, error=error))
            for raw, transformation in results:
                recovery.consume(io.BytesIO(raw), len(raw), repository + '@' + revision + '/' + path + '!' + transformation)
            if i % 25 == 0:
                print(json.dumps(dict(checked=i, recovered=len(recovery.found), errors=len(errors))), flush=True)
    report = recovery.finish()
    (output / 'public-source-check.json').write_text(json.dumps(dict(repository=repository, commit=revision,
        tree=tree_sha, candidates=len(candidates), recovered=len(recovery.found), errors=errors), indent=2) + '\n')
    return report


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--apk', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--repository', default='Kitsunejasutin/SAOMD_assets')
    parser.add_argument('--known-stores', type=Path, nargs='*', default=[])
    args = parser.parse_args()
    result = recover(args.apk, args.output, args.repository, args.known_stores)
    print(json.dumps(result['summary'], indent=2))
