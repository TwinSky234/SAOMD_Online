"""Execute original owned-cell updates and reward application in synthetic memory.

This never accesses a phone/account. Real IPA masters, original checked setters,
stat recalculation, reward parser and GameApi resource consumer are executed.
"""
import argparse,json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine,NATIVE_SHA
from verify_ios_coop_host_party import native_map

def verify(binary,snapshot,ipa):
 m=Machine(binary,snapshot,ipa)
 character=m.allocate(0x830);m.call(0x2b0a4,character);m.put(character+0x68,'<Q',77)
 root=m.map(m.lookup(m.snapshot['map'],'scout_draw'));data=m.map(m.lookup(root,'data'))
 base=m.map(m.read(m.read(m.lookup(data,'items'),'<Q')[0],'<Q')[0]);m.call(0x23216c,character,base)
 overlay=m.map(m.lookup(m.snapshot['map'],'character_save_overlay'));m.call(0x23216c,character,overlay)
 def metadata():
  out={}
  for name,offset,stride in [('groups',0x798,4),('slots',0x778,16),('sorties',0x818,16)]:
   b,e,c=m.read(character+offset,'<QQQ');assert b<=e<=c and (e-b)%stride==0
   out[name]=bytes(m.u.mem_read(b,e-b)).hex() if b else ''
  out['skills']=[m.call(0x900c,character+0x330+i*40)for i in range(3)]
  out['abilities']=[m.call(0xcc74,character+0xc8+i*40)for i in range(10)]
  out['identity']=m.read(character+0x10,'<I')+m.read(character+0x68,'<Q')
  return out
 before=metadata();baseStats=[m.call(0xcc74,character+0x438+i*40)for i in range(10)]
 # These exact fields/setters already have full save/decoder verification.
 m.call(0x28680,character+0x70,2);m.call(0x28680,character+0x98,17);m.put(character+0xc0,'<i',110)
 for fn in (0x2306cc,0x2307b4,0x230a60):m.call(fn,character)
 after=metadata();stats=[m.call(0xcc74,character+0x438+i*40)for i in range(10)]
 assert before==after,(before,after)
 assert m.call(0xcc74,character+0x70)==2 and m.call(0xcc74,character+0x98)==17 and m.read(character+0xc0,'<i')[0]==110
 assert stats[0]>baseStats[0] and stats[2]>baseStats[2]
 user=m.allocate(0x158);m.call(0x2ad7c,user,77);m.put(user+0x90,'<I',2)
 m.put(m.api+0x60,'<Q',user);m.put(m.api+0x80,'<Q',77);m.put(m.api+0x620,'<i',82)
 # Original gift resource parser is reused without a Gift-count or popup handler.
 # Its shared409d80 resource consumer creates original owned Item/Equipment cells.
 payload={'gold':297,'diamond':82,'item':[{'id':1001,'master_item_id':1001,'amount':3}],
  'equipment':[{'id':777,'master_equipment_id':1100021,'level':1,'favorite':0}],
  'title':[],'received_gift_count':0,'cannot_receive_gifts':[]}
 carrier=m.allocate(48);functor=m.allocate(16);table=m.allocate(64);response=m.allocate(4);trap=m.stack+0x300
 m.put(carrier+0x28,'<Q',functor);m.put(functor,'<Q',table);m.put(table+48,'<Q',trap);m.put(response,'<i',200)
 calls=[]
 def hook(u,address,size,_):
  off=address-m.base
  if address==trap:
   reward=m.read(u.reg_read(UC_ARM64_REG_X1),'<Q')[0];assert reward
   calls.append(reward);u.reg_write(UC_ARM64_REG_X0,m.api);u.reg_write(UC_ARM64_REG_X1,reward);u.reg_write(UC_ARM64_REG_PC,m.base+0x409d80);return
  if off in (0x89150,0xd3f8):m.finish_host()
 m.u.hook_add(UC_HOOK_CODE,hook)
 m.call(0x5b549c,carrier,0,native_map(m,payload),response)
 assert len(calls)==1 and m.call(0xcc74,user+0xc0)==297 and m.read(m.api+0x620,'<i')[0]==82
 b,e,c=m.read(m.api+0xc8,'<QQQ');assert e-b==8;item=m.read(b,'<Q')[0]
 assert m.read(item,'<I')[0]==1001 and m.call(0xcc74,item+8)==3
 b,e,c=m.read(m.api+0x188,'<QQQ');assert e-b==8;gear=m.read(b,'<Q')[0]
 assert m.read(gear+8,'<iIi')[:2]==(777,1) # id, level; master is at+10
 assert m.read(gear+0x10,'<I')[0]==1100021
 assert m.read(user+0x90,'<I')[0]==2
 return {'native_sha256':NATIVE_SHA,'original_character_setters':['0x28680'],
  'original_stat_recalculation':['0x2306cc','0x2307b4','0x230a60'],'level':2,'exp':17,
  'original_reward_parser':'0x5b549c','original_resource_consumer':'0x409d80',
  'items_and_equipment_constructed':True,'character_metadata_and_skills_preserved':True,
  'formation_2_preserved':True,'account_or_phone_accessed':False}
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('ipa',type=Path);p.add_argument('--out',type=Path,required=True);a=p.parse_args()
 result=verify(a.binary,a.snapshot,a.ipa);a.out.write_text(json.dumps(result,indent=2)+'\n');print(json.dumps(result))
