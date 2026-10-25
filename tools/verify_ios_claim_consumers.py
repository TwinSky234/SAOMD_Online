"""Run original claim parsers through original GameApi wallet/event consumers.
Only synthetic profiles/receipts. Popup scene listeners/network are not run.
"""
import argparse,json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine,NATIVE_SHA

def check(binary,snapshot):
 reports=[]
 for kind,parser,consumer in [('normal_claim',0x5cb484,0x435e34),('normal_claim',0x5cc3b4,0x436284),('gift_claim',0x5b549c,0x42d06c)]:
  m=Machine(binary,snapshot,None);events=[];applied=[];notices=[]
  m.put(m.base+0x1090768,'<Q',m.heap+0x9000);m.put(m.heap+0x9000,'<Q',0x13579bdf2468ace0)
  carrier,functor,vtable,response,trap=m.heap+0xa000,m.heap+0xa100,m.heap+0xa200,m.heap+0xa300,m.stack+0x300
  mission,vector,user=m.heap+0xb000,m.heap+0xb100,m.heap+0xb200
  m.put(m.api+0x60,'<Q',user);m.put(m.api+0x80,'<Q',77);m.put(user,'<Q',77);m.put(user+0x90,'<I',2)
  m.put(m.api+0x620,'<i',14);m.put(m.api+0x624,'<i',1)
  m.put(mission,'<II',1001,1);m.put(vector,'<Q',mission);m.put(m.api+0x390,'<QQQ',vector,vector+8,vector+8)
  m.put(carrier+0x28,'<Q',functor);m.put(functor,'<QQ',vtable,m.api);m.put(vtable+48,'<Q',trap);m.put(response,'<i',200)
  if kind=='gift_claim':m.put(vector+16,'<I',1001);m.put(functor+0x10,'<QQQ',vector+16,vector+20,vector+20)
  else:m.put(functor+0x10,'<I',1001)
  def observe(u,address,size,_):
   off=address-m.base
   if address==trap:
    applied.append(m.read(u.reg_read(UC_ARM64_REG_X1),'<Q')[0]);u.reg_write(UC_ARM64_REG_PC,m.base+consumer);return
   if off==0x89150:m.modeled.add('response_logging')
   elif off==0xd3f8:m.modeled.add('wallet_change_notification')
   elif off==0x3fc8c8:
    # Event broker string construction only; original consumer/event selection
    # and original success/payload arguments continue unchanged.
    m.string(u.reg_read(UC_ARM64_REG_X0),b'event');m.modeled.add('event_name_string')
   elif off==0x4026a4:
    events.append(dict(ok=bool(u.reg_read(UC_ARM64_REG_X3)),code=u.reg_read(UC_ARM64_REG_X6),payload=u.reg_read(UC_ARM64_REG_X2),wallet=m.read(m.api+0x620,'<i')[0]));m.modeled.add('observe_UI_event_dispatch')
   elif off==0x3fe04c:notices.append('profile_refresh_event');m.modeled.add('profile_refresh_event_boundary')
   else:return
   m.finish_host()
  m.u.hook_add(UC_HOOK_CODE,observe)
  root=m.map(m.lookup(m.snapshot['map'],kind));m.call(parser,carrier,0,root,response)
  assert len(applied)==1 and events==[dict(ok=True,code=200,payload=applied[0] if kind=='gift_claim' else 0,wallet=19)],events
  assert m.read(m.api+0x620,'<i')[0]==19 and m.read(user+0x90,'<I')[0]==2 and m.read(m.api+0x80,'<Q')[0]==77
  if kind=='normal_claim':
   assert m.read(mission+4,'<I')[0]==2 and m.read(m.api+0x6a8,'<Q')[0]==applied[0]
   received=m.read(applied[0]+0x98,'<Q')[0];assert m.read(received+0x10,'<i')[0]==5
   m.call(0x401998,m.api);assert m.read(m.api+0x6a8,'<Q')[0]==0
  else:
   assert m.read(m.api+0x624,'<i')[0]==0 and applied[0] in m.frees
  assert set(m.allocations)==m.frees,dict(allocations=len(m.allocations),frees=len(m.frees),remaining=[hex(p) for p in set(m.allocations)-m.frees])
  reports.append(dict(kind=kind,original_parser=hex(parser),original_consumer=hex(consumer),wallet_before=14,wallet_after=19,receive_delta=5,
   success_event_dispatched=True,original_payload_lifetime_preserved=True,formation_2_preserved=True,account_77_preserved=True,modeled=sorted(m.modeled)))
 return dict(native_sha256=NATIVE_SHA,cases=reports,physical_device_test=False,network_attempted=False,real_account_accessed=False,popup_scene_tested=False)
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
 text=json.dumps(check(a.binary,a.snapshot),indent=2)+'\n'
 if a.out:a.out.write_text(text)
 print(text)
