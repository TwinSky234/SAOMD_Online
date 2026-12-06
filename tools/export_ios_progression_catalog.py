"""Recover original definitions for gameplay, never ownership or reward rolls.

Unknown fields remain unknown. Native animations are not a gameplay catalogue.
The original binary files remain in the supplied IPA; each decoded table is
identified by its own SHA256 and source path.
"""
import argparse, csv, hashlib, json, sys, zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
sys.path[:0]=[str(ROOT),str(ROOT/'tools')]
from flatbuffer import Decoder
TABLES=('item','item_type','equipment','equipment_max_level_rarity',
 'equipment_strengthen_price','equipment_strengthen_item','equipment_evolve_price',
 'character','character_level','character_max_level_rarity','character_evolve_item',
 'ability_board_node','ability_board_normal_node','ability_board_necessary_item',
 'ability_board_release_level_necessary_item','ability_board_release_level_necessary_item_2',
 'quest_level','drop','reward_content','stage',
 'active_skill','passive_skill','slot_skill','character_slot_skill',
 'equipment_exchange','exchange_necessary_item','reward_group','reward_box',
 'reward_box_content','ability_board_limit_break_growth_node',
 'ability_board_limit_break_growth_node_item','ability_board_limit_break_item_amount_rate','define')
PINNED={'item':'8f6bdcdf0a1862e0348ab60dbbe2280853523b29803a6b2429a1ccf970a395e9',
 'equipment':'749cbd7d70ebc7ef56fe14c96f72568172d4b809cd09448dbe1a1dba066c7feb',
 'character':'9c943292b9e838e2824a8223e86486563cf320d61ba06d348c815d09cafcbbcf',
 'character_level':'2d4d9192003bb3e5fe17fd699bc3683d8378ed463d853bd8e147af1c02301d4a',
 'quest_level':'a7753d5314997ad4e50b5e1bd8b439c3b840f8ef5d93707e9acdb148bbc685bc',
 'stage':'afa80380e46061d10eb3c3fcad5ae46fe407ba582fd6b416fb7e773e43fcd22d',
 'drop':'9a6f743c91f080b26ac4e73ea797d87029391a8b6cf50a6893495eff9cdb88de',
 'reward_content':'16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf'}
