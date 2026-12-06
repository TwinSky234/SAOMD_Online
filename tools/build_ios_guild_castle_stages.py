"""Generate an unpublished Guild Castle stage master from recovered encounters."""

import argparse
import hashlib
import json
from pathlib import Path

from build_ios_floor_clearing_stage import original_rows, table_fields, write_encounter
from export_ios_online_catalog import ROOT, master_schema
from flatbuffer import Decoder


# A source stage can be reused at the Castle's advertised enemy level.
# The original guild server's wave and loot payloads were absent from the archives.
COMMON = {
    1: 400107101, 2: 400107102, 3: 400107201, 4: 400107202,
    11: 101000501, 12: 101000502, 13: 101000601, 14: 101300701,
    16: 400106101, 17: 400106102, 18: 400106201, 19: 400106203,
}
OCEAN = {
    **COMMON, 5: 100200602, 6: 400107101, 7: 400107102, 8: 401901001, 9: 401901101,
    10: 491500301, 15: 460201102, 20: 101301001, 21: 401901001, 22: 401901101,
    23: 407600802, 24: 401901201, 25: 491500401,
}
GLEAMING = {
    **COMMON, 5: 401900801, 6: 401901001, 7: 401901101, 8: 407600802, 9: 401901201,
    10: 401901002, 15: 407601301, 20: 401901102, 21: 401901001, 22: 401901101,
    23: 407600802, 24: 401901201, 25: 407601901,
}
EVENTS = {450101: OCEAN, 450201: GLEAMING}
BOSS_FLOORS = {5, 10, 15, 20, 25}
FOOTAGE = 'https://www.youtube.com/watch?v=YfmW6aZy_PA'


def archived_enemies(template):
    enemies = template['f009']
    variants = {row['difficulty'] for row in enemies}
    selected = 2 if 2 in variants else min(variants)
    return [row for row in enemies if row['difficulty'] == selected]


def reconstruct(source, event_master, quest_master, base=None):
    original_rows('stage', source)
    source = base if base is not None else source
    quests = Decoder(source, master_schema('stage')).decode()['items']
    events = original_rows('event_quest_2', event_master)
    quest_masters = {row['quest_id']: row for row in original_rows('quest', quest_master)}
    by_stage = {stage['id']: stage for quest in quests for stage in quest['stages']}
    indexes = {quest['quest_id']: i for i, quest in enumerate(quests)}
    schema = master_schema('stage')
    original = Decoder(source, schema)
    result = bytearray(source)
    root = original.indirect(0)
    root_fields, _ = table_fields(original, root)
    quest_vector = original.indirect(root + root_fields[1])
    full_schema = json.loads((ROOT / 'fb/stage.schema').read_bytes())
    stage_fields = next(t['fields'] for t in full_schema['types'] if t['name'] == 'stage')
    enemy_fields = next(t['fields'] for t in schema['types'] if t['name'] == 'Table_2')
    report = []
    for event in events:
        if event['id'] not in EVENTS:
            continue
        templates = EVENTS[event['id']]
        seen_floors = []
        for checkpoint, entry in enumerate(event['quests'], 1):
            quest_id = entry['quest_id']
            if entry['f005'] != (1 if checkpoint <= 6 else 2):
                raise ValueError('Archived teleport gate grouping changed')
            index = indexes[quest_id]
            stages = quests[index]['stages']
            quest_table = original.indirect(quest_vector + 4 + index * 4)
            quest_fields, _ = table_fields(original, quest_table)
            stage_vector = original.indirect(quest_table + quest_fields[1])
            master = quest_masters[quest_id]
            level = int(master['warning'].split('Enemy Lv: ', 1)[1].splitlines()[0])
            for position, stage in enumerate(stages):
                floor = stage['floor']
                seen_floors.append(floor)
                template_id = templates[floor]
                rows = [dict(enemy) for enemy in archived_enemies(by_stage[template_id])]
                # The original Gleaming finale says multiple bosses. Reuse
                # another archived Gleaming-style boss as a second opponent.
                if event['id'] == 450201 and floor == 25:
                    second = dict(archived_enemies(by_stage[407601701])[0])
                    second.update(local_enemy_id=2, position_x=2250.0, position_z=265.0)
                    rows.append(second)
                for row in rows:
                    row.update(difficulty=2, enemy_level=level, drop_id=0)
                if len({row['local_enemy_id'] for row in rows}) != len(rows):
                    raise ValueError('Duplicate enemy in stage')
                if any(row['boss'] == 2 for row in rows) != (floor in BOSS_FLOORS):
                    raise ValueError('Boss template does not match floor type')
                if event['id'] == 450101 and floor in (10, 25):
                    if {row['enemy_id'] for row in rows} != {1100268 if floor == 10 else 1100269, 2140027}:
                        raise ValueError('Captain Diyavol and cannon template changed')
                write_encounter(original, result, stage_vector + 4 + position * 4,
                                stage_fields, enemy_fields, {'floor': floor}, rows)
                stage['f009'] = rows
                report.append(dict(event=event['id'], floor=floor, stage=stage['id'],
                                   checkpoint=quest_id, gate=entry['f005'], source_stage=template_id,
                                   background=stage['background_id'], enemy_level=level,
                                   enemy_ids=sorted({enemy['enemy_id'] for enemy in rows}),
                                   enemy_count=len(rows), source='reconstructed from an archived encounter'))
        if seen_floors != list(range(1, 26)):
            raise ValueError('Expected all 25 original floors in order')
    if len(report) != 50 or Decoder(bytes(result), schema).decode()['items'] != quests:
        raise ValueError('Guild stage round-trip verification failed')
    return bytes(result), report


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('masters', type=Path)
    parser.add_argument('stage', type=Path)
    parser.add_argument('report', type=Path)
    parser.add_argument('--base', type=Path)
    args = parser.parse_args()
    def read(name):
        return (args.masters / (name + '.bin')).read_bytes()
    stage, floors = reconstruct(read('stage'), read('event_quest_2'), read('quest'),
                                args.base.read_bytes() if args.base else None)
    args.stage.write_bytes(stage)
    args.report.write_text(json.dumps({
        'stage_sha256': hashlib.sha256(stage).hexdigest(),
        'castle_ocean_original_playthrough': FOOTAGE,
        'wave_source': 'archived stage templates with the original castle floor order and advertised levels',
        'unverified': ['original spawn sequences', 'cannon barrier behavior', 'battle drops', 'on-device playback'],
        'floors': floors,
    }, indent=2) + '\n', encoding='utf-8')
    print(f'Validated {len(floors)} reconstructed floors.')
