"""Trace original stage/enemy/drop/reward links without guessing RNG semantics."""
import argparse,collections,hashlib,json
from pathlib import Path
from p436_story_master_contract import ASSETS,FB
def audit():
 sources={};tables={}
 for name in ['stage','drop','reward_content','quest_level','quest_condition']:
  data=(ASSETS/(name+'.bin')).read_bytes();sources[name]=hashlib.sha256(data).hexdigest();tables[name]=FB(data)
 d=tables['drop'];drops={}
 for t in d.table_vector(d.root(),0):
  id=d.scalar_u32(t,0)
  if id in drops:raise ValueError('Duplicate drop ID')
  drops[id]=[{'slot_raw':d.scalar_u32(c,0),'rows':[{'f000':d.scalar_u32(r,0),'f001':d.scalar_u32(r,1),'reward_group_id':d.scalar_u32(r,2),'drop_rate_raw':d.scalar_u32(r,3),'f004':d.scalar_u32(r,4)} for r in d.table_vector(c,1)]} for c in d.table_vector(t,1)]
 r=tables['reward_content'];rewards={}
 for t in r.table_vector(r.root(),0):
  id=r.scalar_u32(t,0)
  if id in rewards:raise ValueError('Duplicate reward group')
  rewards[id]=[{'type':r.scalar_u8(c,2),'id':r.scalar_u32(c,3),'amount':r.scalar_u32(c,6)} for c in r.table_vector(t,1)]
 s=tables['stage'];quests=[];missing=set();types=collections.Counter()
 # Stage root's quest vector is field 1, not field 0. Generic whole-schema
 # decoding fails on unresolved fields, so read only established fields here.
 for q in s.table_vector(s.root(),1):
  stages=[]
  for t in s.table_vector(q,1):
   enemies=[]
   for e in s.table_vector(t,9):
    drop=s.scalar_u32(e,9);groups=[row['reward_group_id'] for c in drops.get(drop,[]) for row in c['rows']]
    if drop and drop not in drops:missing.add(drop)
    for group in groups:
     if group not in rewards:missing.add('reward:'+str(group))
     for reward in rewards.get(group,[]):types[reward['type']]+=1
    enemies.append({'enemyId':s.scalar_u32(e,7),'difficulty':s.scalar_u8(e,1),'dropId':drop,'spawnRateRaw':s.scalar_u32(e,20),'rewardGroups':groups})
   stages.append({'id':s.scalar_u32(t,0),'questId':s.scalar_u32(t,1),'enemies':enemies})
  quests.append({'questId':s.scalar_u32(q,0),'firstStageId':s.scalar_u32(q,2),'stages':stages})
 return {'version':88,'sources':sources,'stageQuests':len(quests),'quests':quests,'drops':drops,'rewardGroups':rewards,'unresolvedReferences':sorted(missing,key=str),'encounterRewardTypes':dict(types),'rngSemanticsVerified':False,'liveGrantsEnabled':False}
if __name__=='__main__':
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--output',type=Path,required=True);a=p.parse_args();value=audit();a.output.write_text(json.dumps(value,separators=(',',':')),encoding='utf-8');print(json.dumps({k:value[k] for k in ['stageQuests','encounterRewardTypes','rngSemanticsVerified','liveGrantsEnabled']}));print('Unresolved references:',len(value['unresolvedReferences']))
