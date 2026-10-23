"""Recover Access Key earning links, retaining raw rates and eligibility references.

This is a read-only audit of build555 masters, not a reward grant or a statement
that every historical event/mission is currently available. Mission text and
condition expressions remain in their original master; no evaluator is guessed.
"""
import argparse
import collections
import hashlib
import json
from pathlib import Path

from audit_quest_loot_v88 import audit as loot_audit
from p436_story_master_contract import ASSETS, FB

KEY_IDS = frozenset(range(50001, 50006))


def audit():
    loot = loot_audit()
    groups = {
        int(group): [dict(r) for r in rewards if r['type'] == 1 and r['id'] in KEY_IDS]
        for group, rewards in loot['rewardGroups'].items()
    }
    groups = {group: rewards for group, rewards in groups.items() if rewards}
    drops = []
    for quest in loot['quests']:
        for stage in quest['stages']:
            for enemy_index, enemy in enumerate(stage['enemies']):
                for content in loot['drops'].get(enemy['dropId'], []):
                    for row_index, row in enumerate(content['rows']):
                        rewards = groups.get(row['reward_group_id'])
                        if rewards:
                            drops.append({
                                'quest_id': quest['questId'], 'stage_id': stage['id'],
                                'enemy_index': enemy_index, 'enemy_id': enemy['enemyId'],
                                'difficulty_raw': enemy['difficulty'],
                                'spawn_rate_raw': enemy['spawnRateRaw'],
                                'drop_id': enemy['dropId'], 'slot_raw': content['slot_raw'],
                                'row_index': row_index, 'row': dict(row), 'keys': rewards,
                            })
    missions = []
    points = []
    sources = dict(loot['sources'])
    for name in ('mission', 'event_point_reward'):
        data = (ASSETS / (name + '.bin')).read_bytes()
        sources[name] = hashlib.sha256(data).hexdigest()
        fb = FB(data)
        for record in fb.table_vector(fb.root(), 0):
            if name == 'mission':
                group = fb.scalar_u32(record, 6)
                if group in groups:
                    missions.append({
                        'mission_id': fb.scalar_u32(record, 0),
                        'mission_type_raw': fb.scalar_u8(record, 3),
                        'required_mission': fb.scalar_u32(record, 5),
                        'reward_group_id': group, 'category': fb.scalar_u32(record, 7),
                        'keys': groups[group], 'condition_source': 'mission.bin:field4',
                    })
            else:
                for point in fb.table_vector(record, 1):
                    group = fb.scalar_u32(point, 2)
                    if group in groups:
                        event = fb.scalar_u32(record, 0)
                        if fb.scalar_u32(point, 0) != event:
                            raise ValueError('Event point parent mismatch')
                        points.append({
                            'event_id': event, 'points': fb.scalar_u32(point, 1),
                            'reward_group_id': group, 'f003': fb.scalar_u32(point, 3),
                            'f004': fb.scalar_u32(point, 4), 'keys': groups[group],
                        })
    linked = {r['id'] for source in drops + missions + points for r in source['keys']}
    return {
        'version': 88, 'master_build': 555, 'sources': sources,
        'enemy_drops': drops, 'missions': missions, 'event_points': points,
        'key_reward_groups': groups,
        'keys_without_linked_earning_source': sorted(KEY_IDS - linked),
        'unresolved_drop_references': loot['unresolvedReferences'],
        'rng_semantics_verified': False, 'eligibility_evaluator_verified': False,
        'live_grants_enabled': False,
    }


def summary(value):
    return {
        'drop_rows': len(value['enemy_drops']),
        'drop_quests': len({r['quest_id'] for r in value['enemy_drops']}),
        'missions': len(value['missions']), 'event_point_milestones': len(value['event_points']),
        'keys_without_linked_earning_source': value['keys_without_linked_earning_source'],
        'drop_raw_rates': sorted({r['row']['drop_rate_raw'] for r in value['enemy_drops']}),
        'linked_source_counts': dict(collections.Counter(
            r['id'] for source in value['enemy_drops'] + value['missions'] + value['event_points']
            for r in source['keys'])),
    }


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    value = audit()
    args.output.write_text(json.dumps(value, indent=2) + '\n', encoding='utf-8')
    print(json.dumps(summary(value), indent=2))