def recover(ipa,out,compare_assets=None):
 outputs=[out,out.with_suffix('.report.json'),out.with_suffix('.items.csv'),out.with_suffix('.equipment.csv')]
 if any(p.exists() for p in outputs):raise ValueError('Choose new output paths; existing recovery artifacts are preserved')
 tables={};sources={}
 with zipfile.ZipFile(ipa) as z:
  for name in TABLES:
   source='Payload/QAGL.app/en/data/'+name+'.bin';raw=z.read(source)
   sha=hashlib.sha256(raw).hexdigest()
   if name in PINNED and sha!=PINNED[name]:raise ValueError('Wrong original master: '+name)
   schema=json.loads((ROOT/'fb'/(name+'.schema')).read_text())
   if name=='character':
    fields=schema['types'][1]['fields']
    for f in fields:
     if f['name'] in ('animations','attacks'):f['type']=None
   if name=='stage':
    keep={'root':{1},'quest_info':{0,1,2},'stage':{0,1,9,26},'Table_2':{0,1,5,7,9,13,14,15,16,20,21}}
    for t in schema['types']:
     if t['name'] in keep:
      for i,f in enumerate(t['fields']):
       if i not in keep[t['name']]:f['type']=None
   decoded=Decoder(raw,schema).decode()
   if name=='stage':rows=decoded['items']
   else:
    if len(decoded)!=1:raise ValueError('Ambiguous table '+name)
    rows=next(iter(decoded.values()))
   tables[name]=rows;sources[name]={'path':source,'sha256':sha,'rows':len(rows)}
 items={r['master_item_id'] for r in tables['item']};gear={r['id'] for r in tables['equipment']}
 chars={r['id'] for r in tables['character']};drops={r['id'] for r in tables['drop']}
 groups={r['group_id'] for r in tables['reward_content']}
 if len(items)!=len(tables['item']) or len(gear)!=len(tables['equipment']) or len(chars)!=len(tables['character']):raise ValueError('Duplicate original identity')
 missing_drops=set();missing_groups=set();missing_items=set();missing_gear=set()
 for q in tables['stage']:
  for stage in q['stages']:
   if stage['quest_id']!=q['quest_id']:raise ValueError('Foreign quest stage')
   for enemy in stage['f009']:
    if enemy['drop_id'] and enemy['drop_id'] not in drops:missing_drops.add(enemy['drop_id'])
 for group in tables['drop']:
  for bucket in group['contents']:
   for row in bucket['f001']:
    if row['reward_group_id'] and row['reward_group_id'] not in groups:missing_groups.add(row['reward_group_id'])
 for group in tables['reward_content']:
  for row in group['contents']:
   if row['reward_type']==1 and row['reward_id'] not in items:missing_items.add(row['reward_id'])
   if row['reward_type']==2 and row['reward_id'] not in gear:missing_gear.add(row['reward_id'])
 missing_evolution=sorted({r['evolution_master_equipment_id'] for r in tables['equipment'] if r['evolution_master_equipment_id'] and r['evolution_master_equipment_id'] not in gear})
 active={r['id'] for r in tables['active_skill']};passive={r['id'] for r in tables['passive_skill']}
 missing_active=set();missing_passive=set();missing_materials=set()
 for row in tables['character']:
  missing_active.update(i for i in row['sword_skills'] if i and i not in active)
  missing_passive.update(i for i in row['passive_skills'] if i and i not in passive)
 for row in tables['equipment']:
  missing_passive.update(i for i in row['passive_skills'] if i and i not in passive)
 for row in tables['slot_skill']:
  for level in row['levels']:
   if level['active_skill_id'] and level['active_skill_id'] not in active:missing_active.add(level['active_skill_id'])
   if level['passive_skill_id'] and level['passive_skill_id'] not in passive:missing_passive.add(level['passive_skill_id'])
   missing_materials.update(r['item_id'] for r in level['required_consumables'] if r['item_id'] and r['item_id'] not in items)
 for row in tables['equipment_strengthen_item']:
  missing_materials.update(r['master_item_id'] for r in row['strenghten_items'] if r['master_item_id'] and r['master_item_id'] not in items)
 for row in tables['ability_board_necessary_item']:
  missing_materials.update(r['item_id'] for r in row['items'] if r['item_id'] and r['item_id'] not in items)
 comparison={}
 if compare_assets is not None:
  if not compare_assets.is_dir():raise ValueError('Comparison asset directory unavailable')
  for name in TABLES:
   path=compare_assets/(name+'.bin')
   comparison[name]={'present':path.is_file()}
   if path.is_file():
    sha=hashlib.sha256(path.read_bytes()).hexdigest()
    comparison[name].update(sha256=sha,matches_ipa=sha==sources[name]['sha256'])
 report={'schema':1,'definitions_only':True,'ownership_granted':False,'sources':sources,
  'counts':{'items':len(items),'equipment':len(gear),'characters':len(chars),
   'weapons':sum(r['category']==1 for r in tables['equipment']),
   'armor':sum(r['category']==2 for r in tables['equipment']),
   'accessories':sum(r['category']==3 for r in tables['equipment']),
   'active_skills':len(tables['active_skill']),'passive_skills':len(tables['passive_skill']),
   'slot_skills':len(tables['slot_skill'])},
  'comparison':comparison,
  'unresolved':{'drop_ids':sorted(missing_drops),'reward_group_ids':sorted(missing_groups),
   'reward_item_ids':sorted(missing_items),'reward_equipment_ids':sorted(missing_gear),'equipment_evolution_ids':missing_evolution,
   'active_skill_ids':sorted(missing_active),'passive_skill_ids':sorted(missing_passive),'upgrade_material_ids':sorted(missing_materials)},
  'limits':['Contains definitions present in this supplied original-data archive, not every historical server event.',
   'Raw drop weights and unnamed enums are facts; server roll rules require a separate versioned policy.',
   'Unknown fields and missing references are not silently invented.']}
 payload={'schema':1,'sources':sources,'tables':tables,'unresolved':report['unresolved']}
 out.parent.mkdir(parents=True,exist_ok=True)
 data=json.dumps(payload,ensure_ascii=False,separators=(',',':')).encode();out.write_bytes(data)
 report['catalog_sha256']=hashlib.sha256(data).hexdigest();report['bytes']=len(data)
 out.with_suffix('.report.json').write_text(json.dumps(report,indent=2)+'\n')
 for name,fields in [('item',['master_item_id','name','item_type','description','value','price']),
                     ('equipment',['id','name','category','type','rarity','element','evolution_master_equipment_id','base_selling_price','strengthen_item_group_id','image'])]:
  path=out.with_suffix('.items.csv' if name=='item' else '.equipment.csv')
  with path.open('w',encoding='utf-8-sig',newline='') as f:
   writer=csv.DictWriter(f,fieldnames=fields,extrasaction='ignore');writer.writeheader()
   writer.writerows(sorted(tables[name],key=lambda r:r[fields[0]]))
 return report
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('ipa',type=Path);p.add_argument('--out',type=Path,required=True)
 p.add_argument('--compare-assets',type=Path,help='Read-only comparison against recovered Android master files')
 a=p.parse_args();print(json.dumps(recover(a.ipa,a.out,a.compare_assets),indent=2))
