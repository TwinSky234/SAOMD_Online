"""Run original claim parsers through original GameApi wallet/event consumers.
Only synthetic profiles/receipts. Popup scene listeners/network are not run.
"""
import argparse,json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine,NATIVE_SHA

def fixture_row(m,row,aliases):
 # Modify only synthetic captured Values; preserve the original Darwin hash.
 buckets,count,node,size=m.read(row,'<QQQQ');nodes=[]
 while node:nodes.append(node);node=m.read(node,'<Q')[0]
 assert len(nodes)==size
 for node in nodes:
  name=m.string_bytes(node+16)
  if name in aliases:new,value=aliases[name];m.string(node+16,new);m.put(node+40,'<i',value)
 assert len({m.string_bytes(node+16) for node in nodes})==size,'Synthetic alias introduced duplicate map keys'
 groups={}
 for node in nodes:
  h=m.call(0x2cb28,row+24,node+16);m.put(node+8,'<Q',h);groups.setdefault(h%count,[]).append(node)
 m.u.mem_write(buckets,bytes(count*8));previous=row+16
 for bucket in sorted(groups):
  m.put(buckets+bucket*8,'<Q',previous)
  for node in groups[bucket]:m.put(previous,'<Q',node);previous=node
 m.put(previous,'<Q',0)
 return row

def resource_fixture(m,root,gift,title,materials):
 current=root if gift else m.map(m.lookup(root,'received_rewards'))
 def install(key,row,offset):
  vector=m.read(m.lookup(current,key),'<Q')[0];value=m.heap+offset;m.put(value,'<Qii',row,11,0);m.put(vector,'<QQQ',value,value+16,value+16)
 if title:
  row=m.map(m.lookup(m.snapshot['map'],'equipment_hydration'))
  fixture_row(m,row,{b'master_equipment_id':(b'master_title_id',101),b'level':(b'slot_id',0)});install('title',row,0xe000)
 if materials:
  draw=m.map(m.lookup(m.snapshot['map'],'scout_draw'));data=m.map(m.lookup(draw,'data'));vector=m.read(m.lookup(data,'items'),'<Q')[0];start=m.read(vector,'<Q')[0];row=m.map(start)
  # Scout rows already contain amount. Renaming level to amount produced two
  # identical keys and made lookup depend on the host map's iteration order.
  fixture_row(m,row,{b'master_character_id':(b'master_item_id',1001),b'amount':(b'amount',50)});install('item',row,0xe100)

