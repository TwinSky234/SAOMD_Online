"""Execute original SDK string-key room properties and PartyNetwork self-slot.
Synthetic tables/peer only; no socket, real account, formation or save is used.
"""
import argparse,json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine,NATIVE_SHA

def check(binary,snapshot):
 m=Machine(binary,snapshot,None);slots=[];cf={};cfSerial=0
 m.put(m.base+0x1090768,'<Q',m.heap+0x9000);m.put(m.heap+0x9000,'<Q',0x13579bdf2468ace0)
 def sdk(u,address,size,_):
  nonlocal cfSerial
  off=address-m.base;x0=u.reg_read(UC_ARM64_REG_X0)
  if off==0x772a78:u.reg_write(UC_ARM64_REG_X0,m.allocate(x0));m.modeled.add('SDK_allocation')
  elif off==0x772abc:
   if x0:assert x0 in m.allocations and x0 not in m.frees;m.frees.add(x0)
   m.modeled.add('SDK_free')
  elif off==0xdaf838:u.mem_write(x0,bytes(u.reg_read(UC_ARM64_REG_X1)));m.modeled.add('bzero')
  elif off==0xdb0384:u.mem_write(x0,bytes([u.reg_read(UC_ARM64_REG_X1)&255])*u.reg_read(UC_ARM64_REG_X2));m.modeled.add('memset')
  elif off==0xdb0bc4:
   source=u.reg_read(UC_ARM64_REG_X1);n=0
   while u.mem_read(source+n,1)[0]:n+=1;assert n<4096
   u.mem_write(x0,bytes(u.mem_read(source,n+1)));m.modeled.add('strcpy')
  elif off in [0xdae278,0xdae26c]:
   source=u.reg_read(UC_ARM64_REG_X1)
   if off==0xdae278:
    n=0
    while u.mem_read(source+n,1)[0]:n+=1;assert n<4096
    text=bytes(u.mem_read(source,n)).decode('utf8')
   else:
    n=u.reg_read(UC_ARM64_REG_X2);encoding=u.reg_read(UC_ARM64_REG_X3);assert encoding==0x1c000100 and n<4096
    text=bytes(u.mem_read(source,n)).decode('utf-32-le')
   cfSerial+=1;pointer=m.heap+0x500+cfSerial*8;cf[pointer]=text;u.reg_write(UC_ARM64_REG_X0,pointer);m.modeled.add('CoreFoundation_string_encoding')
  elif off==0xdae2a8:u.reg_write(UC_ARM64_REG_X0,len(cf[x0]));m.modeled.add('CoreFoundation_string_encoding')
  elif off==0xdae284:
   start,n,encoding,dest,maximum=[u.reg_read(r) for r in [UC_ARM64_REG_X1,UC_ARM64_REG_X2,UC_ARM64_REG_X3,UC_ARM64_REG_X6,UC_ARM64_REG_X7]]
   assert encoding in [0x1c000100,0x08000100];text=cf[x0][start:start+n];data=text.encode('utf-32-le' if encoding==0x1c000100 else 'utf8');assert len(data)<=maximum
   if dest:u.mem_write(dest,data)
   used=m.read(u.reg_read(UC_ARM64_REG_SP),'<Q')[0]
   if used:m.put(used,'<Q',len(data))
   u.reg_write(UC_ARM64_REG_X0,len(text));m.modeled.add('CoreFoundation_string_encoding')
  elif off==0xdae230:del cf[x0];m.modeled.add('CoreFoundation_string_encoding')
  elif off==0xdb0e64:
   n=0
   while m.read(x0+n*4,'<I')[0]:n+=1;assert n<4096
   u.reg_write(UC_ARM64_REG_X0,n);m.modeled.add('wcslen')
  elif off==0xdb0e58:
   source=u.reg_read(UC_ARM64_REG_X1);n=0
   while m.read(source+n*4,'<I')[0]:n+=1;assert n<4096
   u.mem_write(x0,bytes(u.mem_read(source,(n+1)*4)));m.modeled.add('wcscpy')
  elif off==0xdb0e4c:
   other=u.reg_read(UC_ARM64_REG_X1);n=0
   while True:
    a,b=m.read(x0+n*4,'<I')[0],m.read(other+n*4,'<I')[0]
    if a!=b or not a:break
    n+=1;assert n<4096
   u.reg_write(UC_ARM64_REG_X0,((a>b)-(a<b))&((1<<64)-1));m.modeled.add('wcscmp')
  elif off==0x10e464:u.reg_write(UC_ARM64_REG_X0,0);m.modeled.add('synthetic_guest_role')
  elif off==0x38b1fc:slots.append(u.reg_read(UC_ARM64_REG_X1));m.modeled.add('observe_local_slot_property_publish')
  elif off==0x10e120:m.modeled.add('room_property_notification_boundary')
  else:return
  m.finish_host()
 m.u.hook_add(UC_HOOK_CODE,sdk)
 table,copy,keyObject,valueObject,keyCell,name,value,sizes,network=m.heap+0xa000,m.heap+0xb000,m.heap+0xc000,m.heap+0xc100,m.heap+0xc200,m.heap+0xc300,m.heap+0xc400,m.heap+0xc500,m.heap+0xd000
 m.put(sizes,'<i',1)
 def put(table,key,n):
  m.u.mem_write(name,key.encode()+b'\0');m.u.reg_write(UC_ARM64_REG_X8,keyObject);m.call(0x7766f8,name)
  m.put(value,'<Q',n);m.u.reg_write(UC_ARM64_REG_X4,0);m.u.reg_write(UC_ARM64_REG_X5,sizes);m.u.reg_write(UC_ARM64_REG_X6,1)
  m.call(0x7738a0,valueObject,value,0x6c,0);m.call(0x773214,table,keyObject,valueObject)
  m.call(0x773ccc,keyObject);m.call(0x773a40,valueObject)
 def get(table,key):
  m.u.mem_write(name,key.encode()+b'\0');m.put(keyCell,'<Q',name);field=m.call(0x385608,table,keyCell)
  if not field:return None
  pointer=m.call(0x10d630,field);assert pointer;return m.read(pointer,'<Q')[0]
 m.call(0x772e78,table)
 for k,n in [('u1',987654321),('u2',123456789),('u3',0),('si',777)]:put(table,k,n)
 original=bytes(m.u.mem_read(table,72));m.call(0x772f1c,copy,table);put(copy,'u2',1)
 assert [get(copy,k) for k in ['u1','u2','u3','si']]==[987654321,1,0,777]
 assert [get(table,k) for k in ['u1','u2','u3','si']]==[987654321,123456789,0,777]
 assert bytes(m.u.mem_read(table,72))==original
 m.put(m.api+0x80,'<Q',1);m.put(network+0x298,'<B',5)
 m.call(0x38545c,network,table)
 assert m.read(network+0x380,'<I')[0]==0 and slots==[]
 m.u.mem_write(network,bytes(0x600));m.put(network+0x298,'<B',5)
 m.call(0x38545c,network,copy)
 assert m.read(network+0x380,'<I')[0]==2 and slots==[2],(m.read(network+0x380,'<I'),slots)
 assert m.read(network+0x3b8,'<Q')[0]==987654321 and m.read(network+0x3d0,'<Q')[0]==1
 assert m.read(m.api+0x80,'<Q')[0]==1
 m.call(0x772e7c,copy);m.call(0x772e7c,table)
 assert not cf
 assert set(m.allocations)==m.frees,dict(allocated=len(m.allocations),freed=len(m.frees))
 return dict(native_sha256=NATIVE_SHA,string_key_constructor='0x7766f8',room_property_lookup='0x385608',scalar_long_getter='0x10d630',
  original_room_properties_callback='0x38545c',wire=123456789,local=1,untranslated_native_slot=0,actual_native_slot=2,peer_preserved=987654321,
  SDK_source_unchanged=True,native_account_ID_unchanged=True,all_buffers_freed=True,modeled=sorted(m.modeled),network_attempted=False,physical_device_test=False,account_or_formation_accessed=False)
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
 text=json.dumps(check(a.binary,a.snapshot),indent=2)+'\n'
 if a.out:a.out.write_text(text)
 print(text)
