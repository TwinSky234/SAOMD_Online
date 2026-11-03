"""Execute original startup continuation, scene factory and name-entry gate.

Synthetic scenes only. UI construction is observed at its original factory;
no real account, file, network, tutorial completion or scene jump is fabricated.
"""
import argparse,json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2,UC_ARM64_REG_X3,UC_ARM64_REG_PC,UC_ARM64_REG_X27
from verify_ios_character_hydration import Machine,NATIVE_SHA

def check(binary,snapshot):
 m=Machine(binary,snapshot,None)
 m.put(m.base+0x1090768,'<Q',m.heap+0x9000);m.put(m.heap+0x9000,'<Q',0x123456789abcdef0)
 scene,functor,layer=m.heap+0xa000,m.heap+0xb000,m.heap+0xc000
 purchase_manager=m.heap+0xd000;m.put(purchase_manager,'<Q',m.base+0x11efce8)
 observed=[]; chapter_mode=False; offline=True; widget_flag=False
 def host(u,address,size,_):
  off=address-m.base
  if chapter_mode and off==0x66409c:
   u.reg_write(UC_ARM64_REG_X0,m.master);m.modeled.add('chapter_master_singleton')
  elif off==0x665198:
   u.reg_write(UC_ARM64_REG_X0,int(offline));m.modeled.add('scoped_offline_predicate')
  elif chapter_mode and off==0x163008:
   assert u.reg_read(UC_ARM64_REG_X0)==layer
   m.put(layer+0x48d,'<B',bool(u.reg_read(UC_ARM64_REG_X1)));m.modeled.add('observe_original_chapter_setter')
  elif chapter_mode and off==0x4c018c:
   u.reg_write(UC_ARM64_REG_PC,m.stop);u.emu_stop();return
  elif off==0x228ae8:
   observed.append(('change-scene',*[u.reg_read(r) for r in (UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2,UC_ARM64_REG_X3)]))
   m.modeled.add('observe_original_scene_request')
  elif off==0x71f128:
   observed.append(('initialize-factory',u.reg_read(UC_ARM64_REG_X0)));u.reg_write(UC_ARM64_REG_X0,scene)
   m.modeled.add('observe_InitializeScene_factory')
  elif off==0x228800:m.modeled.add('base_scene_update')
  elif off==0x119948:
   u.reg_write(UC_ARM64_REG_X0,purchase_manager);m.modeled.add('purchase_manager_singleton')
  elif off==0x4eaba4:
   assert u.reg_read(UC_ARM64_REG_X0)==purchase_manager
   observed.append(('StoreKit-restore',));m.modeled.add('observe_StoreKit_restore_boundary')
  elif off==0x15cba0:
   assert u.reg_read(UC_ARM64_REG_X0)==0
   observed.append(('offline-continue',));m.modeled.add('observe_original_offline_continuation')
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
 # Return721b1c is NOT tutorial-data loading. Follow its virtual method and
 # pinned ObjC selector: turning off this predicate would restore purchases.
 assert m.read(m.base+0x11efce8+0xb0,'<Q')[0]==m.base+0x4eaba4
 selector=m.read(m.base+0x1366890,'<Q')[0]
 assert bytes(m.u.mem_read(selector,50)).split(b'\0')[0]==b'restoreWithSuccessBlock:failedBlock:'
 purchase_cases=[]
 for offline in (True,False):
  observed.clear();m.put(scene+0x308,'<B',14);before=bytes(m.u.mem_read(scene,0x330))
  m.call(0x721558,scene);after=bytes(m.u.mem_read(scene,0x330))
  expected=26 if offline else 15
  assert m.read(scene+0x308,'<B')[0]==expected
  assert observed==[('offline-continue',) if offline else ('StoreKit-restore',)]
  assert all(a==b for i,(a,b) in enumerate(zip(before,after)) if i!=0x308)
  purchase_cases.append(dict(offline=offline,next_phase=expected,StoreKit_restore_called=not offline))
 # The deferred transition must retain/release a real cocos Ref exactly once.
 m.put(scene+8,'<I',1);m.call(0xb6a9a4,scene);assert m.read(scene+8,'<I')[0]==2
 m.call(0xb6a9b4,scene);assert m.read(scene+8,'<I')[0]==1
 chapter_cases=[];chapter_mode=True
 for offline in (True,False):
  for widget_flag in (False,True):
   m.put(layer+0x48d,'<B',widget_flag);m.u.reg_write(UC_ARM64_REG_X27,layer)
   m.call(0x4c0174)
   after=bool(m.read(layer+0x48d,'<B')[0]);assert after==(True if offline else widget_flag)
   chapter_cases.append(dict(offline=offline,saved_playable=widget_flag,displayed_playable=after))
 return dict(native_sha256=NATIVE_SHA,original_startup_callback='0x3300bc',offline_destination='Town/label2',
  recovered_initialization_destination='InitializeScene/label3',name_factory='0x72227c',name_cases=cases,purchase_restore_cases=purchase_cases,chapter_override_cases=chapter_cases,deferred_scene_ref_balance_verified=True,
  modeled=sorted(m.modeled),physical_device_test=False,accounts_or_formations_accessed=False)
if __name__=='__main__':
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
 text=json.dumps(check(a.binary,a.snapshot),indent=2)+'\n'
 if a.out:a.out.write_text(text)
 print(text)
