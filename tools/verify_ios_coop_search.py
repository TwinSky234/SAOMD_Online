"""Execute original build609 Find Party parser, GameApi adoption and empty refresh."""
import argparse,json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine,NATIVE_SHA
from verify_ios_coop_host_party import native_map

def check(binary,snapshot,ipa):
 m=Machine(binary,snapshot,ipa)
 m.put(m.base+0x1090768,'<Q',m.heap+0x9000);m.put(m.heap+0x9000,'<Q',0x13579bdf2468ace0)
 closure,functor,table,response,user=[m.heap+n for n in (0xa000,0xa100,0xa200,0xa300,0xc000)]
 trap=m.stack+0x300;m.put(closure+0x28,'<Q',functor);m.put(functor,'<QQ',table,m.api);m.put(table+48,'<Q',trap);m.put(response,'<i',0)
 assert m.rva_read(0x11b9cc8+48,'<Q')[0]==m.base+0x42dee8
 m.put(m.api+0x60,'<Q',user);m.put(m.api+0x80,'<Q',123456789);m.put(user+0x90,'<I',2)
 events=[];borrowed=[]
 def hook(u,address,size,_):
  if address==trap:
   vector=m.read(u.reg_read(UC_ARM64_REG_X1),'<Q')[0];first,last,_=m.read(vector,'<QQQ')
   borrowed.append([m.read(p,'<Q')[0]for p in range(first,last,8)])
   u.reg_write(UC_ARM64_REG_PC,m.base+0x42dee8);return
  if address==m.base+0x3fc8c8:
   source=u.reg_read(UC_ARM64_REG_X1);m.string(u.reg_read(UC_ARM64_REG_X0),bytes(u.mem_read(source,256)).split(b'\0')[0])
  elif address==m.base+0x3fe04c:
   assert u.reg_read(UC_ARM64_REG_X0)==m.api
   events.append(bool(u.reg_read(UC_ARM64_REG_X3)));m.modeled.add('original_UI_event_boundary')
  else:return
  m.finish_host()
 m.u.hook_add(UC_HOOK_CODE,hook)
 rows=[]
 for room,owner in [(43463,123456789),(43464,223456789)]:
  rows.append(dict(id=room,user_id=owner,room_name='',room_key=str(room),status=1,quest_key=4202021,quest_level=1,assets_version='',user_slot1=owner,user_slot2=0,user_slot3=0,user_slot1_lock=0,user_slot2_lock=0,user_slot3_lock=0,comment=''))
 root=native_map(m,dict(data=rows));before=bytes(m.u.mem_read(m.api,0x700))
 m.call(0x5b71b0,closure,0,root,response)
 begin,end,cap=m.read(m.api+0x280,'<QQQ');assert end-begin==16 and cap>=end
 objects=[m.read(p,'<Q')[0]for p in range(begin,end,8)];assert borrowed==[objects]
 parsed=[]
 for pointer,expected in zip(objects,rows):
  assert pointer not in m.frees
  result=dict(id=m.read(pointer+0x20,'<I')[0],owner=m.read(pointer+0x28,'<Q')[0],room=m.string_bytes(pointer+0x50).decode(),quest=m.read(pointer+0x80,'<I')[0],level=m.read(pointer+0x84,'<B')[0],slots=list(m.read(pointer+0xa0,'<QQQ')))
  assert result==dict(id=expected['id'],owner=expected['user_id'],room=expected['room_key'],quest=4202021,level=1,slots=[expected['user_id'],0,0]);parsed.append(result)
 after=bytes(m.u.mem_read(m.api,0x700));assert all(a==b for i,(a,b)in enumerate(zip(before,after))if not 0x280<=i<0x298)
 m.call(0x5b71b0,closure,0,native_map(m,dict(data=[])),response)
 assert borrowed[-1]==[] and events==[True,True]
 begin,end,cap=m.read(m.api+0x280,'<QQQ');assert begin==end and cap>=end
 assert all(p in m.frees for p in objects)
 assert m.read(user+0x90,'<I')[0]==2
 return dict(native_sha256=NATIVE_SHA,original_parser='0x5b71b0',original_consumer='0x42dee8',native_parties=parsed,borrowed_vector_adopted=True,empty_refresh_clears_previous_parties=True,old_native_parties_destroyed=True,formation_2_unchanged=True,modeled=sorted(m.modeled),actual_network=False,actual_account_or_save_access=False,physical_device_test=False)
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('ipa',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
 result=json.dumps(check(a.binary,a.snapshot,a.ipa),indent=2)+'\n'
 if a.out:a.out.write_text(result)
 print(result)
