"""Recover exact IPA encounter/drop/banner references, without invented RNG rules."""
import argparse, hashlib, json, sys, zipfile
from collections import defaultdict
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
sys.path[:0]=[str(ROOT),str(ROOT/'tools')]
from flatbuffer import Decoder
from ccz import decode as decode_ccz
HASHES={
 'stage':'afa80380e46061d10eb3c3fcad5ae46fe407ba582fd6b416fb7e773e43fcd22d',
 'drop':'9a6f743c91f080b26ac4e73ea797d87029391a8b6cf50a6893495eff9cdb88de',
 'event':'99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873',
 'event_quest_2':'8dd51db8cc2c222992e270eb32485b1737a9623200e3cd6b3b4d17860c4b45c4',
 'event_floor_reward':'ae029a3bc327ed8e8211eb4200966edb72f98c0dd48c0acd1435bd08b0239352',
 'reward_content':'16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf',
 'title':'516a7ee75949aef540d1b2932ce195463b6f6ed9b15fd67548895cce3889e223',
 'quest':'c308f44c2e126305e6ad7017be00ab0f0888a63a6a0f90fbb405503ce2349e6b',
 'quest_level':'a7753d5314997ad4e50b5e1bd8b439c3b840f8ef5d93707e9acdb148bbc685bc',
 'event_pvp_rank_condition':'9a6ec89d1fd4a884d4519c0058e98b4b117ef5f9032445042d724ed2f870aae2',
 'event_pvp_rank_first_reach_reward':'8666d0806001bd6999fbb7ad015af50e7270c342622df39677c11f63595a9422',
}

HISTORICAL_HASHES = {
    'stage': '301a0b4256a866d0532dd3919376aca74205a46c5293cdcd1a9c9ce3147b2f86',
    'event': '30e65577b5537fc7d0317d6d29796f48ea0d5fad95370e23660a27dd73785573',
    'event_quest_2': '92fdcff2b738cb1646e273f38266215b30c9f95cb48ae4874128b480e47b0a21',
    'event_floor_reward': '67b2554bcee015473734e4f8eb56561c13a48e1d29861bd3e6d028e192d641a0',
    'reward_content': 'b73173db0443069e78e94584f69571fe297b7560bac91342cb739805480d3961',
    'title': 'd70d62e119a12dc71cd857a5710e79976334992926078ebc27c93e64e2439253',
    'tower': 'bbfef4a4d5d11994026af1dbc9a9a4ed2d3b3ea42e82d555dcb8110f073feaf2',
    'tower_floor': 'bbfef4a4d5d11994026af1dbc9a9a4ed2d3b3ea42e82d555dcb8110f073feaf2',
}


def master_schema(name):
    schema = json.loads((ROOT / 'fb' / (name + '.schema')).read_text())
    if name == 'stage':
        # Keep original slot indexes and known scalar/reference fields.
        fields = {'root': {1}, 'quest_info': {0, 1, 2}, 'stage': {0, 1, 2, 3, 9, 26}}
        for kind in schema['types']:
            selected = fields.get(kind['name'])
            if selected is not None:
                for index, field in enumerate(kind['fields']):
                    if index not in selected:
                        field['type'] = None
    if name == 'quest':
        schema['types'][0]['fields'][1]['type'] = None
    if name == 'quest_level':
        schema['types'][2]['fields'][13]['type'] = None
    return schema


def historical_floor_catalog(pack, current):
    tables = {}
    with zipfile.ZipFile(pack) as archive:
        for name, expected in HISTORICAL_HASHES.items():
            raw = archive.read(f'data/{name}.bin')
            if hashlib.sha256(raw).hexdigest() != expected:
                raise ValueError(f'Original 1.42.93 master mismatch: {name}')
            if name not in ('tower', 'tower_floor'):
                tables[name] = Decoder(decode_ccz(raw), master_schema(name)).decode()

    links = by_id(tables['event_quest_2']['items'], 'id')
    stages = by_id(tables['stage']['items'], 'quest_id')
    floor_rewards = by_id(tables['event_floor_reward']['f000'], 'event_id')
    rewards = by_id(tables['reward_content']['items'], 'group_id')
    titles = by_id(tables['title']['items'], 'id')
    dungeons = []
    for event in tables['event']['items']:
        if event['type'] not in (7, 11, 17):
            continue
        event_id = event['id']
        floors = []
        for link in links[event_id]['quests']:
            quest_id = link['quest_id']
            if link['event_id'] != event_id:
                raise ValueError(f'Foreign historical quest: {event_id}/{quest_id}')
            for stage in stages.get(quest_id, {}).get('stages', []):
                if stage['quest_id'] != quest_id:
                    raise ValueError(f'Foreign historical stage: {stage["id"]}')
                if stage['floor'] > 0:
                    floors.append(stage)
        floors.sort(key=lambda row: row['floor'])
        if event['type'] == 7 and [row['floor'] for row in floors] != list(range(1, 101)):
            raise ValueError(f'Historical standard dungeon {event_id} must contain 100 floors')
        dungeons.append({
            'event_id': event_id,
            'name': event['name'],
            'type_raw': event['type'],
            'floors_without_archived_enemies': [row['floor'] for row in floors if not row['f009']],
            'floors_with_archived_enemies_raw': [row for row in floors if row['f009']],
            'floor_milestones': floor_milestones(event_id, floor_rewards[event_id]['f000'],
                                                 {row['floor'] for row in floors}, rewards, titles),
        })
    return {
        'version': '1.42.93',
        'source_hashes': HISTORICAL_HASHES,
        'absent_from_ios_event_definitions': sorted(
            {event['event_id'] for event in dungeons} - {event['event_id'] for event in current}
        ),
        'dungeons': dungeons,
    }