def check(binary,snapshot,ipa=None,with_title=False,with_materials=False):
 reports=[]
 for kind,parser,consumer in [('normal_claim',0x5cb484,0x435e34),('normal_claim',0x5cc3b4,0x436284),('daily_claim',0x5cb484,0x43605c),('daily_claim',0x5cc3b4,0x436b68),('gift_claim',0x5b549c,0x42d06c)]:
  m=Machine(binary,snapshot,ipa);events=[];applied=[];notices=[]
  m.put(m.base+0x1090768,'<Q',m.heap+0x9000);m.put(m.heap+0x9000,'<Q',0x13579bdf2468ace0)
  carrier,functor,vtable,response,trap=m.heap+0xa000,m.heap+0xa100,m.heap+0xa200,m.heap+0xa300,m.stack+0x300
  mission,vector,user=m.heap+0xb000,m.heap+0xb100,m.heap+0xb200
  m.put(m.api+0x60,'<Q',user);m.put(m.api+0x80,'<Q',77);m.put(user,'<Q',77);m.put(user+0x90,'<I',2)
  m.put(m.api+0x620,'<i',14);m.put(m.api+0x624,'<i',1)
  m.put(mission,'<II',1001,1);m.put(vector,'<Q',mission);m.put(m.api+(0x3a8 if kind=='daily_claim' else 0x390),'<QQQ',vector,vector+8,vector+8)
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
  root=m.map(m.lookup(m.snapshot['map'],'gift_claim' if kind=='gift_claim' else 'normal_claim'))
  if with_title or with_materials:resource_fixture(m,root,kind=='gift_claim',with_title,with_materials)
  m.call(parser,carrier,0,root,response)
  assert len(applied)==1 and events==[dict(ok=True,code=200,payload=applied[0] if kind=='gift_claim' else 0,wallet=19)],events
  assert m.read(m.api+0x620,'<i')[0]==19 and m.read(user+0x90,'<I')[0]==2 and m.read(m.api+0x80,'<Q')[0]==77
  item_report=None
  if with_materials:
   itemBegin,itemEnd,_=m.read(m.api+0xc8,'<QQQ');assert itemEnd-itemBegin==8
   item=m.read(itemBegin,'<Q')[0];item_report=dict(master=m.read(item,'<I')[0],amount=m.call(0xcc74,item+8));assert item_report==dict(master=1001,amount=50)
  title_report=None
  if with_title:
   begin,end,_=m.read(m.api+0x1a8,'<QQQ');assert end-begin==8
   title=m.read(begin,'<Q')[0]
   title_report=dict(pointer=hex(title),id=m.call(0x900c,title+0x10),master=m.call(0x900c,title+0x38),slot=m.read(title+0x64,'<I')[0],received_time=m.read(title+0x60,'<i')[0],party_bytes=m.read(title+0x70,'<Q')[0]-m.read(title+0x68,'<Q')[0])
   assert title_report['id']==777 and title_report['master']==101 and title_report['slot']==0,title_report
   assert title_report['received_time']==0 and title_report['party_bytes']==0
   assert m.loaded[22]['sha256']=='516a7ee75949aef540d1b2932ce195463b6f6ed9b15fd67548895cce3889e223'
   assert m.read(title+8,'<Q')[0], 'Original title master101 absent'
  if kind!='gift_claim':
   assert m.read(mission+4,'<I')[0]==2 and m.read(m.api+0x6a8,'<Q')[0]==applied[0]
   received=m.read(applied[0]+0x98,'<Q')[0];assert m.read(received+0x10,'<i')[0]==5
   m.call(0x401998,m.api);assert m.read(m.api+0x6a8,'<Q')[0]==0
  else:
   assert m.read(m.api+0x624,'<i')[0]==0 and applied[0] in m.frees
  if with_title and title_report:
   # Claim receipt releases its own container; UserTitle remains owned by API.
   # Run the actual deleting destructor, then release the synthetic API vector.
   assert title not in m.frees and m.call(0x900c,title+0x10)==777
   vtable=m.read(title,'<Q')[0];destructor=m.read(vtable+8,'<Q')[0]-m.base;m.call(destructor,title)
   m.call(0xdaf3d0,begin);assert title in m.frees

  if with_materials:
   assert item not in m.frees and m.call(0xcc74,item+8)==50
   storage=m.read(item+8,'<Q')[0];m.call(0xdaf3b8,storage);m.call(0xdaf3d0,item);m.call(0xdaf3d0,itemBegin)
  assert set(m.allocations)==m.frees,dict(allocations=len(m.allocations),frees=len(m.frees),remaining=[hex(p) for p in set(m.allocations)-m.frees])
  reports.append(dict(kind=kind,original_parser=hex(parser),original_consumer=hex(consumer),wallet_before=14,wallet_after=19,receive_delta=5,
   success_event_dispatched=True,original_payload_lifetime_preserved=True,title=title_report,item=item_report,formation_2_preserved=True,account_77_preserved=True,modeled=sorted(m.modeled)))
 return dict(native_sha256=NATIVE_SHA,cases=reports,physical_device_test=False,network_attempted=False,real_account_accessed=False,popup_scene_tested=False,synthetic_title_fixture=with_title,synthetic_material_fixture=with_materials,title_master_sha256="516a7ee75949aef540d1b2932ce195463b6f6ed9b15fd67548895cce3889e223" if with_title else None)
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path);p.add_argument('--ipa',type=Path);p.add_argument('--with-title',action='store_true');p.add_argument('--with-materials',action='store_true');a=p.parse_args()
 text=json.dumps(check(a.binary,a.snapshot,a.ipa,a.with_title,a.with_materials),indent=2)+'\n'
 if a.out:a.out.write_text(text)
 print(text)
