"""Execute original ability fetch/update parsers and consumers on real masters.
Synthetic memory only: no accounts, saves, credentials or network access.
"""
import argparse,json,struct
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine,NATIVE_SHA
from verify_ios_coop_host_party import native_map

def verify(binary,snapshot,ipa):
 m=Machine(binary,snapshot,ipa);character=m.allocate(0x830);m.call(0x2b0a4,character);m.put(character+0x68,'<Q',77)
 root=m.map(m.lookup(m.snapshot['map'],'scout_draw'));data=m.map(m.lookup(root,'data'))
 base=m.map(m.read(m.read(m.lookup(data,'items'),'<Q')[0],'<Q')[0]);m.call(0x23216c,character,base)
 roster=m.allocate(8);m.put(roster,'<Q',character);m.put(m.api+0xe0,'<QQQ',roster,roster+8,roster+8)
 m.put(m.api+0x298,'<QQQ',m.api+0x2a0,0,0)
 fetch=m.allocate(24);m.put(fetch,'<QQI',m.base+0x11ba068,m.api,96)
 update=m.allocate(48);m.put(update,'<QQIB',m.base+0x11ba0f8,m.api,96,0)
 bulk=m.allocate(48);m.put(bulk,'<QQIB',m.base+0x11ba2a8,m.api,96,0)
 table=m.allocate(64);functor=m.allocate(16);closure=m.allocate(48);trap=m.stack+0x300
 m.put(table+48,'<Q',trap);m.put(functor,'<Q',table);m.put(closure+40,'<Q',functor)
 response=m.allocate(4);m.put(response,'<i',200);phase=['fetch'];events=[];two_argument_fetch=[]
 def hook(u,address,size,_):
  off=address-m.base
  if phase[0]=='fetch' and off==0x1dcecc:
   # fetch's two-argument dispatcher has no status argument. An unrelated
   # third register value must not reject an otherwise valid original Board.
   u.reg_write(UC_ARM64_REG_X3,0xdeadbeef);two_argument_fetch.append(True)
  if address==trap:
   u.reg_write(UC_ARM64_REG_X0,fetch if phase[0]=='fetch' else bulk if phase[0]=='bulk' else update)
   u.reg_write(UC_ARM64_REG_PC,m.base+(0x42eeb4 if phase[0]=='fetch' else 0x4308f0 if phase[0]=='bulk' else 0x42f268));return
  if off in (0x89150,0xd3f8,0x3fe04c,0x4026a4):
   if off in (0x3fe04c,0x4026a4):events.append((phase[0],u.reg_read(UC_ARM64_REG_X3)))
   m.finish_host()
 m.u.hook_add(UC_HOOK_CODE,hook)
 board={'released_node_ids':[],'skill_slot':[],'selected_limit_break_direction':[],'growth_nodes':[],
  'last_update_local_node_id':0,'required_diamond':{'normal_node':[],'growth_node':[]}}
 m.call(0x5b8a78,closure,0,native_map(m,board),response)
 keys=[]
 for i in range(10):
  at=m.rva_read(0x10ee4d8+i*8,'<Q')[0];raw=bytes(m.u.mem_read(at,50)).split(b'\0')[0];keys.append(raw.decode())
 assert len(two_argument_fetch)==1
 phase[0]='update'
 def deliver(rank,node):
  payload={'local_node_id':node,'item':[],'total_value':{key:i+1 for i,key in enumerate(keys) if key},'total_diamond':0,
   'active_skill':[{'master_active_skill_id':312011,'level':rank}],'passive_skill':[{'master_passive_skill_id':2101015,'status':rank}]}
  m.call(0x5b9834,closure,0,native_map(m,payload),response)
  assert [m.call(0x900c,character+0x330+i*40)for i in range(3)]==[rank]*3
  assert [m.call(0x36148,character+0x3a8+i*40)for i in range(3)]==[rank,0,0]
  actual=[m.call(0xcc74,character+0xc8+i*40)for i in range(10)]
  assert actual==list(range(1,9))+[0,0],(keys,actual)
 deliver(1,116);deliver(2,149);deliver(4,192)
 phase[0]='bulk'
 payload={'item':[],'total_value':{key:i+1 for i,key in enumerate(keys)if key},'total_diamond':0,'active_skill':[{'master_active_skill_id':312011,'level':5}],'passive_skill':[{'master_passive_skill_id':32305,'status':1}]}
 m.call(0x5f133c,closure,0,native_map(m,{'data':payload}),response)
 assert [m.call(0x900c,character+0x330+i*40)for i in range(3)]==[5]*3
 assert [m.call(0x36148,character+0x3a8+i*40)for i in range(3)]==[4,1,0]
 assert events==[('fetch',1),('update',1),('update',1),('update',1),('bulk',1)],events
 return {'native_sha256':NATIVE_SHA,'fetch_parser':'0x5b8a78','fetch_consumer':'0x42eeb4','update_parser':'0x5b9834',
  'update_consumer':'0x42f268','skill_setter':'0x2314f8','bulk_parser':'0x5f133c','bulk_consumer':'0x4308f0','individual_passive_slots_verified':True,'all_three_protected_levels_follow_global_skill_rank':True,
  'fetch_callback_arguments':2,'fetch_unrelated_third_register_ignored':len(two_argument_fetch)==1,'verified_ranks':[1,2,4],'original_attribute_keys':keys,'account_or_phone_accessed':False}
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('ipa',type=Path);p.add_argument('--out',type=Path,required=True);a=p.parse_args()
 result=verify(a.binary,a.snapshot,a.ipa);a.out.write_text(json.dumps(result,indent=2)+'\n');print(json.dumps(result))
