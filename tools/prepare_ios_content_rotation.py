"""Build the archive URL index and dated event schedule from a local rotation audit."""
import argparse
from datetime import datetime, timedelta, timezone
from hashlib import sha256
import json
from pathlib import Path
import re
from zipfile import ZipFile

PREFIX = 'Payload/QAGL.app/'
EVENT_HASH = '99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873'
SCORE_HASH = 'fa368c850e43757d488e033c8ff93b5b4b86f27790f2660253c04ed63f5ce10b'
CDN_ROOT = 'https://d3d7oy0jwbcovx.cloudfront.net/ios-v8-en-1/rotation/event-art/'
RANK_FIRST = datetime.fromisoformat('2026-11-20T22:05:43.459342+00:00')
REGULAR_FIRST = datetime(2026, 11, 15, tzinfo=timezone.utc)
EXISTING_RANKS = {402901, 403101, 403201}
DAYS = timedelta(days=7)


def scout_entries(audited, sources):
    db = {(r['sha256'], r['size_bytes']): r['art_file']
          for r in sources['database']}
    storage = {(r['name'].split('/')[1], int(r['size'])): r['name']
               for r in sources['storage']}
    seen = set()
    for asset in audited:
        path = asset['path']
        if path.endswith('.jpg'):
            continue  # The archive also includes unrelated story stills.
        digest = asset['sha256']
        identity = (digest, asset['bytes'])
        if path in seen or not re.fullmatch(r'(?:[A-Za-z0-9_.-]+/)*[A-Za-z0-9_.-]+\.png', path):
            raise ValueError(f'Duplicate or unsupported archive path {path}')
        seen.add(path)
        origin = 'database' if identity in db else 'storage'
        location = db.get(identity) or storage.get(identity)
        if location is None:
            raise ValueError(f'Missing archive image {path}')
        yield [path, digest, asset['bytes'], origin, location]


def select_events(rows):
    ranks = [r for r in rows if r['kind'] == 'ranking' and not r['problems']
             and r['id'] not in EXISTING_RANKS]
    regular = [r for r in rows if r['kind'] == 'event' and not r['problems']
               and (400000 < r['id'] < 700000 or 800000 <= r['id'] < 900000 or r['id'] == 702401)]
    # The existing OS Episode 0 practice season uses a separate ID.
    for index, row in enumerate(sorted(ranks, key=lambda r: r['id'])):
        yield row, RANK_FIRST + DAYS * index
    for index, row in enumerate(sorted(regular, key=lambda r: r['id'])):
        yield row, REGULAR_FIRST + DAYS * (index // 2) + timedelta(days=3 * (index % 2))


def event_entries(audited, original, stage, previous):
    schedule = []
    existing = {row['event_id'] for row in previous}
    starts = {
        kind: sorted(datetime.fromisoformat(row['starts_at']) for row in previous
                     if row['kind'] == kind)
        for kind in ('ranking', 'event')
    }
    with ZipFile(original) as ipa:
        for row, start in select_events(audited):
            if row['id'] in existing:
                continue
            kind = row['kind']
            if starts[kind]:
                if kind == 'ranking':
                    gap = DAYS
                else:
                    gap = timedelta(days=3 if starts[kind][-1].weekday() == 6 else 4)
                start = starts[kind][-1] + gap
            starts[kind].append(start)
            artwork = next(f for f in row['files'] if f['path'] == row['banner'])
            filename = Path(artwork['path']).name
            digest = artwork['sha256']
            data = ipa.read(PREFIX + artwork['path'])
            if len(data) != artwork['bytes'] or sha256(data).hexdigest() != digest:
                raise ValueError(f'Banner changed for {row["id"]}')
            target = stage / digest / filename
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(data)
            schedule.append({
                'id': f'{kind}-{row["id"]}-{start:%Y%m%d}', 'event_id': row['id'],
                'title': row['name'], 'kind': kind, 'starts_at': start.isoformat(),
                'ends_at': (start + DAYS).isoformat(),
                'source_sha256': SCORE_HASH if kind == 'ranking' else EVENT_HASH,
                'art_path': artwork['path'], 'art_sha256': digest,
                'art_url': CDN_ROOT + f'{digest}/{filename}', 'art_bytes': artwork['bytes'],
                'files': row['files']
            })
    return schedule


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ('audit', 'archive-sources', 'original', 'output'):
        parser.add_argument(f'--{name}', type=Path, required=True)
    parser.add_argument('--existing-schedule', type=Path)
    args = parser.parse_args()
    audit = json.loads(args.audit.read_text(encoding='utf-8'))
    sources = json.loads(args.archive_sources.read_text(encoding='utf-8'))
    args.output.mkdir(parents=True, exist_ok=True)
    scout = list(scout_entries(audit['scout'], sources))
    previous = (json.loads(args.existing_schedule.read_text(encoding='utf-8'))
                if args.existing_schedule else [])
    events = event_entries(audit['events'], args.original, args.output / 'event-art', previous)
    for key, rows in [('scout', scout), ('events', events)]:
        (args.output / f'{key}.json').write_text(json.dumps(rows, ensure_ascii=True), encoding='utf-8')
    print(f'{len(scout)} Scout URLs; {sum(r["kind"] == "ranking" for r in events)} ranking and '
          f'{sum(r["kind"] == "event" for r in events)} regular events.')


if __name__ == '__main__':
    main()
