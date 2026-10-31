"""Recover exact IPA encounter/drop/banner references, without invented RNG rules."""
import argparse, hashlib, json, sys, zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
sys.path[:0]=[str(ROOT),str(ROOT/'tools')]
from flatbuffer import Decoder
HASHES={
 'stage':'afa80380e46061d10eb3c3fcad5ae46fe407ba582fd6b416fb7e773e43fcd22d',
 'drop':'9a6f743c91f080b26ac4e73ea797d87029391a8b6cf50a6893495eff9cdb88de',
 'event':'99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873',
 'event_quest_2':'8dd51db8cc2c222992e270eb32485b1737a9623200e3cd6b3b4d17860c4b45c4',
 'event_floor_reward':'ae029a3bc327ed8e8211eb4200966edb72f98c0dd48c0acd1435bd08b0239352',
 'reward_content':'16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf',
}
def export(ipa,out):
 tables={}
 with zipfile.ZipFile(ipa) as archive:
  paths=set(archive.namelist())
  for name,expected in HASHES.items():
   raw=archive.read('Payload/QAGL.app/en/data/'+name+'.bin')
   if hashlib.sha256(raw).hexdigest()!=expected:raise ValueError('Original master mismatch: '+name)
   schema=json.loads((ROOT/'fb'/(name+'.schema')).read_text())
   if name=='stage':
    # The complete historical schema includes unresolved nested fields. Select
    # only independently established scalar/reference fields, keeping indexes.
    keep={'root':{1},'quest_info':{0,1,2},'stage':{0,1,9,26},'Table_2':{0,1,5,7,9,13,14,15,16,20,21}}
    for kind in schema['types']:
     if kind['name'] in keep:
      for index,field in enumerate(kind['fields']):
       if index not in keep[kind['name']]:field['type']=None
   tables[name]=Decoder(raw,schema).decode()
  quests=tables['stage']['items'];floors=[];seen=set();enemy_count=0
  drops={r['id'] for r in tables['drop']['drops']};missing_drops=set()
  for q in quests:
   for stage in q['stages']:
    if stage['quest_id']!=q['quest_id'] or stage['id'] in seen:raise ValueError('Stage identity mismatch')
    seen.add(stage['id']);enemies=[]
    for enemy in stage['f009']:
     # 'boss' is an enum with values beyond booleans; preserve it as raw.
     row=dict(enemy);row['boss_flag_raw']=row.pop('boss');row['spawn_rate_raw']=row.pop('spawn_rate');enemies.append(row);enemy_count+=1
     if enemy['drop_id'] and enemy['drop_id'] not in drops:missing_drops.add(enemy['drop_id'])
    if stage['floor']>0:floors.append({'quest_id':q['quest_id'],'stage_id':stage['id'],'floor_raw':stage['floor'],'enemies':enemies})
  events=[]
  for event in tables['event']['items']:
   asset=event['banner_image'];events.append({'event_id':event['id'],'name':event['name'],'type_raw':event['type'],'banner_image':asset,'banner_file_present':bool(asset and 'Payload/QAGL.app/en/'+asset in paths)})
 graph={'version':1,'source_hashes':HASHES,'floor_stages':floors,'events':events,'event_quest_links':tables['event_quest_2']['items'],
        'drops_raw':tables['drop']['drops'],'reward_groups':tables['reward_content']['items'],'floor_rewards_raw':tables['event_floor_reward'],
        'unresolved_drop_ids':sorted(missing_drops),'rng_semantics_verified':False,'live_grants_enabled':False,
        'limits':['A positive floor field alone does not classify an event as FCE.','No community database ID is used as an original game ID.','Raw drop_rate is not an independently verified probability.','Boss/spawn enum semantics are preserved, not guessed.','Event reward records are not per-run drops.']}
 out.write_text(json.dumps(graph,ensure_ascii=False,separators=(',',':')),encoding='utf-8')
 return {'source_hashes':HASHES,'stage_quests':len(quests),'stages':len(seen),'enemy_records':enemy_count,'positive_floor_stages':len(floors),'event_records':len(events),'event_quest_groups':len(tables['event_quest_2']['items']),'drop_groups':len(drops),'unresolved_drop_ids':sorted(missing_drops),'output_sha256':hashlib.sha256(out.read_bytes()).hexdigest(),'account_or_formation_accessed':False,'live_grants_enabled':False}
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('ipa',type=Path);p.add_argument('--out',type=Path,required=True);p.add_argument('--report',type=Path,required=True);a=p.parse_args()
 report=export(a.ipa,a.out);a.report.write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2))
