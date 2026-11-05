"""Execute original SDK string-key room properties and PartyNetwork self-slot.
Synthetic tables/peer only; no socket, real account, formation or save is used.
"""
import argparse,json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine,NATIVE_SHA

def check(binary,snapshot):
 m=Machine(binary,snapshot,None);slots=[];cf={};cfSerial=0;host=False;capturePublish=False;published=[];playerUpdates=[]
 playerTrap=m.stack+0x300
 m.put(m.base+0x1090768,'<Q',m.heap+0x9000);m.put(m.heap+0x9000,'<Q',0x13579bdf2468ace0)
 def sdk(u,address,size,_):
  nonlocal cfSerial
  off=address-m.base;x0=u.reg_read(UC_ARM64_REG_X0)
  if address==playerTrap:
   playerUpdates.append(dict(actor=u.reg_read(UC_ARM64_REG_X1),properties=u.reg_read(UC_ARM64_REG_X2)))
   u.reg_write(UC_ARM64_REG_X0,1);m.modeled.add('SDK_player_property_send_boundary_no_socket')
  elif off==0x772a78:u.reg_write(UC_ARM64_REG_X0,m.allocate(x0));m.modeled.add('SDK_allocation')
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
  elif off==0x10e464:u.reg_write(UC_ARM64_REG_X0,int(host));m.modeled.add('synthetic_network_role')
  elif off==0x7904e0:
   assert x0==network+8;u.reg_write(UC_ARM64_REG_X0,m.heap+0xe000);m.modeled.add('synthetic_current_SDK_room')
  elif off==0x79ad3c:
   assert x0==m.heap+0xe000 and u.reg_read(UC_ARM64_REG_X30)==m.base+0x3869b8
   if capturePublish:u.emu_stop();return
   published.append(u.reg_read(UC_ARM64_REG_X1));u.reg_write(UC_ARM64_REG_X0,1);m.modeled.add('SDK_publish_boundary_no_socket')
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
 # Execute the ORIGINAL host slot publisher up to its SDK call. While paused,
 # keep its stack/table alive, translate a private copy on a disjoint stack,
 # then resume the original call with that copy. No nested emulator invocation
 # occurs inside a Unicorn hook and no expired SDK table is dereferenced.
 host=True;hostPublications=[];outgoing=m.heap+0xf000
 for slot,id in [(1,1),(2,987654321)]:
  capturePublish=True
  for r,v in [(UC_ARM64_REG_X0,network),(UC_ARM64_REG_X1,slot),(UC_ARM64_REG_X2,id),
              (UC_ARM64_REG_SP,m.stack+0x1f000),(UC_ARM64_REG_X30,m.stop)]:m.u.reg_write(r,v)
  m.u.emu_start(m.base+0x386878,m.stop,count=1000000)
  assert m.u.reg_read(UC_ARM64_REG_PC)==m.base+0x79ad3c,m.last
  source=m.u.reg_read(UC_ARM64_REG_X1);context=m.u.context_save();savedStack=m.stack;m.stack-=0x10000
  originalBytes=bytes(m.u.mem_read(source,72));key='u'+str(slot)
  assert get(source,key)==id
  m.call(0x772f1c,outgoing,source)
  if id==1:put(outgoing,key,123456789)
  wire=get(outgoing,key);assert wire==(123456789 if id==1 else id)
  assert get(source,key)==id and bytes(m.u.mem_read(source,72))==originalBytes
  m.stack=savedStack;m.u.context_restore(context);m.u.reg_write(UC_ARM64_REG_X1,outgoing);capturePublish=False
  m.u.emu_start(m.base+0x79ad3c,m.stop,count=1000000)
  assert m.u.reg_read(UC_ARM64_REG_PC)==m.stop,m.last
  assert published[-1]==outgoing and m.read(network+0x3a0+slot*24,'<Q')[0]==id
  hostPublications.append(dict(slot=slot,native_id=id,wire_id=wire,original_publisher='0x386878',SDK_caller='0x3869b8',native_slot_unchanged=True))
  m.call(0x772e7c,outgoing)
 # The actual MutablePlayer setter filters, merges and owns a COPY of the ten
 # Android v1 team properties. Execute it against a synthetic local player and
 # stop only at the SDK send boundary; no invented merge/getter implementation.
 player,sdkClient,sdkVtable,source=m.heap+0x11000,m.heap+0x12000,m.heap+0x13000,m.heap+0x14000
 m.put(sdkClient,'<Q',sdkVtable);m.put(sdkVtable+0x108,'<Q',playerTrap)
 m.put(sdkClient+0x140,'<Q',player);m.put(player+0x80,'<Q',sdkClient);m.put(player+8,'<I',1)
 m.call(0x772e78,player+0x28);m.call(0x772e78,source)
 assert m.call(0x7905c4,sdkClient)==player and m.call(0x79fa38,player)==player+0x28
 put(player+0x28,'uid',123456789)
 m.call(0x38b17c,sdkClient-8,1)
 fields={'saomd_coop_profile_v1':1}
 for slot,(id,master,level)in enumerate([(3,303,100),(0,0,0),(2,202,80)],1):
  fields.update({f'saomd_coop_c{slot}':id,f'saomd_coop_m{slot}':master,f'saomd_coop_l{slot}':level})
 for key,n in fields.items():put(source,key,n)
 m.call(0x79a8e0,player,source)
 assert playerUpdates and playerUpdates[-1]['actor']==1
 assert get(player+0x28,'uid')==123456789
 assert all(get(player+0x28,key)==n for key,n in fields.items())
 assert m.call(0x38598c,sdkClient-8,source,2,0)==0
 assert m.call(0x38598c,sdkClient-8,player+0x28,2,0)==1
 m.call(0x772e7c,source)
 assert all(get(player+0x28,key)==n for key,n in fields.items())
 # The player-name property survives destruction of both temporary SDK strings.
 name_key=b'saomd_player_name_v1\0'
 label="Test \u83ef"
 text,wide=m.heap+0xc600,m.heap+0xc700
 m.call(0x772e78,source)
 m.u.mem_write(wide,(label+'\0').encode('utf-32-le'));m.call(0x77b67c,text,wide)
 m.u.mem_write(name,name_key);m.u.reg_write(UC_ARM64_REG_X8,keyObject);m.call(0x7766f8,name)
 m.u.reg_write(UC_ARM64_REG_X8,valueObject);m.call(0x1b95d8,text)
 m.call(0x773214,source,keyObject,valueObject)
 m.call(0x773ccc,keyObject);m.call(0x773ccc,valueObject);m.call(0x77b7e4,text)
 m.call(0x79a8e0,player,source);m.call(0x772ee0,source)
 m.put(keyCell,'<Q',name);field=m.call(0x385608,player+0x28,keyCell)
 assert field and m.call(0x7739e4,field)==0x73 and m.call(0x773a04,field)==0
 jstring=m.call(0x773fb4,field)
 chars,capacity,length=m.read(jstring+8,'<QII')
 assert chars and length<=capacity and m.u.mem_read(chars,length*4).decode('utf-32-le')==label
 # The original Ready setter publishes boolean rd through that same player.
 # Its original receiver reads it as boolean, not a scalar-long team field.
 assert bytes(m.u.mem_read(m.base+0xfa4475,3))==b'rd\0'
 ready=[]
 for value in (0,1,0):
  m.call(0x38b17c,sdkClient-8,value)
  observed=m.call(0x38598c,sdkClient-8,player+0x28,2,0)
  assert observed==value
  assert all(get(player+0x28,key)==n for key,n in fields.items()) and get(player+0x28,'uid')==123456789
  ready.append(dict(requested=bool(value),original_receiver=bool(observed)))
 m.call(0x772e7c,player+0x28)
 assert not cf
 assert set(m.allocations)==m.frees,dict(allocated=len(m.allocations),freed=len(m.frees))
 return dict(native_sha256=NATIVE_SHA,string_key_constructor='0x7766f8',room_property_lookup='0x385608',scalar_long_getter='0x10d630',
  original_room_properties_callback='0x38545c',wire=123456789,local=1,untranslated_native_slot=0,actual_native_slot=2,peer_preserved=987654321,
  host_publications=hostPublications,SDK_source_unchanged=True,native_account_ID_unchanged=True,all_buffers_freed=True,
  peer_team_properties=fields,original_player_setter='0x79a8e0',player_getters_verified=True,player_uid_preserved=True,player_properties_outlived_source=True,
  original_ready_setter='0x38b17c',original_ready_reader='0x38598c',ready_property='rd',ready_cases=ready,
  player_name_property_retained=True,team_delta_excludes_ready=True,
  modeled=sorted(m.modeled),network_attempted=False,physical_device_test=False,account_or_formation_accessed=False)
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
 text=json.dumps(check(a.binary,a.snapshot),indent=2)+'\n'
 if a.out:a.out.write_text(text)
 print(text)
