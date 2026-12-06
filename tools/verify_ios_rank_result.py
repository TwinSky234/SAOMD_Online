"""Execute original RealDriver past/after user parsing with distinct rank values.

Also checks native quest/start route, source keys, callback ownership and the
offline255 constants. No phone, account, inventory or game save is accessed.
"""
import argparse,json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine,NATIVE_SHA
from verify_ios_coop_host_party import native_map

def verify(binary,snapshot):
 m=Machine(binary,snapshot,None);u=m.u
 past=dict(rank=3,rank_point=777,necessary_rank_point=900,max_following_count=10,party_capacity=100,max_party_num=5)
 after=dict(rank=4,rank_point=1007,necessary_rank_point=1300,max_following_count=10,party_capacity=100,max_party_num=5)
 after['increased_rank']=[]
 root=native_map(m,dict(past_user=past,after_user=after))
 result=m.allocate(0x330);m.call(0x1e0d58,result)
 sp=m.stack+0x1d000;fp=m.stack+0x1e000
 m.put(sp+0x18,'<Q',root)
 for reg,value in [(UC_ARM64_REG_SP,sp),(UC_ARM64_REG_X29,fp),(UC_ARM64_REG_X27,result)]:u.reg_write(reg,value)
 def stop(u,at,size,_):
  if at==m.base+0x596c60:u.reg_write(UC_ARM64_REG_PC,m.stop)
 u.hook_add(UC_HOOK_CODE,stop)
 u.emu_start(m.base+0x596718,m.stop,count=1000000)
 assert u.reg_read(UC_ARM64_REG_PC)==m.stop,m.last
 assert m.read(result+0xc0,'<3i')==(3,777,900)
 assert m.read(result+0xf8,'<3i')==(4,1007,1300)
 assert bytes(u.mem_read(m.base+0xfa6014,11))==b'quest/start'
 assert m.rva_read(0x1d5ff8,'<I')[0]==0x2f00e428 # movi d8,#0xff placeholder
 # DummyDriver has no delete(result) after callback; GameApi caches ownership.
 assert m.rva_read(0x1d621c,'<I')[0]==0x9400008d # bl1d6450
 return dict(native_sha256=NATIVE_SHA,past_user_fields=[hex(x)for x in (0xc0,0xc4,0xc8)],
  after_user_fields=[hex(x)for x in (0xf8,0xfc,0x100)],original_parser_executed=True,
  offline_rank_placeholder=255,physical_device_verified=False,account_or_formation_accessed=False)
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path,required=True);a=p.parse_args()
 result=verify(a.binary,a.snapshot);a.out.write_text(json.dumps(result,indent=2)+'\n');print('PASS: original result rank/EXP field layout and offline rank255 placeholder verified')
