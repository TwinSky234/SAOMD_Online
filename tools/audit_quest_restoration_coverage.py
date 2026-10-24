"""Read-only coverage of quest persistence and deterministic reward references.

Build510 request strings and build555 master tables are kept separate. This
report never equates a drop rate with a recovered server roll algorithm.
"""
import argparse,hashlib,json,sys,zipfile
from pathlib import Path
from collections import Counter
from audit_online_feature_surface import APK_SHA,ELF_SHA,ELF_ENTRY
from flatbuffer import Decoder
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT))
PINNED={'quest':'c308f44c2e126305e6ad7017be00ab0f0888a63a6a0f90fbb405503ce2349e6b',
        'quest_level':'a7753d5314997ad4e50b5e1bd8b439c3b840f8ef5d93707e9acdb148bbc685bc',
        'quest_condition':'184cc944401c825b98648190804634456c37bc99ef325a45b0fe34464f90b409'}

def audit(apk):
 with apk.open('rb') as f:
  if hashlib.file_digest(f,'sha256').hexdigest()!=APK_SHA:raise ValueError('original APK hash differs')
 with zipfile.ZipFile(apk) as z:
  raw=z.read(ELF_ENTRY)
  if hashlib.sha256(raw).hexdigest()!=ELF_SHA:raise ValueError('original engine hash differs')
 hashes={}
 def table(name):
  p=ROOT/'split_InstallTimeAssetPack/assets'/f'{name}.bin';data=p.read_bytes();hashes[name]=hashlib.sha256(data).hexdigest()
  if name in PINNED and hashes[name]!=PINNED[name]:raise ValueError('runtime master hash differs '+name)
  return Decoder(data,json.loads((ROOT/'fb'/f'{name}.schema').read_text())).decode()
 quests=table('quest')['items'];appearances=table('quest_appearance')['items'];levels=table('quest_level')['items'];conditions=table('quest_condition')['quest_conditions'];rewards=table('reward_content')['items'];missions=table('mission')['missions'];drops=table('drop')['drops']
 qids={q['quest_id'] for q in quests}
 if len(qids)!=len(quests):raise ValueError('duplicate quest identity')
 amap={};lmap={};cmap={};rmap={r['group_id']:r for r in rewards}
 for a in appearances:amap.setdefault(a['quest_id'],[]).append(a)
 for row in levels:
  if row['quest_id'] in lmap:raise ValueError('duplicate level parent')
  lmap[row['quest_id']]=row['levels']
 for row in conditions:cmap[row['quest_id']]=row['conditions']
 rows=[];missing_rewards=[]
 for q in sorted(quests,key=lambda q:q['quest_id']):
  qid=q['quest_id'];ls=lmap.get(qid,[]);reward=q['reward_group_id'];key_rows=[x for x in cmap.get(qid,[]) if x['condition_type']==15]
  if reward and reward not in rmap:missing_rewards.append({'quest_id':qid,'reward_group_id':reward})
  rows.append({'quest_id':qid,'world_id':q['world_id'],'chapter_id':q['chapter_id'],'name':q['name'],'tag':q['tag'],'type':q['type'],'mode_flag_raw':q['f005'],
   'existing_main_story_bridge':q['world_id'] in (1001,1002,1003),
   'appearance_prerequisites':[{'appearance_id':a['stage_id'],'required_cleared_quest':a['required_cleared_quest']} for a in amap.get(qid,[])],
   'fixed_master_values':[{'difficulty':l['difficulty'],'rank_exp':l['clear_rank_exp'],'character_exp':l['clear_character_exp'],'gold':l['clear_gold'],'bonus_mission_group':l['bonus_missions_id']} for l in ls],
   'reward_group_id':reward,'reward_group':rmap.get(reward),
   'key_requirements':[{'item_id':x['condition'],'listed_amount':x['item_amount'],'scope_raw':x['condition_scope'],'runtime_stage_id':x.get('stage_id',0),'dynamic_amount':x['item_amount']==0} for x in key_rows],
   'limits':['Fixed values do not establish boosts, EXP distribution or native wallet settlement.']+(['Key payer and consumption timing are not established.'] if key_rows else [])})
 routes=['user/cleared-quests','user/all-quests','user/last-quest','quest/start-tutorial','quest/start','quest/save','quest/save-story','quest/result','quest/reward','quest/reward/open','quest/treasure-reward','quest/treasure-reward/open','quest/multi/start','quest/multi/save']
 for route in routes:
  if (route+'\0').encode() not in raw:raise ValueError('original route missing '+route)
 return {'scope':'read-only-whole-catalogue-quest-restoration-coverage','original_apk_sha256':APK_SHA,'original_armv7_sha256':ELF_SHA,'runtime_master_build':555,'master_sha256':hashes,
  'summary':{'quests':len(quests),'world_counts':dict(Counter(q['world_id'] for q in quests)),'type_counts':dict(Counter(q['type'] for q in quests)),
   'covered_by_existing_main_story_bridge':sum(q['world_id'] in (1001,1002,1003) for q in quests),'outside_existing_bridge':sum(q['world_id'] not in (1001,1002,1003) for q in quests),
   'quests_with_appearance_rows':sum(q['quest_id'] in amap for q in quests),'quests_without_appearance_rows':sum(q['quest_id'] not in amap for q in quests),
   'quests_with_key_conditions':sum(bool(r['key_requirements']) for r in rows),'reward_groups':len(rewards),'mission_definitions':len(missions),'drop_definitions':len(drops)},
  'missing_quest_reward_groups':missing_rewards,'original_route_candidates':routes,'quests':rows,
  'limits':['Build555 masters are not silently relabelled as original build510 masters.','Route strings do not verify response schemas.','Appearance absence does not mean unlocked: event-specific visibility must be traced.','Drop grouping, RNG, key payer/timing and reward multipliers remain unverified.','No battle clear, mission, gift, reward, wallet or formation state is changed.'],
  'device_writes':0,'backend_writes':0}
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--apk',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args();v=audit(a.apk)
 with a.output.open('x',encoding='utf-8') as f:json.dump(v,f,indent=2,ensure_ascii=False);f.write('\n')
 print(json.dumps(v['summary']))