def by_id(rows, key):
    index = {row[key]: row for row in rows}
    if len(index) != len(rows):
        raise ValueError(f'Duplicate master identity: {key}')
    return index


def floor_milestones(event_id, rows, numbered_floors, rewards, titles):
    milestones = []
    for row in sorted(by_id(rows, 'floor').values(), key=lambda row: (row['quantity'], row['floor'])):
        floor = row['quantity']
        if row['event_id'] != event_id or floor not in numbered_floors:
            raise ValueError(f'Unknown or foreign milestone floor: {event_id}/{floor}')
        group = rewards.get(row['reward'])
        if not group or not group['contents']:
            raise ValueError(f'Missing milestone reward group: {event_id}/{floor}')
        contents = []
        for content in group['contents']:
            if content['group'] != row['reward']:
                raise ValueError(f'Foreign reward in milestone group {row["reward"]}')
            reward = dict(content)
            if content['reward_type'] == 101:
                title = titles.get(content['reward_id'])
                if not title or not title['name'] or content['amount'] != 1:
                    raise ValueError(f'Invalid title in milestone group {row["reward"]}')
                reward['title'] = title
            contents.append(reward)
        milestones.append({'floor': floor, 'master': row, 'rewards': contents})
    return milestones


def event_modes(tables, events, stages):
    quests = by_id(tables['quest']['items'], 'quest_id')
    levels = by_id(tables['quest_level']['items'], 'quest_id')
    links = by_id(tables['event_quest_2']['items'], 'id')
    floor_rewards = by_id(tables['event_floor_reward']['f000'], 'event_id')
    ranks = by_id(tables['event_pvp_rank_condition']['event_pvp_rank_conditions'], 'event_id')
    rank_rewards = by_id(tables['event_pvp_rank_first_reach_reward']['event_pvp_rank_first_reach_rewards'], 'event_id')
    rewards = by_id(tables['reward_content']['items'], 'group_id')
    titles = by_id(tables['title']['items'], 'id')
    dungeons = []
    pvp = []
    for event in events:
        event_id = event['event_id']
        kind = event['type_raw']
        if kind not in (7, 11, 12, 17):
            continue
        linked = links[event_id]['quests']
        if not linked or any(row['event_id'] != event_id for row in linked):
            raise ValueError(f'Empty or foreign event quest group: {event_id}')
        details = []
        for quest_id in by_id(linked, 'quest_id'):
            quest = quests[quest_id]
            level_rows = levels.get(quest_id, {}).get('levels', [])
            if any(row['quest_id'] != quest_id for row in level_rows):
                raise ValueError(f'Foreign level row for quest {quest_id}')
            details.append({
                'quest_id': quest_id,
                'name': quest['name'],
                'quest_type': quest['type'],
                'difficulties': [row['difficulty'] for row in level_rows],
                'stages': stages.get(quest_id, []),
            })
        if kind == 12:
            conditions = ranks[event_id]['ranks']
            first_reach = rank_rewards[event_id]['rank_rewards']
            if any(row['event_id'] != event_id for row in conditions + first_reach):
                raise ValueError(f'Foreign PvP season row: {event_id}')
            by_id(first_reach, 'rank')
            if any(row['reward_group_id'] not in rewards for row in first_reach):
                raise ValueError(f'Unknown PvP reward group in event {event_id}')
            pvp.append({
                'event_id': event_id,
                'quests': details,
                'rank_conditions_raw': conditions,
                'first_reach_rewards': first_reach,
            })
            continue
        numbered_stages = sorted(
            (stage for quest in details for stage in quest['stages'] if stage['floor_raw']),
            key=lambda stage: stage['floor_raw'],
        )
        if kind == 7 and [stage['floor_raw'] for stage in numbered_stages] != list(range(1, 101)):
            raise ValueError(f'Standard dungeon {event_id} must contain floors 1 through 100')
        milestones = floor_rewards[event_id]['f000']
        missing = [stage['floor_raw'] for stage in numbered_stages if not stage['enemies']]
        dungeons.append({
            'event_id': event_id,
            'event_type_raw': kind,
            'quests': details,
            'floor_rewards_raw': milestones,
            'floor_milestones': floor_milestones(event_id, milestones,
                                                 {stage['floor_raw'] for stage in numbered_stages}, rewards, titles),
            'floors_with_archived_enemies': len(numbered_stages) - len(missing),
            'floors_without_archived_enemies': missing,
        })
    return {
        'dungeons': dungeons,
        'bullet_of_bullets': pvp,
        'pvp_rank_tables_without_playable_event_entry': sorted(
            (ranks.keys() | rank_rewards.keys()) - {event['event_id'] for event in pvp}
        ),
    }


