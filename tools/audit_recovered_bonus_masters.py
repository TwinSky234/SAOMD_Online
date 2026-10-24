"""Verify exact original-manifest bonus resources and their story-level coverage."""
import argparse,hashlib,json,sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT))
from tools.flatbuffer import Decoder
from tools.ccz import decode
from tools.original_resource_mirror import OriginalResources

def audit(apk,stores):
 resources=OriginalResources(apk,stores);tables={};proof=[]
 for name in ['bonus_mission','bonus_mission_contents']:
  raw,sha=resources.get('project.manifest','data/'+name+'.bin')
  payload=decode(raw) if raw[:4] in (b'CCZp',b'CCZ!') else raw
  tables[name]=Decoder(payload,json.loads((ROOT/'fb'/f'{name}.schema').read_text())).decode()
  proof.append({'logical':'data/'+name+'.bin','source_size':len(raw),'md5':hashlib.md5(raw).hexdigest(),'sha256':sha,'decoded_sha256':hashlib.sha256(payload).hexdigest()})
 groups={r['bonus_mission_id']:r['bonus_mission_details'] for r in tables['bonus_mission']['bonus_missions']}
 contents={r['mission_contents_id']:r for r in tables['bonus_mission_contents']['missions']}
 def master(name):return Decoder((ROOT/'split_InstallTimeAssetPack/assets'/f'{name}.bin').read_bytes(),json.loads((ROOT/'fb'/f'{name}.schema').read_text())).decode()
 story={q['quest_id'] for q in master('quest')['items'] if q['world_id'] in (1001,1002,1003)}
 levels=[{'quest_id':r['quest_id'],**l} for r in master('quest_level')['items'] if r['quest_id'] in story for l in r['levels']]
 missing=sorted({l['bonus_missions_id'] for l in levels if l['bonus_missions_id'] and l['bonus_missions_id'] not in groups})
 unresolved=sorted({d['bonus_mission_contents_id'] for ds in groups.values() for d in ds if d['bonus_mission_contents_id'] and d['bonus_mission_contents_id'] not in contents})
 early=[]
 for l in levels:
  if l['quest_id'] not in (1001001,1002001):continue
  ds=groups.get(l['bonus_missions_id'],[])
  early.append({'quest_id':l['quest_id'],'difficulty':l['difficulty'],'group':l['bonus_missions_id'],'objectives':[{'slot':d['slot'],'reward_group_id':d['reward_group_id'],**contents[d['bonus_mission_contents_id']]} for d in ds if d['bonus_mission_contents_id'] in contents]})
 return {'scope':'verified-recovered-original-bonus-master-audit','resources':proof,'bonus_groups':len(groups),'objective_definitions':len(contents),'story_level_rows':len(levels),'story_group_ids_absent_from_recovered_table':missing,'unresolved_objective_content_ids':unresolved,'early_quests':early,'limits':['These files were already recovered; previous missing-master handoff text was incorrect.','A win does not prove every objective; completion flags need genuine objective observations.','No reward or trophy is granted by this audit.'],'device_writes':0,'database_writes':0}
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--apk',type=Path,required=True);p.add_argument('--stores',type=Path,nargs='+',required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args();v=audit(a.apk,a.stores);a.output.write_text(json.dumps(v,indent=2)+'\n');print(json.dumps({k:v[k] for k in ['bonus_groups','objective_definitions','story_level_rows','story_group_ids_absent_from_recovered_table','unresolved_objective_content_ids']}))
