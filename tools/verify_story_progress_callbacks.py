"""Read-only proof of pinned async result ABI and chapter projection boundaries."""
import argparse,hashlib,io,json,re,sys
from pathlib import Path
from elftools.elf.elffile import ELFFile
from capstone import Cs,CS_ARCH_ARM64,CS_MODE_LITTLE_ENDIAN
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT))
from flatbuffer import Decoder
SHA='16a644657ea2f563145cc84427fdef892720b61f034413e02d61ed23e03de3c6'
def verify(engine):
 raw=engine.read_bytes()
 if hashlib.sha256(raw).hexdigest()!=SHA:raise ValueError('pinned build555 engine required')
 elf=ELFFile(io.BytesIO(raw));md=Cs(CS_ARCH_ARM64,CS_MODE_LITTLE_ENDIAN)
 def read(a,n):
  seg=next(x for x in elf.iter_segments() if x['p_type']=='PT_LOAD' and x['p_vaddr']<=a and a+n<=x['p_vaddr']+x['p_filesz'])
  o=a-seg['p_vaddr']+seg['p_offset'];return raw[o:o+n]
 def instruction(a,m,operands):
  actual=next(md.disasm(read(a,4),a));assert (actual.mnemonic,actual.op_str)==(m,operands),(hex(a),actual.op_str)
 instruction(0xe3cb90,'ldrb','w27, [x1]')
 instruction(0xe3cb98,'ldr','x26, [x0, #8]')
 instruction(0xe3c89c,'ldr','x20, [x1]')
 instruction(0xe3c8a0,'ldrb','w26, [x2]')
 instruction(0xe3c8a8,'ldr','x8, [x0, #8]')
 instruction(0xdb3274,'bl','#0x129a950')
 instruction(0xdb326c,'ldrb','w1, [x26, #5]')
 instruction(0xdb34a4,'bl','#0xba3f5c')
 instruction(0xdb34a8,'tbz','w0, #0, #0xdb34b8')
 instruction(0xdb34ac,'mov','w1, #1')
 instruction(0xdb34b4,'bl','#0x129a950')
 instruction(0xe286d8,'bl','#0xb386c8')
 instruction(0xe28700,'bl','#0xb2c308')
 instruction(0xe286e4,'b.eq','#0xe286fc')
 instruction(0x135fa88,'str','w0, [x24, #8]')
 instruction(0x135fad4,'str','w0, [x24, #0xc]')
 assert read(0x1c2850f,11)==b'play_count\0'
 assert read(0x1c2851a,12)==b'clear_count\0'
 instruction(0x129bbf4,'bl','#0xc655e8')
 instruction(0x129bc00,'bl','#0xc65644')
 instruction(0x129be10,'cmp','w24, w25')
 instruction(0x129be14,'cset','w1, eq')
 instruction(0x12a4a38,'bl','#0xdd3c48')
 instruction(0x12a5994,'ldr','w8, [x27, #8]')
 instruction(0x12a599c,'ldr','w20, [x27, #0xc]')
 instruction(0xdd3dcc,'mov','x0, x22')
 # Objective observations read the original serialized values, not the
 # DummyDriver's hard-coded three bonus flags.
 instruction(0xd6c340,'bl','#0x1810764')
 instruction(0xd6c384,'bl','#0x1810764')
 instruction(0x1810794,'str','w8, [x19, #8]')
 instruction(0x1810798,'str','s8, [x19]')
 instruction(0xd6c434,'bl','#0x1810654')
 instruction(0xb8f06c,'stur','w25, [x29, #-0x94]')
 instruction(0xb8f760,'bl','#0xf0d048')
 instruction(0xf0d0d8,'bl','#0x1810698')
 instruction(0xf0d128,'bl','#0x1810654')
 instruction(0xf0d168,'bl','#0x1810654')
 instruction(0xf0d1c0,'bl','#0x1810654')
 assert read(0x1b82a46,12)==b'elapsed_time'
 assert read(0x1b6da92,10)==b'dead_count'
 # Forensic preference ABI only: the bridge now uses a separate local file.
 instruction(0xf9ce18,'add','x0, x0, #8')
 instruction(0xf9ce1c,'and','w2, w2, #1')
 instruction(0xf9ce20,'b','#0xf9dd08')
 instruction(0xf9ddfc,'and','w0, w19, #1')
 instruction(0xf9ddec,'b','#0x18118ac')
 instruction(0xf9cff0,'add','x0, x0, #8')
 instruction(0xf9cff4,'and','w2, w2, #1')
 instruction(0xc64f3c,'ldrb','w10, [x9, #0x1a]')
 # Independently prove the supported local objective rule against the actual
 # runtime masters. Do not decode unrelated unknown stage route structures.
 level_schema=json.loads((ROOT/'fb/quest_level.schema').read_text())
 level=Decoder((ROOT/'split_InstallTimeAssetPack/assets/quest_level.bin').read_bytes(),level_schema).decode()
 normal=next(l for q in level['items'] if q['quest_id']==1001001 for l in q['levels'] if l['difficulty']==1)
 assert normal['clear_s_rank_time']==60 and normal['bonus_missions_id']==1
 stage_schema=json.loads((ROOT/'fb/stage.schema').read_text())
 for t in stage_schema['types']:
  if t['name']=='root':t['fields']=t['fields'][:2]
  if t['name']=='stage':t['fields']=t['fields'][:10]
 stage=Decoder((ROOT/'split_InstallTimeAssetPack/assets/stage.bin').read_bytes(),stage_schema).decode()
 horunka=next(q for q in stage['items'] if q['quest_id']==1001001)
 spawns=[(s['id'],e['local_enemy_id'],e['enemy_id']) for s in horunka['stages'] for e in s['f009'] if e['difficulty']==1]
 assert spawns==[(100100101,1,1020099)]
 source=(ROOT/'client/p436_registered_story_bridge.js').read_text()
 objective_catalog=json.loads((ROOT/'generated/story_objective_catalog.json').read_text())
 assert len(objective_catalog['levels'])==274
 embedded=json.loads(re.search(r'const STORY_OBJECTIVES=Object.freeze\((\{[^;]+\})\);',source)[1])
 assert embedded==objective_catalog['levels']
 assert sum(len(x['objectives']) for x in embedded.values())==822
 instruction(0xf0d118,'add','x0, x20, #0x3f0')
 instruction(0xf0d11c,'bl','#0xb2d224')
 instruction(0xf0d158,'add','x0, x20, #0x3f0')
 instruction(0xf0d15c,'bl','#0xb2d224')
 instruction(0xf0d1b0,'add','x0, x20, #0x3f0')
 instruction(0xf0d1b4,'bl','#0xb2d224')
 for off,want in re.findall(r"\[(0x[0-9a-f]+),'([0-9a-f]+)'\]",source[:source.index(' const hooks=')]):
  assert read(int(off,16),len(want)//2).hex()==want,off
 catalogue=json.loads(re.search(r'const MAIN_CHAPTERS=Object.freeze\((\{[^;]+\})\);',source)[1])
 master=(ROOT/'split_InstallTimeAssetPack/assets/quest.bin').read_bytes()
 assert hashlib.sha256(master).hexdigest()=='c308f44c2e126305e6ad7017be00ab0f0888a63a6a0f90fbb405503ce2349e6b'
 quests=Decoder(master,json.loads((ROOT/'fb/quest.schema').read_text())).decode()['items'];expected={}
 for q in quests:
  if q['world_id'] in (1001,1002,1003):expected.setdefault(str(q['chapter_id']),[]).append(q['quest_id'])
 assert catalogue==expected
 appearance=Decoder((ROOT/'split_InstallTimeAssetPack/assets/quest_appearance.bin').read_bytes(),json.loads((ROOT/'fb/quest_appearance.schema').read_text())).decode()['items']
 known={q for qs in catalogue.values() for q in qs}
 appearance=[x for x in appearance if x['quest_id'] in known]
 assert len(appearance)==498
 assert all(x['stage_id']//10==x['quest_id'] and x['stage_id']%10 in (1,2) for x in appearance)
 return {'scope':'pinned-story-async-callback-and-chapter-boundary-audit','engine_sha256':SHA,
  'save_response':{'rva':'0xe3cb60','api':'[x0+8]','success':'byte[x1]'},
  'result_response':{'rva':'0xe3c86c','api':'[x0+8]','result':'pointer[x1]','success':'byte[x2]'},
  'chapter_enabled_byte':5,'offline_override_boundary':'0xdb34a8',
  'original_clear_map_helper':'0xb386c8','original_clear_vector_append':'0xb2c308',
  'pinned_story_quests':sum(map(len,catalogue.values())),'pinned_story_chapters':len(catalogue),
  'verified_appearance_identity_rows':498,'displayed_quest_getter':'0xdd3c48','quest_row_getter_call':'0x12a4a38','quest_play_count_offset':'0x8','quest_clear_count_offset':'0xc','chapter_complete_compares':'cleared bonus objectives against total bonus objectives','all_hook_entry_fingerprints_verified':True,'supported_objective_levels':274,'supported_objectives':822,'objective_types':[1,4,10],'live_enemy_hp_getter':'0xb2d224(actor+0x3f0)','objective_storage':'separate account-bound local file; no native preference calls','device_writes':0,'database_writes':0,
  'limits':['ABI and catalogue agreement do not prove live persistence or UI completion.','Trophy counts and rewards require separately verified result/bonus fields.']}
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--engine',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args();v=verify(a.engine);a.output.write_text(json.dumps(v,indent=2)+'\n');print(json.dumps(v))
