"""Execute original startup continuation, scene factory and name-entry gate.

Synthetic scenes only. UI construction is observed at its original factory;
no real account, file, network, tutorial completion or scene jump is fabricated.
"""
import argparse,json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2,UC_ARM64_REG_X3
from verify_ios_character_hydration import Machine,NATIVE_SHA

def check(binary,snapshot):
 m=Machine(binary,snapshot,None)
 m.put(m.base+0x1090768,'<Q',m.heap+0x9000);m.put(m.heap+0x9000,'<Q',0x123456789abcdef0)
 scene,functor,layer=m.heap+0xa000,m.heap+0xb000,m.heap+0xc000
 observed=[]
 def host(u,address,size,_):
  off=address-m.base
  if off==0x228ae8:
   observed.append(('change-scene',*[u.reg_read(r) for r in (UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2,UC_ARM64_REG_X3)]))
   m.modeled.add('observe_original_scene_request')
  elif off==0x71f128:
   observed.append(('initialize-factory',u.reg_read(UC_ARM64_REG_X0)));u.reg_write(UC_ARM64_REG_X0,scene)
   m.modeled.add('observe_InitializeScene_factory')
  elif off==0x228800:m.modeled.add('base_scene_update')
  elif off==0x72227c:
   observed.append(('name-layer-factory',));u.reg_write(UC_ARM64_REG_X0,layer);m.modeled.add('observe_InputNameLayer_factory')
  elif off==0x9f62fc:
   assert u.reg_read(UC_ARM64_REG_X0)==scene and u.reg_read(UC_ARM64_REG_X1)==layer
   observed.append(('add-name-layer',));m.modeled.add('observe_native_add_child')
  else:return
  m.finish_host()
 m.u.hook_add(UC_HOOK_CODE,host)
 m.put(functor,'<QQ',m.base+0x1174560,scene)
 m.call(0x3300bc,functor);assert observed==[('change-scene',scene,2,0,0)]
 observed.clear();m.call(0x2e4820,3,0,0);assert observed==[('initialize-factory',0)]
 observed.clear();m.call(0x2e4820,3,99,0);assert observed==[('initialize-factory',1)]
 cases=[]
 for enabled in (False,True):
  observed.clear();m.put(scene+0x308,'<B',12);m.put(scene+0x320,'<B',enabled)
  before=bytes(m.u.mem_read(scene,0x330));m.call(0x721558,scene)
  after=bytes(m.u.mem_read(scene,0x330))
  assert m.read(scene+0x308,'<B')[0]==(13 if enabled else 12)
  assert observed==([('name-layer-factory',),('add-name-layer',)] if enabled else [])
  assert all(a==b for i,(a,b) in enumerate(zip(before,after)) if i!=0x308)
  cases.append(dict(native_name_gate=enabled,name_factory_called=enabled,next_phase=13 if enabled else 12,other_scene_bytes_unchanged=True))
 return dict(native_sha256=NATIVE_SHA,original_startup_callback='0x3300bc',offline_destination='Town/label2',
  recovered_initialization_destination='InitializeScene/label3',name_factory='0x72227c',name_cases=cases,
  modeled=sorted(m.modeled),physical_device_test=False,accounts_or_formations_accessed=False)
if __name__=='__main__':
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
 text=json.dumps(check(a.binary,a.snapshot),indent=2)+'\n'
 if a.out:a.out.write_text(text)
 print(text)
