"""Generate objective identities from pinned runtime masters and recovered originals.

Does not infer missing objectives, server rolls, or eligibility to grant rewards.
"""
import argparse, hashlib, json, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT / 'tools'), str(ROOT)]
from flatbuffer import Decoder
from ccz import decode

BONUS = {
 'bonus_mission': '132ad975fa371cb6362076b0b82c3213f7735584d2ad7943a2849266bb3683c6',
 'bonus_mission_contents': '77f164ef329e09440941d8b5753e0160c2beb37b1935539a0feb735430d419ff',
}
RUNTIME = {
 'quest':'c308f44c2e126305e6ad7017be00ab0f0888a63a6a0f90fbb405503ce2349e6b',
 'quest_level':'a7753d5314997ad4e50b5e1bd8b439c3b840f8ef5d93707e9acdb148bbc685bc',
 'stage':'afa80380e46061d10eb3c3fcad5ae46fe407ba582fd6b416fb7e773e43fcd22d',
}

def build(recovery):
 hashes = {}
 def table(name, recovered=False):
  if recovered:
   sha = BONUS[name]
   raw = next(recovery.rglob(sha)).read_bytes()
   assert hashlib.sha256(raw).hexdigest() == sha
   payload = decode(raw)
  else:
   raw = (ROOT/'split_InstallTimeAssetPack/assets'/f'{name}.bin').read_bytes()
   assert hashlib.sha256(raw).hexdigest() == RUNTIME[name]
   payload = raw
  hashes[name] = hashlib.sha256(raw).hexdigest()
  schema = json.loads((ROOT/'fb'/f'{name}.schema').read_text())
  if name == 'stage':
   for t in schema['types']:
    if t['name'] == 'root': t['fields'] = t['fields'][:2]
    if t['name'] == 'stage': t['fields'] = t['fields'][:10]
  return Decoder(payload, schema).decode()
 groups = {r['bonus_mission_id']:r['bonus_mission_details'] for r in table('bonus_mission',True)['bonus_missions']}
 contents = {r['mission_contents_id']:r for r in table('bonus_mission_contents',True)['missions']}
 quests = {r['quest_id']:r for r in table('quest')['items'] if r['world_id'] in (1001,1002,1003) and r['type']=='Quest'}
 stages = {r['quest_id']:r for r in table('stage')['items']}
 catalog = {}
 for row in table('quest_level')['items']:
  qid=row['quest_id']
  if qid not in quests: continue
  for level in row['levels']:
   difficulty=level['difficulty']; native=qid*100+difficulty
   objectives=[]
   for detail in groups.get(level['bonus_missions_id'],[]):
    if not detail['bonus_mission_contents_id']: continue
    content=contents[detail['bonus_mission_contents_id']]
    objectives.append([detail['slot'],content['bonus_mission_type'],content['condition'],detail['reward_group_id']])
   spawns=[]
   for stage in stages.get(qid,{}).get('stages',[]):
    for enemy in stage['f009']:
     if enemy['difficulty']==difficulty:spawns.append([stage['id'],enemy['local_enemy_id']])
   assert len(objectives)<=3 and len({r[0] for r in objectives})==len(objectives)
   catalog[str(native)]={'rankTimes':[level['clear_s_rank_time'],level['clear_a_rank_time'],level['clear_b_rank_time']], 'objectives':objectives,'spawns':spawns}
 return {'scope':'pinned-main-story-objective-catalog','build':555,'sourceHashes':hashes,'levels':catalog,
  'limits':['Runtime quest/stage/level masters are build555; bonus definitions are recovered original-manifest payloads.','Definitions do not prove observations or authorize reward grants.']}

if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--recovery',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args()
 result=build(a.recovery);a.output.write_text(json.dumps(result,sort_keys=True,separators=(',',':'))+'\n')
 print(json.dumps({'levels':len(result['levels']),'objectives':sum(len(v['objectives']) for v in result['levels'].values())}))
