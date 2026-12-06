"""Prepare missing ranking headers using original art from the same event."""
import argparse
from datetime import datetime, timedelta, timezone
from hashlib import sha256
import json
from pathlib import Path
import re
from zipfile import ZipFile

from export_ios_online_catalog import Decoder, ROOT, master_schema
from prepare_ios_content_rotation import CDN_ROOT, PREFIX, SCORE_HASH

FIRST = datetime(2026, 12, 2, tzinfo=timezone.utc)


def verified_file(ipa, inventory, path):
    raw = ipa.read(PREFIX + path)
    if len(raw) != inventory[path]['bytes'] or sha256(raw).hexdigest() != inventory[path]['sha256']:
        raise ValueError(f'Installed resource differs from the original: {path}')
    return raw


def prepare(original, installed, audit, output):
    with ZipFile(installed) as app:
        inventory = {f['path']: f for f in json.loads(app.read(PREFIX + 'SAOMDAssetManifest.json'))['files']}
    with ZipFile(original) as ipa:
        event = {e['id']: e for e in Decoder(verified_file(ipa, inventory, 'en/data/event.bin'),
                                            master_schema('event')).decode()['items']}
        links = {e['id']: e['quests'] for e in Decoder(verified_file(ipa, inventory, 'en/data/event_quest_2.bin'),
                                                       master_schema('event_quest_2')).decode()['items']}
        stages = {q['quest_id']: q['stages'] for q in Decoder(verified_file(ipa, inventory, 'en/data/stage.bin'),
                                                             master_schema('stage')).decode()['items']}
        candidates = sorted((r for r in audit['events'] if r['kind'] == 'ranking'
                             and r['problems'] == ['missing top_image']), key=lambda r: r['id'])
        enemy_ids = {enemy['enemy_id'] for row in candidates for q in links[row['id']]
                     for stage in stages.get(q['quest_id'], []) for enemy in stage['f009']}
        enemy_schema = json.loads((ROOT / 'fb/enemies/enemy_1.schema').read_text())
        # Only identity and animation fields are needed to validate stage references.
        for kind in enemy_schema['types']:
            if kind['name'] == 'enemy':
                for index, field in enumerate(kind['fields']):
                    if index not in (0, 3):
                        field['type'] = None
        enemies = {}
        for path in inventory:
            if not re.fullmatch(r'en/data/enemies/enemy_[0-9]+\.bin', path):
                continue
            for row in Decoder(verified_file(ipa, inventory, path), enemy_schema).decode()['items']:
                if row['id'] in enemy_ids:
                    enemies[row['id']] = row['ss_folder'] // 100
        animation_folders = {int(m[1]) for path in inventory
                             if (m := re.match(r'en/ss/unit/enemy_([0-9]+)_[^/]+/[^/]+\.ssbp$', path))}
        schedule = []
        for row in candidates:
            event_id = row['id']
            selected_stages = [s for q in links[event_id] for s in stages.get(q['quest_id'], [])]
            missing = {e['enemy_id'] for s in selected_stages for e in s['f009']
                       if enemies.get(e['enemy_id']) not in animation_folders}
            if missing:
                print(f'{event_id}: unresolved enemy assets {sorted(missing)}')
                continue
            original_event = event[event_id]
            banner = 'en/' + original_event['banner_image']
            top = 'en/' + original_event['top_image']
            if Path(top).parent != Path(banner).parent or not top.endswith('_top.png') or top in inventory:
                raise ValueError(f'Unexpected event header path {top}')
            raw = verified_file(ipa, inventory, banner)
            if not raw.startswith(b'\x89PNG\r\n\x1a\n'):
                raise ValueError(f'Invalid original event banner {banner}')
            art = inventory[banner]
            public_art = output / 'event-art' / art['sha256'] / Path(banner).name
            overlay = output / 'overlay' / top
            for path in (public_art, overlay):
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(raw)
            start = FIRST + timedelta(weeks=len(schedule))
            schedule.append({
                'id': f'ranking-{event_id}-{start:%Y%m%d}', 'event_id': event_id,
                'title': original_event['name'], 'kind': 'ranking', 'source_sha256': SCORE_HASH,
                'starts_at': start.isoformat(), 'ends_at': (start + timedelta(days=7)).isoformat(),
                'art_path': banner, 'art_sha256': art['sha256'], 'art_bytes': len(raw),
                'art_url': CDN_ROOT + f"{art['sha256']}/{Path(banner).name}",
                'files': [art, dict(art, path=top)], 'stages': len(selected_stages)
            })
    if not schedule:
        raise ValueError('No fully recoverable ranking events')
    (output / 'events.json').write_text(json.dumps(schedule, ensure_ascii=True), encoding='utf-8')
    print([(e['event_id'], e['stages']) for e in schedule])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for arg in ('original', 'installed', 'audit', 'output'):
        parser.add_argument(f'--{arg}', type=Path, required=True)
    args = parser.parse_args()
    prepare(args.original, args.installed, json.loads(args.audit.read_text(encoding='utf-8')), args.output)


if __name__ == '__main__':
    main()
