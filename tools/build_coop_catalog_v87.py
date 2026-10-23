"""Audit every shipped quest; export normal event battles with no entry conditions.

Catalog inclusion never overrides the original MULTI UI/admission or asset loader.
"""
import argparse,collections,hashlib,json
from pathlib import Path
from p436_story_master_contract import FB,ASSETS
HASHES={'quest':'c308f44c2e126305e6ad7017be00ab0f0888a63a6a0f90fbb405503ce2349e6b','quest_level':'a7753d5314997ad4e50b5e1bd8b439c3b840f8ef5d93707e9acdb148bbc685bc','quest_condition':'184cc944401c825b98648190804634456c37bc99ef325a45b0fe34464f90b409','event_quest_2':'8dd51db8cc2c222992e270eb32485b1737a9623200e3cd6b3b4d17860c4b45c4'}
def build(assets=ASSETS):
 tables={}
 for name,digest in HASHES.items():
  data=(assets/(name+'.bin')).read_bytes()
  if hashlib.sha256(data).hexdigest()!=digest:raise ValueError('Catalog drift: '+name)
  tables[name]=FB(data)
 levels={};f=tables['quest_level']
 for t in f.table_vector(f.root(),0):
  q=f.scalar_u32(t,0)
  if q in levels:raise ValueError('Duplicate quest levels')
  levels[q]=[(f.scalar_u8(l,1),f.scalar_u32(l,8)) for l in f.table_vector(t,1)]
 conditions={};f=tables['quest_condition']
 for t in f.table_vector(f.root(),0):
  q=f.scalar_u32(t,0)
  if q in conditions:raise ValueError('Duplicate conditions')
  conditions[q]=[f.scalar_u8(c,1) for c in f.table_vector(t,1)]
 events=collections.defaultdict(set);f=tables['event_quest_2']
 for t in f.table_vector(f.root(),0):
  event=f.scalar_u32(t,0)
  for q in f.table_vector(t,1):
   if f.scalar_u32(q,1)!=event:raise ValueError('Event membership drift')
   events[f.scalar_u32(q,0)].add(event)
 audit=[];approved=[];f=tables['quest'];seen=set()
 for t in f.table_vector(f.root(),0):
  q=f.scalar_u32(t,3)
  if q in seen:raise ValueError('Duplicate quest')
  seen.add(q);ls=levels.get(q,[]);cs=conditions.get(q,[])
  reason='eligible-original-admission-required'
  if len(events[q])!=1:reason='missing-or-ambiguous-event'
  elif f.scalar_u8(t,5)!=3:reason='special-or-nonbattle-type'
  elif cs:reason='entry-condition-service-required'
  elif not ls or len({d for d,_ in ls})!=len(ls) or any(d<1 or d>255 or stage<1 for d,stage in ls):reason='invalid-level-data'
  row={'questId':q,'eventIds':sorted(events[q]),'battleType':f.scalar_u8(t,5),'levels':[{'difficulty':d,'firstStageId':s} for d,s in ls],'conditionTypes':cs,'status':reason}
  audit.append(row)
  if reason=='eligible-original-admission-required':approved.append([q,[d for d,_ in ls]])
 return {'version':87,'build':555,'sources':HASHES,'approved':sorted(approved),'counts':dict(collections.Counter(r['status'] for r in audit)),'audit':audit,'assetsRuntimeVerified':False,'rewardPersistenceEnabled':False}
if __name__=='__main__':
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--output',type=Path,required=True);p.add_argument('--runtime-output',type=Path);a=p.parse_args();v=build();a.output.parent.mkdir(parents=True,exist_ok=True);a.output.write_text(json.dumps(v,separators=(',',':')),encoding='utf-8')
 if a.runtime_output:a.runtime_output.write_text(json.dumps({k:v[k] for k in ['version','build','sources','approved']},separators=(',',':')),encoding='utf-8')
 print(json.dumps({'quests':len(v['audit']),'counts':v['counts']}))
