"""Small local IPA updates. Standard Python only; no device/account access.

The update contains changed archive entries, not bundled game resources.
Applying creates a NEW unsigned IPA; iloader must still sign/install it.
"""
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import zipfile
import zlib


def sha(path):
    h = hashlib.sha256()
    with Path(path).open('rb') as f:
        while block := f.read(1024 * 1024):
            h.update(block)
    return h.hexdigest()


def entries(z):
    found = {}
    for info in z.infolist():
        p = PurePosixPath(info.filename)
        if p.is_absolute() or '..' in p.parts or '\\' in info.filename or info.filename in found:
            raise ValueError('Unsafe or duplicate archive entry')
        found[info.filename] = info
    return found


def describe(info):
    return dict(name=info.filename, size=info.file_size, crc=info.CRC,
                date_time=list(info.date_time), external_attr=info.external_attr,
                create_system=info.create_system, compress_type=info.compress_type)


def build(base, target, output):
    base, target, output = map(Path, (base, target, output))
    if output.exists():
        raise ValueError('Update already exists; choose a new filename')
    with zipfile.ZipFile(base) as old, zipfile.ZipFile(target) as new:
        before, after = entries(old), entries(new)
        changed = [name for name, i in after.items() if name not in before or
                   (i.CRC, i.file_size) != (before[name].CRC, before[name].file_size)]
        manifest = dict(schema=1, base_sha256=sha(base), reference_ipa_sha256=sha(target),
                        signing_required=True, incremental_device_install=False,
                        entries=[describe(i) for i in after.values()], changed={})
        output.parent.mkdir(parents=True, exist_ok=True)
        with zipfile.ZipFile(output, 'x', zipfile.ZIP_DEFLATED, compresslevel=9) as patch:
            for n, name in enumerate(changed):
                data = new.read(name)
                payload = 'changed/%06d' % n
                patch.writestr(payload, data)
                manifest['changed'][name] = dict(payload=payload, sha256=hashlib.sha256(data).hexdigest())
            patch.writestr('update.json', json.dumps(manifest, separators=(',', ':')))
    return dict(update_bytes=output.stat().st_size, changed_entries=changed,
                base_sha256=manifest['base_sha256'], reference_ipa_sha256=manifest['reference_ipa_sha256'])


def build_replacements(base, replacements, output):
    """Prepare an update directly from compiled changed files, without another
    full reference IPA. The exact base hash authenticates unchanged resources.
    """
    base, output = Path(base), Path(output)
    if output.exists():
        raise ValueError('Update already exists; choose a new filename')
    with zipfile.ZipFile(base) as old:
        before = entries(old)
        if not replacements or not set(replacements).issubset(before):
            raise ValueError('Replacement must name an existing archive file')
        target = [describe(i) for i in before.values()]
        manifest = dict(schema=1, base_sha256=sha(base), reference_ipa_sha256=None,
                        signing_required=True, incremental_device_install=False,
                        entries=target, changed={})
        output.parent.mkdir(parents=True, exist_ok=True)
        with zipfile.ZipFile(output, 'x', zipfile.ZIP_DEFLATED, compresslevel=9) as patch:
            for n, (name, data) in enumerate(replacements.items()):
                payload = 'changed/%06d' % n
                patch.writestr(payload, data)
                manifest['changed'][name] = dict(payload=payload, sha256=hashlib.sha256(data).hexdigest())
                for row in target:
                    if row['name'] == name:
                        row.update(size=len(data), crc=zlib.crc32(data) & 0xffffffff)
            patch.writestr('update.json', json.dumps(manifest, separators=(',', ':')))
    return dict(update_bytes=output.stat().st_size, changed_entries=list(replacements),
                base_sha256=manifest['base_sha256'])


def apply(base, patch, output):
    base, patch, output = map(Path, (base, patch, output))
    if output.exists() or output.resolve() in (base.resolve(), patch.resolve()):
        raise ValueError('Output must be a new file; the original IPA is preserved')
    with zipfile.ZipFile(patch) as changes, zipfile.ZipFile(base) as original:
        if changes.getinfo('update.json').file_size > 32 * 1024 * 1024:
            raise ValueError('Oversized update manifest')
        m = json.loads(changes.read('update.json'))
        if m.get('schema') != 1 or sha(base) != m['base_sha256']:
            raise ValueError('This update requires the exact original unsigned base IPA')
        old = entries(original)
        target = m['entries']
        names = [i['name'] for i in target]
        if len(names) != len(set(names)):
            raise ValueError('Duplicate update entry')
        for name in names:
            p = PurePosixPath(name)
            if p.is_absolute() or '..' in p.parts or '\\' in name:
                raise ValueError('Unsafe update entry')
        payloads = {}
        for name, detail in m['changed'].items():
            if name not in names:
                raise ValueError('Unexpected changed entry')
            data = changes.read(detail['payload'])
            if hashlib.sha256(data).hexdigest() != detail['sha256']:
                raise ValueError('Update payload checksum mismatch')
            payloads[name] = data
        for row in target:
            name = row['name']
            if name not in payloads and (name not in old or
                    (old[name].CRC, old[name].file_size) != (row['crc'], row['size'])):
                raise ValueError('Unchanged resource mismatch')
        output.parent.mkdir(parents=True, exist_ok=True)
        # Exclusive creation prevents accidental replacement of any save/base/output.
        with output.open('xb') as stream, zipfile.ZipFile(stream, 'w', allowZip64=True) as rebuilt:
            for n, row in enumerate(target):
                name = row['name']
                info = zipfile.ZipInfo(name, tuple(row['date_time']))
                info.external_attr, info.create_system = row['external_attr'], row['create_system']
                info.compress_type, info._compresslevel = row['compress_type'], 1
                info.file_size = row['size']
                if name in payloads:
                    rebuilt.writestr(info, payloads[name])
                else:
                    with original.open(name) as src, rebuilt.open(info, 'w') as dst:
                        while block := src.read(1024 * 1024):
                            dst.write(block)
                if n % 5000 == 0:
                    print('Reusing local resources: %s/%s' % (n, len(target)), flush=True)
        with zipfile.ZipFile(output) as verified:
            actual = entries(verified)
            if set(actual) != set(names) or verified.testzip() is not None:
                raise ValueError('Rebuilt IPA failed integrity checks')
            for row in target:
                i = actual[row['name']]
                if (i.file_size, i.CRC) != (row['size'], row['crc']):
                    raise ValueError('Rebuilt entry mismatch')
        return dict(output=str(output.resolve()), sha256=sha(output), bytes=output.stat().st_size,
                    entries=len(target), zip_integrity_verified=True, signing_required=True,
                    incremental_device_install=False)


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('action', choices=['build', 'apply'])
    p.add_argument('--base', required=True, type=Path)
    p.add_argument('--target', type=Path)
    p.add_argument('--patch', required=True, type=Path)
    p.add_argument('--out', type=Path)
    p.add_argument('--report', type=Path)
    a = p.parse_args()
    if a.action == 'build':
        if not a.target:
            p.error('--target is required to build an update')
        result = build(a.base, a.target, a.patch)
    else:
        if not a.out:
            p.error('--out is required to apply an update')
        result = apply(a.base, a.patch, a.out)
    if a.report:
        a.report.write_text(json.dumps(result, indent=2) + '\n')
    print(json.dumps(result, indent=2))
