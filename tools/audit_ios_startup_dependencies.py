"""Recover exact static startup UI dependencies without copying game resources.

Atlas frame names are references to a plist's texture, not missing loose PNGs.
This audit does not claim to recover dynamic tip cards or a full game release.
"""
import argparse
import hashlib
import json
import plistlib
import re
import zipfile
from pathlib import Path, PurePosixPath
from tools.ccz import decode

ROOT = 'Payload/QAGL.app/en/'
SEEDS = ('ui/download/download_s.csb', 'ui/download/download_bar_s.csb',
         'ui/name_input/name_input_s.csb', 'ui/tips/tips_middle_s.csb',
         'ui/tips/tips_small_s.csb')
REFERENCES = re.compile(rb'[A-Za-z0-9_./-]+\.(?:png|jpg|plist|csb|ttf|fnt)')


def logical(name):
    if not isinstance(name, str) or not name or len(name) > 1024:
        raise ValueError('Invalid startup resource name')
    path = PurePosixPath(name)
    if (path.is_absolute() or str(path) != name or '..' in path.parts or
            path.parts[0] not in ('ui', 'fonts') or
            re.fullmatch(r'[A-Za-z0-9_./-]+', name) is None):
        raise ValueError('Startup resource escapes UI/font roots')
    return name


def payload(data):
    return decode(data) if data[:4] in (b'CCZp', b'CCZ!') else data


def audit(ipa, overlay=None, seeds=SEEDS):
    pending = list(map(logical, seeds))
    visited, resources, references, frames = set(), {}, {}, {}
    overlay = overlay.resolve() if overlay else None
    with zipfile.ZipFile(ipa) as archive:
        names = set(archive.namelist())
        while pending:
            name = pending.pop(0)
            if name in visited:
                continue
            visited.add(name)
            entry = ROOT + name
            data, source = None, 'missing'
            if entry in names:
                data, source = archive.read(entry), 'original-ipa'
            elif overlay:
                file = (overlay / name).resolve()
                if not file.is_relative_to(overlay):
                    raise ValueError('Overlay escapes its declared root')
                if file.is_file():
                    data, source = file.read_bytes(), 'recovered-overlay'
            if data is None:
                continue
            resources[name] = dict(path=name, bytes=len(data),
                                   sha256=hashlib.sha256(data).hexdigest(), source=source)
            decoded = payload(data)
            refs = set()
            if name.endswith('.csb'):
                refs.update(logical(match.decode()) for match in REFERENCES.findall(decoded))
            elif name.endswith('.plist'):
                atlas = plistlib.loads(decoded)
                metadata = atlas.get('metadata', {})
                texture = metadata.get('textureFileName')
                if texture:
                    texture = logical(str(PurePosixPath(name).parent / texture))
                    refs.add(texture)
                    for frame in atlas.get('frames', {}):
                        frame = logical(frame)
                        previous = frames.get(frame)
                        if previous and previous != (name, texture):
                            raise ValueError('Ambiguous atlas frame: ' + frame)
                        frames[frame] = (name, texture)
            elif name.endswith('.fnt'):
                for page in re.findall(rb'\bfile="([A-Za-z0-9_.-]+)"', decoded):
                    refs.add(logical(str(PurePosixPath(name).parent / page.decode())))
            references[name] = sorted(refs)
            pending.extend(sorted(refs - visited))
    unresolved = sorted(name for name in visited if name not in resources and name not in frames)
    used_frames = {name: dict(atlas=frames[name][0], texture=frames[name][1])
                   for name in sorted(visited & frames.keys()) if name not in resources}
    # A frame is usable only when both its declaring atlas and texture are present.
    for frame, spec in used_frames.items():
        if spec['atlas'] not in resources or spec['texture'] not in resources:
            unresolved.append(frame)
    rows = [resources[name] for name in sorted(resources)]
    return dict(schema=1, scope='original-ios-startup-static-ui-dependencies',
                complete_native_release=False, dynamic_tips_recovered=False,
                accounts_or_formations_accessed=False, seeds=list(seeds),
                files=rows, total_bytes=sum(row['bytes'] for row in rows),
                references=references, atlas_frames=used_frames,
                unresolved=sorted(set(unresolved)), static_dependencies_complete=not unresolved)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('ipa', type=Path)
    parser.add_argument('--overlay', type=Path)
    parser.add_argument('--out', type=Path, required=True)
    args = parser.parse_args()
    result = audit(args.ipa, args.overlay)
    args.out.write_text(json.dumps(result, indent=2) + '\n', encoding='utf8')
    print(json.dumps({key: result[key] for key in
                     ('scope', 'total_bytes', 'unresolved', 'static_dependencies_complete')}))
