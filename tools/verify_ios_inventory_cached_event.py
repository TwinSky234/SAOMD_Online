"""Execute original cached inventory/character callbacks and event branch."""
import argparse,json,struct
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine,NATIVE_SHA

def run(binary,snapshot,reference,cached):
 m=Machine(binary,snapshot,None);functor,args,name,canary=[m.heap+x for x in (0xa000,0xb000,0xc000,0xf000)]
 m.put(m.base+0x1090768,'<Q',canary)
 m.u.mem_write(name,b'GameApiEvent::fetchUserCharactersEventName\0');m.put(m.base+0x137de90,'<Q',name)
 m.put(m.api+0xe0,'<QQQ',m.heap+0x9000,m.heap+0x9008,m.heap+0x9008)
 m.put(m.api+0x188,'<QQQ',m.heap+0x9080,m.heap+0x9088,m.heap+0x9088)
 m.put(m.api+0x61d,'<B',0)
 m.put(functor,'<QQQQ',m.base+0x11b8928,m.api,0,functor)
 m.put(args,'<QQBB',m.api+0x188,m.api+0xe0,1,int(cached))
 before=bytes(m.u.mem_read(m.api,0x700));events=[]
 def hook(u,address,size,_):
  r=address-m.base
  if r==0x3fc8c8:
   source=u.reg_read(UC_ARM64_REG_X1);m.string(u.reg_read(UC_ARM64_REG_X0),bytes(u.mem_read(source,256)).split(b'\0')[0]);m.finish_host()
  elif r in (0x4026e8,0x4027a8):
   events.append({'path':'scheduled-cocos-action' if r==0x4026e8 else 'immediate-dispatch','success':bool(u.reg_read(UC_ARM64_REG_X23)),'payload_is_original_character_registry':u.reg_read(UC_ARM64_REG_X24)==m.api+0xe0})
   u.reg_write(UC_ARM64_REG_PC,m.stop)
 m.u.hook_add(UC_HOOK_CODE,hook)
 if reference:m.call(0x4032c8,m.api,functor,0)
 else:
  m.u.reg_write(UC_ARM64_REG_X4,args+17)
  m.call(0x4276bc,functor,args,args+8,args+16)
 assert len(events)==1 and events[0]['success'] and events[0]['payload_is_original_character_registry']
 assert bytes(m.u.mem_read(m.api,0x700))==before
 return events[0]
def check(binary,snapshot):
 original=run(binary,snapshot,True,True);old=run(binary,snapshot,False,False);fixed=run(binary,snapshot,False,True)
 assert original==fixed and original['path']=='scheduled-cocos-action' and old['path']=='immediate-dispatch'
 return dict(native_sha256=NATIVE_SHA,original_cached_utility='0x4032c8',character_consumer='0x4276bc',event_dispatcher='0x4026a4',original_cached=original,test13_wrong_flag=old,test14_correct_flag=fixed,original_native_branch_executed=True,all_api_bytes_unchanged=True,ui_scheduler_execution_modeled=False,actual_save_or_network_io=False,physical_device_verified=False)
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path,required=True);a=p.parse_args();r=check(a.binary,a.snapshot);a.out.write_text(json.dumps(r,indent=2)+'\n');print(json.dumps(r,indent=2))
