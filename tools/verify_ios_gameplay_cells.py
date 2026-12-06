"""Execute original owned-cell updates and reward application in synthetic memory.

This never accesses a phone/account. Real IPA masters, original checked setters,
stat recalculation, reward parser and GameApi resource consumer are executed.
"""
import argparse,json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine,NATIVE_SHA
from verify_ios_coop_host_party import native_map

def verify_evolution_case(binary,snapshot,ipa,rarity):
 iron_sword=rarity==1
 master=1100021 if iron_sword else 3101662
 cost=4320 if iron_sword else 8640
 m=Machine(binary,snapshot,ipa)
 canary=m.allocate(8);m.put(canary,'<Q',0x13579bdf2468ace0);m.put(m.base+0x1090768,'<Q',canary)
 user=m.allocate(0x158);m.call(0x2ad7c,user,77);m.put(user+0x90,'<I',2)
 m.put(m.api+0x60,'<Q',user);m.put(m.api+0x80,'<Q',77);m.put(m.api+0x620,'<i',82)
 # Execute the actual offline-driver allocation branch in GameApi::instance.
 # Starting the vtable three entries later would select the Favorite stub.
 def capture_driver(u,address,size,_):
  u.reg_write(UC_ARM64_REG_X0,u.reg_read(UC_ARM64_REG_X19))
  u.reg_write(UC_ARM64_REG_PC,m.stop)
 done=m.base+0x3fbeb0
 capture=m.u.hook_add(UC_HOOK_CODE,capture_driver,begin=done,end=done)
 driver=m.call(0x3fbe60)
 m.u.hook_del(capture)
 assert m.read(driver,'<Q')==(m.base+0x112af40,)
 assert m.read(m.base+0x112af40+0x138,'<Q')==(m.base+0x1d92c0,)
 m.put(m.api+0x10,'<Q',driver)
 event=b'GameApiEvent::evolveEquipmentEventName';name=m.allocate(len(event)+1)
 m.u.mem_write(name,event+b'\0');m.put(m.base+0x137df18,'<Q',name)
 carrier=m.allocate(48);functor=m.allocate(16);table=m.allocate(64);response=m.allocate(4);trap=m.stack+0x300
 m.put(carrier+0x28,'<Q',functor);m.put(functor,'<Q',table);m.put(table+48,'<Q',trap);m.put(response,'<i',200)
 requests=[];events=[];ui=[]
 popup_event=m.allocate(1);confirmed_event=m.allocate(1)
 m.put(m.base+0x137ee88,'<Q',popup_event);m.put(m.base+0x137e878,'<Q',confirmed_event)
 def fields(root):
  result={};node=m.read(root+16,'<Q')[0]
  while node:
   key=m.string_bytes(node+16).decode();value,kind=m.read(node+40,'<Qi')
   if kind==9:value=m.string_bytes(value).decode()
   elif kind==8:value&=255
   elif kind==10:
    start,end,_=m.read(value,'<QQQ');value=[m.read(entry,'<Qi') for entry in range(start,end,16)]
   result[key]=(value,kind);node=m.read(node,'<Q')[0]
  return result
 def hook(u,address,size,_):
  off=address-m.base
  if address==trap:
   reward=m.read(u.reg_read(UC_ARM64_REG_X1),'<Q')[0];assert reward
   u.reg_write(UC_ARM64_REG_X0,m.api);u.reg_write(UC_ARM64_REG_X1,reward);u.reg_write(UC_ARM64_REG_PC,m.base+0x409d80);return
  if off==0x4026a4:
   assert m.string_bytes(u.reg_read(UC_ARM64_REG_X1))==event
   p=u.reg_read(UC_ARM64_REG_X2);events.append((m.read(p,'<I')[0],u.reg_read(UC_ARM64_REG_X3)));m.finish_host();return
  if off==0x50194:
   assert m.read(u.reg_read(UC_ARM64_REG_X0),'<4s')[0]==b'{0}\0'
   value=m.read(u.reg_read(UC_ARM64_REG_X2),'<I')[0];m.string(u.reg_read(UC_ARM64_REG_X8),str(value).encode());m.finish_host();return
  if off==0x1d92c0:
   assert u.reg_read(UC_ARM64_REG_X0)==driver and u.reg_read(UC_ARM64_REG_X3)==77
   body=fields(u.reg_read(UC_ARM64_REG_X4));vector,kind=body['material_item'];assert kind==10
   body['material_item']=[fields(value) for value,entry_kind in vector if entry_kind==11];assert len(body['material_item'])==len(vector)
   callback=m.read(u.reg_read(UC_ARM64_REG_X5)+24,'<Q')[0]
   requests.append((m.string_bytes(u.reg_read(UC_ARM64_REG_X1)).decode(),body,m.read(callback,'<Q')[0]-m.base));m.finish_host();return
  if off==0xd2d8:
   name=u.reg_read(UC_ARM64_REG_X1);payload=u.reg_read(UC_ARM64_REG_X0)
   assert name in (popup_event,confirmed_event)
   ui.append((name,m.read(payload+0x24,'<I')[0] if name==popup_event else m.read(payload,'<B')[0]))
   m.finish_host();return
  if off in (0x688978,0x689760,0x89150,0xd3f8,0x40291c):m.finish_host()
 m.u.hook_add(UC_HOOK_CODE,hook)
 prices=[m.call(0x56c378,rarity) for rarity in range(1,5)];assert prices==[4320,8640,16300,32600]
 assert [m.call(0x56cac4,rarity)-1 for rarity in range(1,6)]==[1,2,3,4,-1]
 payload={'gold':10000,'diamond':82,'item':[{'id':10002,'master_item_id':10002,'amount':1}],
  'equipment':[{'id':777,'master_equipment_id':master,'level':10 if iron_sword else 20,'favorite':1},{'id':778,'master_equipment_id':master,'level':1,'favorite':0}],
  'title':[],'received_gift_count':0,'cannot_receive_gifts':[]}
 m.call(0x5b549c,carrier,0,native_map(m,payload),response)
 selected=m.allocate(4);m.put(selected,'<I',778)
 layer=m.allocate(0x760);m.put(layer,'<Q',m.base+0x11b26f0)
 m.put(layer+0x70c,'<I',777);m.put(layer+0x710,'<QQQ',selected,selected+4,selected+4)
 m.put(layer+0x728,'<B',1);m.put(layer+0x740,'<B',1)
 tree=layer+0x748;m.put(tree,'<QQQ',tree+8,0,0)
 if not iron_sword:
  assert m.call(0x3ea668,layer)==0
  pair=m.allocate(8);m.put(pair,'<ii',10002,1);m.call(0x360c00,tree,pair,pair)
 assert m.call(0x3ea668,layer)==1
 m.call(0x3ea51c,layer,0,2)
 assert ui==[(popup_event,2)]
 confirmation=m.allocate(16);m.put(confirmation+8,'<Q',layer)
 m.call(0x3ea92c,confirmation)
 assert ui[-1]==(confirmed_event,0)

 # Model the UI event's delivery to the original controller, then execute
 # the controller and the real request builder using the selected materials.
 controller=m.allocate(0x358);m.put(controller+0x318,'<I',777)
 m.put(controller+0x320,'<QQQ',selected,selected+4,selected+4)
 m.call(0x3ea224,controller+0x338,tree)
 event_wrapper=m.allocate(0x28);flag=m.allocate(1);m.put(event_wrapper+0x20,'<Q',flag)
 m.call(0x16f90c,controller,event_wrapper)
 expected_items=[] if iron_sword else [{'master_item_id':(10002,3),'amount':(1,3)}]
 expected=('equipment/evolve',{'base_equipment_id':('777',9),'material_equipment':([(778,3)],10),
  'material_item':expected_items,'use_diamond':(0,8)},0x11b9668)
 assert requests==[expected],(requests,expected)
 requests.clear()
 # Submit the same selection directly after the original dialog.
 m.u.reg_write(UC_ARM64_REG_X4,0)
 m.call(0x4080c0,m.api,777,layer+0x710,tree)
 assert requests==[expected],(requests,expected)
 gear=m.call(0x406910,m.api,777)
 closure=m.allocate(48);m.put(closure,'<QQQQQIB',m.base+0x11b9668,m.api,selected,selected+4,selected+4,777,0)
 ok=m.allocate(1);m.put(ok,'<B',1)
 reply={'gold_cost':cost}
 if not iron_sword:reply['remain_items']={'master_item_id':10002,'amount':0}
 m.call(0x42b710,closure,native_map(m,reply),ok,response)
 assert m.call(0x406910,m.api,777)==gear and m.read(gear+8,'<III')==(777,1,master+1)
 assert m.call(0x406910,m.api,778)==0
 assert bool(m.call(0x3ff610,m.api,10002))==iron_sword
 assert m.call(0xcc74,user+0xc0)==10000-cost and events==[(777,1)]
 assert m.read(m.api+0x620,'<i')[0]==82 and m.read(user+0x90,'<I')[0]==2
 return {'rarity':rarity,'col_spent':cost,'copy_consumed':True,'ingot_consumed':not iron_sword,'confirmation_verified':True}

