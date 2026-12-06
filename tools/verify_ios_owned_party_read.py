"""Execute original Party callback with its own registry pointers; no save IO."""
import argparse,json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import UC_ARM64_REG_X0,UC_ARM64_REG_X1
from verify_ios_character_hydration import Machine,NATIVE_SHA

def check(binary,snapshot):
 m=Machine(binary,snapshot,None)
 functor,args,normal,extra,error=[m.heap+x for x in (0xa000,0xb000,0xc000,0xd000,0xe000)]
 m.put(m.base+0x1090768,'<Q',m.heap+0xf000) # host stack-canary boundary
 m.put(m.api+0xf8,'<QQQ',normal,normal+8,normal+8)
 m.put(normal,'<Q',m.heap+0xe800)
 m.put(m.api+0x110,'<QQQ',0,0,0)
 m.put(functor,'<QQB',m.base+0x11b89b8,m.api,0)
 m.put(args,'<QQB',m.api+0xf8,m.api+0x110,1);m.string(error,b'')
 before=bytes(m.u.mem_read(m.api,0x700));calls=[]
 def hook(u,address,size,_):
  if address==m.base+0x1e47a0:raise AssertionError('Original callback unexpectedly reassigned borrowed party vectors')
  if address==m.base+0x4032c8:
   assert u.reg_read(UC_ARM64_REG_X0)==m.api
   reply=u.reg_read(UC_ARM64_REG_X1)
   assert m.read(reply,'<Q')[0]==m.base+0x11b8a28
   assert m.read(reply+8,'<Q')[0]==m.api
   calls.append('owned-inventory-utility');m.finish_host()
 m.u.hook_add(UC_HOOK_CODE,hook)
 m.call(0x4277f8,functor,args,args+8,args+16,error)
 assert calls==['owned-inventory-utility']
 assert bytes(m.u.mem_read(m.api,0x700))==before
 return dict(native_sha256=NATIVE_SHA,original_callback='0x4277f8',callback_vtable='0x11b89b8',utility_callback_vtable='0x11b8a28',borrowed_normal_registry='GameApi+0xf8',borrowed_extra_registry='GameApi+0x110',original_inventory_utility_reached=True,all_api_bytes_unchanged=True,vector_reassignment_called=False,actual_save_or_network_io=False,physical_device_verified=False)
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path,required=True);a=p.parse_args();r=check(a.binary,a.snapshot);a.out.write_text(json.dumps(r,indent=2)+'\n');print(json.dumps(r,indent=2))
