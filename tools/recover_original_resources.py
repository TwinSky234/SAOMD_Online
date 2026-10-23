"""Recover exact build510 resources from local caches and ZIP/APK/APKS sources.

Only content matching the pinned APK's size and MD5 is published, with SHA-256
provenance. The output is an independent content store, never an app data path.
No network, APK installation, account access, decompression transforms or grants.
"""
from __future__ import annotations
import argparse
from collections import Counter, defaultdict
import hashlib
import io
import json
import os
from pathlib import Path
import shutil
import tempfile
import zipfile

from audit_original_startup import catalogue, safe_logical
from saomd240_archive import APK_SIZE, APK_SHA256, verify
from ccz import encode_for_recovery

CHUNK = 1024 * 1024


def load_targets(apk):
    verify(apk, APK_SIZE, APK_SHA256)
    rows = []
    digests = {}
    with zipfile.ZipFile(apk) as archive:
        if len(archive.namelist()) != len(set(archive.namelist())):
            raise ValueError('duplicate source APK paths')
        for name in ('project.manifest', 'project_preload.manifest'):
            manifest = json.loads(archive.read('assets/en/' + name))
            for row in catalogue(archive, manifest, digests):
                row['manifest'] = name
                rows.append(row)
    return rows


class Recovery:
    def __init__(self, rows, output, repack_assets=False):
        self.rows = rows
        self.output = output.resolve()
        # An independent store must not overwrite the source or a game save.
        text = str(self.output).replace('\\', '/').lower()
        if '/android/data/' in text or '/data/data/' in text:
            raise ValueError('refusing an app data destination')
        self.output.mkdir(parents=True, exist_ok=True)
        self.targets = defaultdict(list)
        for row in rows:
            safe_logical(row['logical'])
            if row['status'] != 'verified':
                self.targets[(row['expected_size'], row['expected_md5'])].append(row)
        self.sizes = {size for size, _ in self.targets}
        self.found = {}
        self.sources = []
        self.stats = Counter()
        self.repack_assets = repack_assets

    def consume(self, stream, size, source):
        if size not in self.sizes:
            return
        self.stats['candidate_payloads'] += 1
        md5, sha = hashlib.md5(), hashlib.sha256()
        # Stage and hash in one pass: no trust in names, ZIP CRC or old receipts.
        with tempfile.TemporaryFile(dir=self.output) as staged:
            count = 0
            while chunk := stream.read(min(CHUNK, size + 1 - count)):
                count += len(chunk)
                if count > size:
                    self.stats['rejected_sizes'] += 1
                    return
                md5.update(chunk)
                sha.update(chunk)
                staged.write(chunk)
            if count != size:
                self.stats['rejected_sizes'] += 1
                return
            key = (size, md5.hexdigest())
            targets = self.targets.get(key)
            if not targets:
                return
            digest = sha.hexdigest()
            destination = self.output / 'objects' / digest[:2] / digest
            destination.parent.mkdir(parents=True, exist_ok=True)
            if destination.exists():
                verify(destination, size, digest)
            else:
                # No partial payload can acquire a published content identity.
                with tempfile.NamedTemporaryFile(dir=destination.parent, delete=False) as pending:
                    pending_path = Path(pending.name)
                    staged.seek(0)
                    shutil.copyfileobj(staged, pending, CHUNK)
                    pending.flush()
                    os.fsync(pending.fileno())
                try:
                    verify(pending_path, size, digest)
                    try:
                        os.link(pending_path, destination)
                    except FileExistsError:
                        verify(destination, size, digest)
                finally:
                    pending_path.unlink(missing_ok=True)
            for row in targets:
                identity = (row['manifest'], row['logical'])
                if identity not in self.found:
                    self.found[identity] = dict(manifest=row['manifest'], logical=row['logical'],
                        size=size, md5=key[1], sha256=digest,
                        object=destination.relative_to(self.output).as_posix(), source=source,
                        category=row['category'], subcategory=row['subcategory'])

    def directory(self, root):
        root = root.resolve()
        if root == self.output or root in self.output.parents or self.output in root.parents:
            raise ValueError('source and recovery output must not overlap')
        self.sources.append(dict(kind='directory', label=root.name))
        count = 0
        for path in root.rglob('*'):
            if path.is_symlink() or not path.is_file():
                continue
            size = path.stat().st_size
            if size in self.sizes:
                with path.open('rb') as stream:
                    self.consume(stream, size, root.name + '/' + path.relative_to(root).as_posix())
                count += 1
                if count % 2000 == 0:
                    print(json.dumps(dict(source=root.name, checked=count, recovered=len(self.found))), flush=True)

    def plaintext_masters(self, root):
        """Try lossless encoding; accept only exact original manifest matches."""
        self.sources.append(dict(kind='plaintext-master-directory', label=root.name))
        for source in sorted(root.glob('*.bin')):
            if source.is_symlink() or source.stat().st_size > 128 * 1024 * 1024:
                continue
            raw = source.read_bytes()
            if raw[:4] in (b'CCZp', b'CCZ!'):
                continue
            for level in range(1, 10):
                packed = encode_for_recovery(raw, level)
                if len(packed) in self.sizes:
                    self.consume(io.BytesIO(packed), len(packed),
                        root.name + '/' + source.name + '!CCZp-zlib-' + str(level))

    def discovered_files(self, index, root):
        """Revalidate discovery hints; their digest claims are never receipts."""
        root = root.resolve()
        if root == self.output or root in self.output.parents or self.output in root.parents:
            raise ValueError('source and output overlap')
        rows = json.loads(index.read_text(encoding='utf-8'))
        self.sources.append(dict(kind='revalidated-discovery', label=root.name))
        seen = set()
        for row in rows:
            key = (row['size'], row['md5'])
            if key not in self.targets:
                raise ValueError('discovery entry is not a pinned target')
            path = Path(row['source']).resolve()
            if root not in path.parents:
                raise ValueError('discovery source outside allowed root')
            if path in seen:
                continue
            seen.add(path)
            with path.open('rb') as stream:
                self.consume(stream, row['size'], root.name + '/' + path.relative_to(root).as_posix())
            if len(seen) % 2000 == 0:
                print(json.dumps(dict(source='revalidate-discovery', checked=len(seen),
                                      recovered=len(self.found))), flush=True)

    def zip(self, source, label=None):
        label = label or source.name
        basenames = {Path(r['logical']).name for values in self.targets.values() for r in values}
        with zipfile.ZipFile(source) as archive:
            for info in archive.infolist():
                if info.is_dir():
                    continue
                if info.file_size in self.sizes:
                    with archive.open(info) as stream:
                        self.consume(stream, info.file_size, label + '!' + info.filename)
                if (self.repack_assets and Path(info.filename).name in basenames
                    and info.filename.endswith(('.bin', '.png', '.csb', '.plist', '.fnt', '.ssbp'))
                    and 0 < info.file_size <= 128 * 1024 * 1024):
                    raw = archive.read(info)
                    if raw[:4] in (b'CCZp', b'CCZ!'):
                        continue
                    for level in (7, 8, 9):
                        packed = encode_for_recovery(raw, level)
                        if len(packed) in self.sizes:
                            self.consume(io.BytesIO(packed), len(packed),
                                label + '!' + info.filename + '!CCZp-zlib-' + str(level))

    def apks(self, source):
        # Nested APKs need seekable staging; don't repeatedly seek a ZIP stream.
        self.sources.append(dict(kind='apks', label=source.name))
        with zipfile.ZipFile(source) as archive:
            for info in archive.infolist():
                if not info.filename.startswith('split_InstallTimeAssetPack') or not info.filename.endswith('.apk'):
                    continue
                if not 0 < info.file_size <= 2 * 1024**3:
                    raise ValueError('unexpected nested asset pack size')
                with tempfile.TemporaryFile(dir=self.output) as staged:
                    with archive.open(info) as stream:
                        shutil.copyfileobj(stream, staged, CHUNK)
                    if staged.tell() != info.file_size:
                        raise ValueError('truncated nested APK')
                    staged.seek(0)
                    self.zip(staged, source.name + '!' + info.filename)
                print(json.dumps(dict(source=info.filename, recovered=len(self.found))), flush=True)

    def finish(self):
        records = sorted(self.found.values(), key=lambda row: (row['manifest'], row['logical']))
        summary = {}
        for name in ('project.manifest', 'project_preload.manifest'):
            rows = [r for r in self.rows if r['manifest'] == name]
            recovered = sum((name, r['logical']) in self.found for r in rows)
            bundled = sum(r['status'] == 'verified' for r in rows)
            summary[name] = dict(records=len(rows), bundled=bundled, recovered=recovered,
                                 unresolved=len(rows) - bundled - recovered)
        report = dict(scope='exact-original-build510-resource-recovery', apk_sha256=APK_SHA256,
            account_state_changed=False, installed_clients_changed=False,
            summary=summary, sources=self.sources, stats=dict(self.stats), resources=records)
        path = self.output / 'recovery.json'
        with tempfile.NamedTemporaryFile(dir=self.output, delete=False, mode='w', encoding='utf-8') as stream:
            json.dump(report, stream, indent=2)
            stream.write('\n')
            pending = Path(stream.name)
        pending.replace(path)
        return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--apk', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--directories', type=Path, nargs='*', default=[])
    parser.add_argument('--apks', type=Path, nargs='*', default=[])
    parser.add_argument('--zips', type=Path, nargs='*', default=[])
    parser.add_argument('--plaintext-masters', type=Path, nargs='*', default=[])
    parser.add_argument('--discovered-index', type=Path)
    parser.add_argument('--discovery-root', type=Path)
    parser.add_argument('--repack-assets', action='store_true')
    args = parser.parse_args()
    recovery = Recovery(load_targets(args.apk), args.output, args.repack_assets)
    if args.discovered_index:
        if not args.discovery_root:
            parser.error('--discovery-root is required with --discovered-index')
        recovery.discovered_files(args.discovered_index, args.discovery_root)
    for directory in args.directories:
        recovery.directory(directory)
    for source in args.apks:
        recovery.apks(source)
    for source in args.zips:
        recovery.sources.append(dict(kind='zip', label=source.name))
        recovery.zip(source)
    for source in args.plaintext_masters:
        recovery.plaintext_masters(source)
    print(json.dumps(recovery.finish()['summary'], indent=2))


if __name__ == '__main__':
    main()
