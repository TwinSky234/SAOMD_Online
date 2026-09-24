"""Reconstruct a build-555 offline roster candidate; never import or modify saves.

Requires decoded infinity_used_ids, character and character_max_level_rarity.
The result describes static loader behavior, not a capture of a running device.
"""
import argparse
import hashlib
import json
from pathlib import Path


def positive(value, name):
    if type(value) is not int or not 0 < value < 2**31:
        raise ValueError(f'Invalid {name}')
    return value


def reconstruct(entries, characters, level_rows):
    masters = {}
    for row in characters:
        key = positive(row['id'], 'master ID')
        if key in masters:
            raise ValueError('Duplicate character master ID')
        masters[key] = row
    levels = {}
    for row in level_rows:
        rarity = positive(row['rarity'], 'rarity')
        if rarity in levels:
            raise ValueError('Duplicate rarity level row')
        levels[rarity] = positive(row['max_level'], 'max level')
    owned, skipped, seen = [], [], set()
    for row in entries:
        if type(row['type']) is not int:
            raise ValueError('Invalid roster type')
        if row['type'] != 1:
            continue
        master_id = positive(row['object_id'], 'roster master ID')
        if master_id in seen:
            raise ValueError('Repeated character roster entry needs explicit review')
        seen.add(master_id)
        master = masters.get(master_id)
        if master is None:
            skipped.append(master_id)
            continue
        rarity = positive(master['rarity'], 'character rarity')
        if rarity not in levels:
            raise ValueError('Missing rarity max-level data')
        # DummyDriver increments the owned ID only after successful construction.
        owned.append({'native_id': len(owned) + 1, 'character_id': master_id,
                      'level': positive(levels[rarity] + 4 * 5, 'offline level')})
    return {'scope': 'static-offline-roster-candidate', 'device_verified': False,
            'characters': owned, 'skipped_missing_master_ids': skipped}


def build(decoded):
    decoded = Path(decoded)
    sources = {}
    values = {}
    manifest = json.loads((decoded / 'manifest.json').read_text())
    for name in ('infinity_used_ids', 'character', 'character_max_level_rarity'):
        raw = (decoded / (name + '.json')).read_bytes()
        digest = hashlib.sha256(raw).hexdigest()
        record = next((r for r in manifest if r.get('source') == name + '.bin'), None)
        if not record or record.get('status') != 'decoded' or record.get('json_sha256') != digest:
            raise ValueError(f'Missing or mismatched conversion manifest for {name}')
        sources[name] = {'json_sha256': digest, 'bin_sha256': record['sha256']}
        values[name] = json.loads(raw)
    report = reconstruct(values['infinity_used_ids']['items'], values['character']['items'],
                         values['character_max_level_rarity']['character_max_level_rarity'])
    report['sources'] = sources
    pool = {c['id'] for c in values['character']['items'] if c['rarity'] >= 4}
    owned = {c['character_id'] for c in report['characters']}
    report['personal_pool_comparison'] = {
        'pool_size': len(pool), 'already_in_offline_roster': len(pool & owned),
        'not_in_offline_roster': sorted(pool - owned),
    }
    return report


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--decoded', default='decoded')
    parser.add_argument('--output', required=True)
    args = parser.parse_args()
    report = build(args.decoded)
    Path(args.output).write_text(json.dumps(report, indent=2) + '\n')
