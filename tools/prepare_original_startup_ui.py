"""Resolve and stage declared original username/download UI dependencies.

Checks CSB path strings, atlas frame keys/textures and bitmap-font pages.
Does not claim closure for resources requested dynamically by native code.
"""
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import plistlib
import re
import tempfile
from ccz import decode
from audit_original_startup import safe_logical
from original_resource_mirror import OriginalResources

ROOTS = ['ui/name_input/name_input_s.csb', 'ui/download/download_s.csb',
         'ui/download/download_bar_s.csb']


def closure(resources, roots=ROOTS):
    by_path = {}
    for key in resources.rows:
        by_path.setdefault(key[1], []).append(key)
    records, missing, frames = {}, set(), []

    def load(path):
        safe_logical(path)
        if path in records:
            return records[path]['decoded']
        keys = by_path.get(path, [])
        for key in keys:
            try:
                raw, sha = resources.get(*key)
            except KeyError:
                continue
            data = decode(raw) if raw[:4] in (b'CCZp', b'CCZ!') else raw
            records[path] = dict(manifest=key[0], logical=path, raw=raw, decoded=data,
                                 sha256=sha, size=len(raw))
            return data
        missing.add(path)
        return None

    def relative(parent, value):
        safe_logical(value)
        return value if value in by_path else str(PurePosixPath(parent).parent / value)

    def visit(path):
        if path in visited:
            return
        visited.add(path)
        data = load(path)
        if data is None:
            return
        if path.endswith('.csb'):
            refs = sorted(set(x.decode('ascii') for x in re.findall(
                rb'([A-Za-z0-9_./-]+\.(?:csb|plist|fnt|ttf|png))\x00', data)))
            atlases = {}
            for ref in refs:
                if ref.endswith('.plist'):
                    visit(ref)
                    plist = load(ref)
                    if plist is not None:
                        atlases[ref] = plistlib.loads(plist.lstrip(b'\xef\xbb\xbf')).get('frames', {})
            for ref in refs:
                if ref not in by_path and ref.endswith('.png'):
                    matches = [atlas for atlas, names in atlases.items() if ref in names]
                    if matches:
                        frames.append(dict(csb=path, frame=ref, atlases=matches))
                    else:
                        missing.add(ref)
                else:
                    visit(ref)
        elif path.endswith('.plist'):
            plist = plistlib.loads(data.lstrip(b'\xef\xbb\xbf'))
            metadata = plist.get('metadata', {})
            textures = {metadata[k] for k in ('textureFileName', 'realTextureFileName') if metadata.get(k)}
            if not textures:
                raise ValueError('atlas has no texture identity: ' + path)
            for texture in textures:
                visit(relative(path, texture))
        elif path.endswith('.fnt'):
            pages = re.findall(rb'\bpage\s+[^\r\n]*\bfile="([^"\r\n]+)"', data)
            if not pages:
                raise ValueError('font has no page identity: ' + path)
            for page in pages:
                visit(relative(path, page.decode('utf-8')))

    visited = set()
    for root in roots:
        visit(root)
    return records, sorted(missing), frames


def prepare(resources, output):
    output = output.resolve()
    if output.exists():
        raise FileExistsError('UI candidate already exists')
    if any(value in output.as_posix().lower() for value in ('/android/data/', '/data/data/')):
        raise ValueError('refusing a game data destination')
    records, missing, frames = closure(resources)
    report = dict(scope='original-startup-declared-ui-dependencies', roots=ROOTS,
        resources=[{k:v for k,v in row.items() if k not in ('raw', 'decoded')} for _,row in sorted(records.items())],
        missing=missing, atlas_frames=frames, declared_dependencies_available=not missing,
        dynamic_native_dependencies_verified=False, native_startup_integrated=False,
        account_state_changed=False, installed_clients_changed=False)
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output.parent) as temporary:
        staged=Path(temporary)/'bundle';staged.mkdir()
        for path,row in records.items():
            target=staged/path;target.parent.mkdir(parents=True,exist_ok=True);target.write_bytes(row['raw'])
        (staged/'candidate.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8')
        staged.rename(output)
    return report


if __name__ == '__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--apk',type=Path,required=True)
    parser.add_argument('--stores',type=Path,nargs='+',required=True)
    parser.add_argument('--output',type=Path,required=True)
    args=parser.parse_args();r=prepare(OriginalResources(args.apk,args.stores),args.output)
    print(json.dumps(dict(staged=len(r['resources']),missing=r['missing'],
                         declared_dependencies_available=r['declared_dependencies_available']),indent=2))