def export(ipa,out,historical_pack=None):
 tables={}
 with zipfile.ZipFile(ipa) as archive:
  paths=set(archive.namelist())
  for name,expected in HASHES.items():
   raw=archive.read('Payload/QAGL.app/en/data/'+name+'.bin')
   if hashlib.sha256(raw).hexdigest()!=expected:raise ValueError('Original master mismatch: '+name)
   schema=master_schema(name)
   if name=='stage':
    # Preserve the existing public catalogue columns.
    enemy_fields={0,1,5,7,9,13,14,15,16,20,21,22}
    enemy_schema=next(kind for kind in schema['types'] if kind['name']=='Table_2')
    for index,field in enumerate(enemy_schema['fields']):
     if index not in enemy_fields:field['type']=None
   tables[name]=Decoder(raw,schema).decode()
  quests=tables['stage']['items'];floors=[];stages=defaultdict(list);seen=set();enemy_count=0
  drops={r['id'] for r in tables['drop']['drops']};missing_drops=set()
  for q in quests:
   for stage in q['stages']:
    if stage['quest_id']!=q['quest_id'] or stage['id'] in seen:raise ValueError('Stage identity mismatch')
    seen.add(stage['id']);enemies=[]
    for enemy in stage['f009']:
     # 'boss' is an enum with values beyond booleans; preserve it as raw.
     row=dict(enemy);row['boss_flag_raw']=row.pop('boss');row['spawn_rate_raw']=row.pop('spawn_rate');enemies.append(row);enemy_count+=1
     if enemy['drop_id'] and enemy['drop_id'] not in drops:missing_drops.add(enemy['drop_id'])
    encounter={'quest_id':q['quest_id'],'stage_id':stage['id'],'floor_raw':stage['floor'],'enemies':enemies,
               'background_id':stage['background_id'],'bgm_id':stage['bgm_id']}
    stages[q['quest_id']].append(encounter)
    if stage['floor']>0:floors.append(encounter)
  events=[]
  for event in tables['event']['items']:
   asset=event['banner_image'];events.append({'event_id':event['id'],'name':event['name'],'type_raw':event['type'],'banner_image':asset,'banner_file_present':bool(asset and 'Payload/QAGL.app/en/'+asset in paths)})
 modes=event_modes(tables,events,stages)
 graph={'version':1,'source_hashes':HASHES,'floor_stages':floors,'events':events,'event_quest_links':tables['event_quest_2']['items'],
        'event_modes':modes,
        'drops_raw':tables['drop']['drops'],'reward_groups':tables['reward_content']['items'],'floor_rewards_raw':tables['event_floor_reward'],
        'unresolved_drop_ids':sorted(missing_drops),'rng_semantics_verified':False,'live_grants_enabled':False,
        'limits':['A positive floor field alone does not classify an event as FCE.','No community database ID is used as an original game ID.','Raw drop_rate is not an independently verified probability.','Boss/spawn enum semantics are preserved, not guessed.','Event reward records are not per-run drops.','Empty enemy lists indicate missing encounter data, not clearable floors.']}
 if historical_pack:
  graph['historical_floor_archive']=historical_floor_catalog(historical_pack,modes['dungeons'])
 out.write_text(json.dumps(graph,ensure_ascii=False,separators=(',',':')),encoding='utf-8')
 return {'source_hashes':HASHES,'stage_quests':len(quests),'stages':len(seen),'enemy_records':enemy_count,'positive_floor_stages':len(floors),'event_records':len(events),'event_quest_groups':len(tables['event_quest_2']['items']),'drop_groups':len(drops),'unresolved_drop_ids':sorted(missing_drops),'output_sha256':hashlib.sha256(out.read_bytes()).hexdigest(),
         'bullet_of_bullets_events':len(modes['bullet_of_bullets']),
         'dungeons':len(modes['dungeons']),
         'dungeon_floors_without_archived_enemies':sum(len(event['floors_without_archived_enemies']) for event in modes['dungeons']),
         'account_or_formation_accessed':False,'live_grants_enabled':False}
if __name__ == '__main__':
 parser = argparse.ArgumentParser()
 parser.add_argument('ipa', type=Path)
 parser.add_argument('--out', type=Path, required=True)
 parser.add_argument('--report', type=Path, required=True)
 parser.add_argument('--historical-master-pack', type=Path, help='Original 1.42.93 1_1003.zip')
 args = parser.parse_args()
 report = export(args.ipa, args.out, args.historical_master_pack)
 args.report.write_text(json.dumps(report, indent=2) + '\n')
 print(json.dumps(report, indent=2))
