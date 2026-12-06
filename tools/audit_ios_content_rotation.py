"""Audit archived Scout artwork and event rotations against the Test161 assets."""
import argparse
from collections import Counter
from hashlib import sha256
import json
from pathlib import Path, PurePosixPath
from zipfile import ZipFile

from export_ios_online_catalog import Decoder, HASHES, master_schema

PREFIX = 'Payload/QAGL.app/'
PERMANENT = {40010901, 40011001, 40011101, 40019101, 40019201, 40019301,
             906401, 455101, 455201, 455301, 455401, 455501, 455601, 455701,
             455801, 456101, 456201, 475001, 701401, 702501, 702601, 702701,
             800801, 905001, 100000000, 100000001}
GIFT_TYPES = {1, 3, 4, 101}


def audit_events(original, installed, audit):
    with ZipFile(installed) as build:
        manifest = {r['path']: r for r in json.loads(
            build.read(PREFIX + 'SAOMDAssetManifest.json'))['files']}
        bundled = set(build.namelist())
    with ZipFile(original) as source:
        masters = {}
        for name, key in [('event', 'id'), ('event_quest_2', 'id'),
                          ('quest', 'quest_id'), ('quest_level', 'quest_id'),
                          ('stage', 'quest_id')]:
            path = f'en/data/{name}.bin'
            data = source.read(PREFIX + path)
            if sha256(data).hexdigest() != HASHES[name] or manifest[path]['sha256'] != HASHES[name]:
                raise ValueError(f'Original and installed masters differ for {name}')
            masters[name] = {row[key]: row for row in Decoder(data, master_schema(name)).decode()['items']}

    archived = {
        name: {row[key]: row for row in json.loads((audit / f'{name}.json').read_text(encoding='utf-8'))}
        for name, key in [('event_quest_score', 'event_id'), ('event_ranking_reward', 'event_id'),
                          ('event_point_reward', 'event_id'), ('reward_content', 'group_id')]
    }
    results = []
    with ZipFile(original) as source:
        paths = set(source.namelist())
        for event_id, event in masters['event'].items():
            ranked = event['is_ranking'] == 1
            kind = 'ranking' if ranked else 'event'
            if not ranked and (event_id in PERMANENT or event['type'] not in (3, 6, 8)):
                continue
            problems = []
            quest_info = masters['event_quest_2'].get(event_id, {}).get('quests', [])
            quest_ids = {q['quest_id'] for q in quest_info if q['event_id'] == event_id}
            levels = {}
            if not quest_ids:
                problems.append('no original quest list')
            for quest_id in sorted(quest_ids):
                q = masters['quest'].get(quest_id)
                if not q:
                    problems.append(f'quest {quest_id} missing')
                    continue
                if str(q['type']).lower() != 'quest':
                    continue
                stages = masters['stage'].get(quest_id, {}).get('stages', [])
                if not stages or any(not s['f009'] for s in stages):
                    problems.append(f'quest {quest_id} missing battle waves')
                levels[quest_id] = {r['difficulty'] for r in masters['quest_level']
                                    .get(quest_id, {}).get('levels', [])}
                if not levels[quest_id]:
                    problems.append(f'quest {quest_id} missing difficulty')
            if not levels:
                problems.append('no battle quests')
            files = {}
            for field in ('banner_image', 'top_image'):
                image = 'en/' + (event[field] or '')
                if image not in files:
                    if PREFIX + image not in paths or (image not in manifest and PREFIX + image not in bundled):
                        problems.append(f'missing {field}')
                    else:
                        raw = source.read(PREFIX + image)
                        if not raw.startswith(b'\x89PNG\r\n\x1a\n') or (image in manifest and (
                                len(raw) != manifest[image]['bytes'] or sha256(raw).hexdigest() != manifest[image]['sha256'])):
                            problems.append(f'changed {field}')
                        else:
                            files[image] = {'path': image, 'sha256': sha256(raw).hexdigest(), 'bytes': len(raw)}
            if ranked:
                if event['type'] not in (3, 6):
                    problems.append('unsupported ranking mode')
                score = archived['event_quest_score'].get(event_id, {}).get('quest_scores', [])
                score_keys = [(s['quest_id'], s['quest_difficulty']) for s in score if s['event_id'] == event_id]
                if not score_keys or len(set(score_keys)) != len(score_keys) or any(
                        difficulty not in levels.get(q, set()) for q, difficulty in score_keys):
                    problems.append('score rules do not match native difficulties')
                places = [r for r in archived['event_ranking_reward'].get(event_id, {}).get('rewards', [])
                          if r['event_id'] == event_id and r['f003'] == 3]
                points = [r for r in archived['event_point_reward'].get(event_id, {}).get('points', [])
                          if r['event_id'] == event_id]
                if not places or not points:
                    problems.append('missing placement or EP rewards')
                for group in {r['reward_group_id'] for r in places + points}:
                    contents = archived['reward_content'].get(group, {}).get('contents', [])
                    if not contents or any(r['reward_type'] not in GIFT_TYPES for r in contents):
                        problems.append(f'reward group {group} not fully supported')
            elif event['store_label'] or event['event_item_image']:
                problems.append('requires event-specific reward shop or currency')
            results.append({'id': event_id, 'name': event['name'], 'mode': event['type'],
                            'kind': kind, 'banner': 'en/' + event['banner_image'],
                            'files': list(files.values()), 'quest_count': len(quest_ids),
                            'problems': problems})
    return results


def audit_scout(archive):
    with ZipFile(archive) as source:
        assets = []
        for entry in source.infolist():
            suffix = PurePosixPath(entry.filename).suffix.lower()
            if suffix not in ('.png', '.jpg'):
                continue
            asset_path = PurePosixPath(entry.filename)
            if asset_path.is_absolute() or '..' in asset_path.parts:
                raise ValueError('Invalid archive entry')
            raw = source.read(entry)
            signature = b'\x89PNG\r\n\x1a\n' if suffix == '.png' else b'\xff\xd8\xff'
            if not raw.startswith(signature):
                raise ValueError(f'Invalid image {entry.filename}')
            assets.append({'path': entry.filename, 'sha256': sha256(raw).hexdigest(), 'bytes': len(raw)})
    return assets


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ('original', 'installed', 'ranking-master', 'lottery', 'output'):
        parser.add_argument(f'--{name}', type=Path, required=True)
    args = parser.parse_args()
    events = audit_events(args.original, args.installed, args.ranking_master)
    scout = audit_scout(args.lottery)
    args.output.write_text(json.dumps({'events': events, 'scout': scout}, ensure_ascii=True), encoding='utf-8')
    print('Eligible events:', Counter(r['kind'] for r in events if not r['problems']))
    for kind in ('ranking', 'event'):
        print(kind, 'blocked:', Counter(p.split(' ', 1)[0] if p.startswith(('quest ', 'reward group')) else p
                                       for r in events if r['kind'] == kind for p in r['problems']))
    print('Scout images:', len(scout), 'unique hashes:', len({r['sha256'] for r in scout}))


if __name__ == '__main__':
    main()
