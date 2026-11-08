"""Export numeric reward/objective facts, never player state or server roll rules."""
import argparse, hashlib, json, sys, zipfile
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ROOT / 'tools'))
from flatbuffer import Decoder

HASHES = {
 'quest_level': 'a7753d5314997ad4e50b5e1bd8b439c3b840f8ef5d93707e9acdb148bbc685bc',
 'bonus_mission': 'f2b59e77b4f2f155000e25fc78aae1b62e62c6fc29a80f7c9f7323fa361e6932',
 'bonus_mission_contents': '91c3e5dc927e7e4181f143dc9e67cc409a63493cf57d6085a6503ef7a3215eb8',
 'character_level': '2d4d9192003bb3e5fe17fd699bc3683d8378ed463d853bd8e147af1c02301d4a',
 'character_max_level_rarity': '1493e33581d9783541adb0b01900d95027fecfe111a37f655ce4726dff867c7b',
}

def build(ipa, header, bonus_json=None):
 tables = {}
 with zipfile.ZipFile(ipa) as archive:
  for name, digest in HASHES.items():
   raw = archive.read('Payload/QAGL.app/en/data/' + name + '.bin')
   if hashlib.sha256(raw).hexdigest() != digest: raise ValueError('Original master mismatch: ' + name)
   tables[name] = next(iter(Decoder(raw, json.loads((ROOT / 'fb' / (name + '.schema')).read_text())).decode().values()))
 contents = {x['mission_contents_id']: x for x in tables['bonus_mission_contents']}
 groups = {x['bonus_mission_id']: x['bonus_mission_details'] for x in tables['bonus_mission']}
 levels = sorted((l for q in tables['quest_level'] for l in q['levels']), key=lambda l: (l['quest_id'], l['difficulty']))
 seen = {}; rows = []; duplicates = 0
 for level in levels:
  key = (level['quest_id'], level['difficulty'])
  objectives = []; first = 0
  for item in sorted(groups.get(level['bonus_missions_id'], []), key=lambda x: x['slot']):
   if item['slot'] == 0: first = item['reward_group_id']; continue
   c = contents[item['bonus_mission_contents_id']]
   objectives.append('{%d,%d,%d,%d}' % (item['slot'], c['bonus_mission_type'], c['condition'], item['reward_group_id']))
  if len(objectives) > 3: raise ValueError('Unsupported objective count')
  objectives += ['{0,0,0,0}'] * (3 - len(objectives))
  values = [level[k] for k in ('quest_id','difficulty','clear_s_rank_time','clear_a_rank_time','clear_b_rank_time','clear_rank_exp','clear_character_exp','clear_gold')]
  row = ' {' + ','.join(map(str, values + [first])) + ',{{' + '},{'.join(x[1:-1] for x in objectives) + '}}},\n'
  if key in seen:
   if seen[key] != row: raise ValueError('Conflicting reward facts')
   duplicates += 1; continue
  seen[key] = row; rows.append(row)
 text = '''#pragma once
#include <algorithm>
#include <cstdint>
#include <iterator>
namespace saomd {
// Generated from hash-pinned original masters. Amounts are facts, not delivery rules.
struct QuestObjectiveMaster {std::uint32_t slot,type,condition,rewardGroup;};
struct QuestRewardMaster {
 std::uint32_t quest,difficulty,sTime,aTime,bTime,rankExp,characterExp,gold,firstRewardGroup;
 QuestObjectiveMaster objectives[3];
};
inline constexpr QuestRewardMaster QuestRewardMasters[]={
''' + ''.join(rows) + '''};
inline const QuestRewardMaster *questRewardMaster(std::uint32_t quest,unsigned difficulty){
 auto first=std::begin(QuestRewardMasters),last=std::end(QuestRewardMasters);
 auto key=std::uint64_t(quest)*256+difficulty;
 auto row=std::lower_bound(first,last,key,[](const auto &a,auto id){return std::uint64_t(a.quest)*256+a.difficulty<id;});
 return row!=last&&row->quest==quest&&row->difficulty==difficulty?row:nullptr;
}
// Raw original table values. Interpretation and party EXP allocation require
// separate native verification; these arrays must not be used as guessed rules.
inline constexpr std::uint32_t CharacterLevelMasterExp[]={
''' + ','.join(str(r['max_exp']) for r in sorted(tables['character_level'],key=lambda r:r['level'])) + '''};
inline constexpr std::uint32_t CharacterBaseRarityCaps[]={0,'''+','.join(str(r['max_level']) for r in sorted(tables['character_max_level_rarity'],key=lambda r:r['rarity']))+'''};
}
'''
 if header is not None: header.write_text(text, newline='\n')
 if bonus_json is not None:
  bonus_json.write_text(json.dumps({
   'sources': {name: HASHES[name] for name in ('bonus_mission', 'bonus_mission_contents')},
   'groups': {group: sorted([
    [row['slot'], contents[row['bonus_mission_contents_id']]['bonus_mission_type'] if row['slot'] else 0,
     contents[row['bonus_mission_contents_id']]['condition'] if row['slot'] else 0, row['reward_group_id']]
    for row in rows
   ]) for group, rows in sorted(groups.items())},
  }, separators=(',', ':'))+'\n', encoding='utf8')
 return dict(source_entries=len(levels),difficulties=len(rows),identical_reward_duplicates=duplicates,character_levels=len(tables['character_level']),sources=HASHES,header_sha256=hashlib.sha256(text.encode()).hexdigest(),player_data_accessed=False,rewards_granted=False)

if __name__ == '__main__':
 parser=argparse.ArgumentParser();parser.add_argument('ipa',type=Path);parser.add_argument('--header',type=Path)
 parser.add_argument('--bonus-json',type=Path)
 args=parser.parse_args()
 if not (args.header or args.bonus_json): parser.error('choose --header and/or --bonus-json')
 print(json.dumps(build(args.ipa,args.header,args.bonus_json),indent=2))