def verify_evolution(binary,snapshot,ipa):
 cases=[verify_evolution_case(binary,snapshot,ipa,rarity) for rarity in (1,2)]
 return {'native_sha256':NATIVE_SHA,'equipment_evolution_builder':'0x4080c0','equipment_evolution_consumer':'0x42b710',
  'prices':[4320,8640,16300,32600],'same_owned_id':True,'original_material_gate':True,'materials_consumed':True,'formation_preserved':True,
  'cases':cases}

def verify(binary,snapshot,ipa):
 m=Machine(binary,snapshot,ipa)
 canary=m.allocate(8)
 m.put(canary,'<Q',0x13579bdf2468ace0)
 m.put(m.base+0x1090768,'<Q',canary)
 character=m.allocate(0x830);m.call(0x2b0a4,character);m.put(character+0x68,'<Q',77)
 root=m.map(m.lookup(m.snapshot['map'],'scout_draw'));data=m.map(m.lookup(root,'data'))
 base=m.map(m.read(m.read(m.lookup(data,'items'),'<Q')[0],'<Q')[0]);m.call(0x23216c,character,base)
 overlay=m.map(m.lookup(m.snapshot['map'],'character_save_overlay'));m.call(0x23216c,character,overlay)
 def metadata():
  out={}
  for name,offset,stride in [('groups',0x798,4),('slots',0x778,16),('sorties',0x818,16)]:
   b,e,c=m.read(character+offset,'<QQQ');assert b<=e<=c and (e-b)%stride==0
   out[name]=bytes(m.u.mem_read(b,e-b)).hex() if b else ''
  out['skills']=[m.call(0x900c,character+0x330+i*40)for i in range(3)]
  out['abilities']=[m.call(0xcc74,character+0xc8+i*40)for i in range(10)]
  out['identity']=m.read(character+0x10,'<I')+m.read(character+0x68,'<Q')
  return out
 before=metadata();baseStats=[m.call(0xcc74,character+0x438+i*40)for i in range(10)]
 # These exact fields/setters already have full save/decoder verification.
 m.call(0x28680,character+0x70,2);m.call(0x28680,character+0x98,17);m.put(character+0xc0,'<i',110)
 for fn in (0x2306cc,0x2307b4,0x230a60):m.call(fn,character)
 after=metadata();stats=[m.call(0xcc74,character+0x438+i*40)for i in range(10)]
 assert before==after,(before,after)
 assert m.call(0xcc74,character+0x70)==2 and m.call(0xcc74,character+0x98)==17 and m.read(character+0xc0,'<i')[0]==110
 assert stats[0]>baseStats[0] and stats[2]>baseStats[2]
 user=m.allocate(0x158);m.call(0x2ad7c,user,77);m.put(user+0x90,'<I',2)
 m.put(m.api+0x60,'<Q',user);m.put(m.api+0x80,'<Q',77);m.put(m.api+0x620,'<i',82)
 # Original gift resource parser is reused without a Gift-count or popup handler.
 # Its shared409d80 resource consumer creates original owned Item/Equipment cells.
 payload={'gold':297,'diamond':82,'item':[{'id':1001,'master_item_id':1001,'amount':3}],
  'equipment':[{'id':777,'master_equipment_id':1100021,'level':1,'favorite':0}],
  'title':[],'received_gift_count':0,'cannot_receive_gifts':[]}
 carrier=m.allocate(48);functor=m.allocate(16);table=m.allocate(64);response=m.allocate(4);trap=m.stack+0x300
 m.put(carrier+0x28,'<Q',functor);m.put(functor,'<Q',table);m.put(table+48,'<Q',trap);m.put(response,'<i',200)
 calls=[];strengthen_events=[];strengthen_requests=[];sale_requests=[];sale_events=[]
 driver=m.allocate(8)
 m.put(driver,'<Q',m.base+0x112af40)
 m.put(m.api+0x10,'<Q',driver)
 def hook(u,address,size,_):
  off=address-m.base
  if address==trap:
   reward=m.read(u.reg_read(UC_ARM64_REG_X1),'<Q')[0];assert reward
   calls.append(reward);u.reg_write(UC_ARM64_REG_X0,m.api);u.reg_write(UC_ARM64_REG_X1,reward);u.reg_write(UC_ARM64_REG_PC,m.base+0x409d80);return
  if off==0x4026a4:
   event=m.string_bytes(u.reg_read(UC_ARM64_REG_X1))
   events=sale_events if event==b'GameApiEvent::sellEquipmentEventName' else strengthen_events
   events.append(u.reg_read(UC_ARM64_REG_X3));m.finish_host();return
  if off==0x50194:
   # Model formatting the owned integer ID. The original builder still
   # encodes the request map, route string and completion object.
   assert m.read(u.reg_read(UC_ARM64_REG_X0),'<4s')[0]==b'{0}\0'
   equipment_id=m.read(u.reg_read(UC_ARM64_REG_X2),'<I')[0]
   m.string(u.reg_read(UC_ARM64_REG_X8),str(equipment_id).encode())
   m.finish_host();return
  if off==0x1d8e7c:
   assert u.reg_read(UC_ARM64_REG_X0)==driver and u.reg_read(UC_ARM64_REG_X3)==77
   path=m.string_bytes(u.reg_read(UC_ARM64_REG_X1)).decode()
   node=m.read(u.reg_read(UC_ARM64_REG_X4)+16,'<Q')[0]
   fields={}
   while node:
    name=m.string_bytes(node+16).decode()
    value,kind=m.read(node+40,'<Qi')
    fields[name]=(m.string_bytes(value).decode() if kind==9 else value,kind)
    node=m.read(node,'<Q')[0]
   callback=m.read(u.reg_read(UC_ARM64_REG_X5)+24,'<Q')[0]
   strengthen_requests.append((path,fields,m.read(callback,'<Q')[0]-m.base))
   m.finish_host();return
  if off==0x1d8e78:
   assert u.reg_read(UC_ARM64_REG_X0)==driver and u.reg_read(UC_ARM64_REG_X3)==77
   path=m.string_bytes(u.reg_read(UC_ARM64_REG_X1)).decode()
   node=m.read(u.reg_read(UC_ARM64_REG_X4)+16,'<Q')[0]
   assert m.string_bytes(node+16)==b'equipment_id' and m.read(node,'<Q')[0]==0
   vector,kind=m.read(node+40,'<Qi');assert kind==10
   begin,end,_=m.read(vector,'<QQQ')
   ids=[m.read(entry,'<Qi') for entry in range(begin,end,16)]
   callback=m.read(u.reg_read(UC_ARM64_REG_X5)+24,'<Q')[0]
   sale_requests.append((path,ids,m.read(callback,'<Q')[0]-m.base))
   m.finish_host();return
  if off==0xdaf7f0:
   value=bytearray();address=u.reg_read(UC_ARM64_REG_X0)
   while byte:=m.read(address+len(value),'<B')[0]:
    assert 48<=byte<=57 and len(value)<10
    value.append(byte)
   u.reg_write(UC_ARM64_REG_X0,int(value));m.finish_host();return
  if off in (0x89150,0xd3f8,0x40291c):m.finish_host()
 m.u.hook_add(UC_HOOK_CODE,hook)
 m.call(0x5b549c,carrier,0,native_map(m,payload),response)
 assert len(calls)==1 and m.call(0xcc74,user+0xc0)==297 and m.read(m.api+0x620,'<i')[0]==82
 b,e,c=m.read(m.api+0xc8,'<QQQ');assert e-b==8;item=m.read(b,'<Q')[0]
 assert m.read(item,'<I')[0]==1001 and m.call(0xcc74,item+8)==3
 b,e,c=m.read(m.api+0x188,'<QQQ');assert e-b==8;gear=m.read(b,'<Q')[0]
 assert m.read(gear+8,'<iIi')[:2]==(777,1) # id, level; master is at+10
 assert m.read(gear+0x10,'<I')[0]==1100021
 assert m.read(user+0x90,'<I')[0]==2
 layer=m.allocate(0xa54)
 m.put(layer+0x718,'<I',777)
 m.put(layer+0xa50,'<I',2)
 m.call(0xc271c,layer,0)
 m.call(0x739f70,layer)
 assert len(strengthen_requests)==2
 normal,tutorial=strengthen_requests
 assert normal[0]=='equipment/strengthen' and normal[2]==0x11b9348
 assert tutorial==('equipment/tutorial-strengthen',{'equipment_id':('777',9),'level':(2,2)},0x11b93e0)
 assert normal[1].pop('use_diamond')[0]==0 and normal[1]==tutorial[1]
 m.call(0x1d670c,user,0);assert m.call(0xcc74,user+0xc0)==0
 # Execute the original strengthening response consumer, not just the decoder.
 # The runtime has already paid the saved Col cost, so its callback reports a
 # zero debit and absolute remaining material amounts to avoid paying twice.
 m.call(0x1d670c,user,500)
 strengthened={'new_level':2,'gold_cost':0,'super_success_count':0,'total_diamond':82,
  'remain_items':[{'master_item_id':1001,'amount':1}]}
 strengthen_map=native_map(m,strengthened)
 m.u.reg_write(UC_ARM64_REG_X4,777);m.u.reg_write(UC_ARM64_REG_X5,0)
 m.call(0x406d40,m.api,strengthen_map,1,200)
 assert m.read(gear+12,'<I')[0]==2 and m.call(0xcc74,user+0xc0)==500, (m.read(gear+8,'<III'),m.call(0xcc74,user+0xc0),strengthen_events)
 assert m.call(0xcc74,item+8)==1 and strengthen_events==[1]
 assert m.call(0x56cad0,101,1,1)==101 and m.call(0x56cad0,101,10,1)==146
 keep=dict(payload['equipment'][0],id=778)
 m.call(0x5b549c,carrier,0,native_map(m,dict(payload,gold=500,item=[],equipment=[keep])),response)
 selected=m.allocate(4);m.put(selected,'<I',777)
 selection=m.allocate(24);m.put(selection,'<QQQ',selected,selected+4,selected+4)
 m.call(0x405980,m.api,selection)
 assert sale_requests==[('equipment/sell',[(777,3)],0x11b9248)]
 sale=m.allocate(16);m.put(sale,'<QQ',m.base+0x11b9248,m.api)
 ok=m.allocate(1);m.put(ok,'<B',1)
 m.call(0x42a12c,sale,native_map(m,{'sold':['777'],'totalGold':146}),ok,response)
 assert m.call(0x406910,m.api,777)==0 and m.call(0x406910,m.api,778)!=0
 assert m.call(0xcc74,user+0xc0)==646 and sale_events==[1]
 result=m.allocate(0x330);m.call(0x1e0d58,result);drop=m.allocate(8);m.put(drop,'<II',10101,1010101);m.call(0x599080,result,drop)
 b,e,c=m.read(result+0xa8,'<QQQ');assert e-b==8 and m.read(b,'<II')==(10101,1010101)
 # Original DummyDriver writes ownerUID at+0 and native characterID at+8.
 # The int-pair tree is packed at node+28, not the pointer-aligned+32.
 party=m.allocate(48);m.put(party,'<QiiiiQQQ',77,96,3,17,120,0,0,0);m.put(party+24,'<Q',party+32);pair=m.allocate(8)
 for level,exp in [(2,100),(3,110)]:m.put(pair,'<ii',level,exp);m.call(0x360c00,party+24,pair,pair)
 def walk(root):
  if not root:return []
  l,r=m.read(root,'<QQ');return walk(l)+[m.read(root+28,'<ii')]+walk(r)
 assert walk(m.read(party+32,'<Q')[0])==[(2,100),(3,110)]
 m.call(0x599440,result+0x148,party);b,e,c=m.read(result+0x148,'<QQQ');assert e-b==48 and m.read(b,'<Qiiii')==(77,96,3,17,120)
 assert walk(m.read(b+32,'<Q')[0])==[(2,100),(3,110)]
 return {'native_sha256':NATIVE_SHA,'original_character_setters':['0x28680'],
  'original_stat_recalculation':['0x2306cc','0x2307b4','0x230a60'],'level':2,'exp':17,
  'original_reward_parser':'0x5b549c','original_resource_consumer':'0x409d80',
  'items_and_equipment_constructed':True,'character_metadata_and_skills_preserved':True,
  'original_zero_col_setter':'0x1d670c','original_chest_append':'0x599080','original_party_copy':'0x599440',
  'original_strengthen_consumer':'0x406d40','strengthen_col_not_debited_twice':True,'strengthen_absolute_materials_verified':True,
  'original_tutorial_strengthen_request':'0x4074d8','original_tutorial_strengthen_callback':'0x11b93e0',
  'original_sale_pricing':'0x56cad0','original_sale_consumer':'0x42a12c','original_sale_request_verified':True,
  'original_level_up_tree_insert':'0x360c00','original_party_record_bytes':48,'level_up_entries':[[2,100],[3,110]],
  'formation_2_preserved':True,'account_or_phone_accessed':False}
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('ipa',type=Path);p.add_argument('--out',type=Path,required=True);p.add_argument('--evolution-only',action='store_true');a=p.parse_args()
 result=(verify_evolution if a.evolution_only else verify)(a.binary,a.snapshot,a.ipa);a.out.write_text(json.dumps(result,indent=2)+'\n');print(json.dumps(result))
