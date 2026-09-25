"""Recover banner references without inventing server-side pools or prices."""
import json
from pathlib import Path
from collections import defaultdict

def recover(rows):
    groups = defaultdict(list)
    for row in rows:
        if row['type'] in (1, 2):
            groups[(row['type'], row['f004'])].append(row)
    return {
        'source': 'decoded/banner.json',
        'scope': 'references preserved in supplied offline assets, not all historical releases',
        'entries': [{
            'kind': 'character' if kind == 1 else 'weapon',
            'source_target_id': target,
            'source_target_field': 'f004 (schema meaning not independently verified)',
            'source_records': records,
            'image_paths': sorted({r['image'] for r in records}),
            'pool': None, 'rates': None, 'prices': None,
            'status': 'needs_original_pool', 'playable': False,
        } for (kind, target), records in sorted(groups.items())],
    }

if __name__ == '__main__':
    root = Path(__file__).resolve().parents[1]
    result = recover(json.loads((root/'decoded/banner.json').read_text())['items'])
    (root/'catalog/recovered_banners.json').write_text(json.dumps(result, indent=2)+'\n')
    print(f"Recovered {len(result['entries'])} grouped references; no pools inferred.")
