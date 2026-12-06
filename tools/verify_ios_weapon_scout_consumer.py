"""Original build609 weapon draw routing and preservation, on synthetic memory.

With --ipa the original equipment constructor, master lookups and stat refresh
execute on pinned masters. Without it these domain calls are explicitly modeled.
UI event dispatch remains modeled. No server pool or physical draw is claimed.
"""
import argparse,json,hashlib,zipfile,gc
from pathlib import Path
from unicorn import UC_HOOK_CODE,UC_HOOK_MEM_WRITE
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine,NATIVE_SHA

def verify(binary,snapshot,ipa=None,master_id=1100022,rarity=2,count=1,lottery_type=1):
 assert count in (1,11)
 assert lottery_type in (1,5) and (lottery_type!=5 or count==1)
 if ipa:
  with zipfile.ZipFile(ipa)as z:
   for name,pin in {'equipment':'749cbd7d70ebc7ef56fe14c96f72568172d4b809cd09448dbe1a1dba066c7feb','equipment_max_level_rarity':'14ec5ee27e34a2c8c9c0133d6135da1fa47c2e47a9ff24218cb0f8e3d5aaece2'}.items():
    assert hashlib.sha256(z.read('Payload/QAGL.app/en/data/'+name+'.bin')).hexdigest()==pin
 m=Machine(binary,snapshot,ipa);u=m.u;api=m.api
 functor,result,item,lottery,lotteries=m.heap+0x3000,m.heap+0x4000,m.heap+0x4100,m.heap+0x5000,m.heap+0x5200
 response,ok,message=m.heap+0x5300,m.heap+0x5400,m.heap+0x5500
 gear=m.allocate(0x1b0);u.mem_write(gear,bytes([0x35])*0x1b0);m.put(gear+8,'<II',41,80);m.put(gear+16,'<I',90001)
 gear_before=bytes(u.mem_read(gear,0x1b0));registry=m.allocate(8);m.put(registry,'<Q',gear)
 m.put(api+0x188,'<QQQ',registry,registry+8,registry+8)
 character=m.allocate(0x830);u.mem_write(character,bytes([0x27])*0x830);character_before=bytes(u.mem_read(character,0x830))
 roster=m.allocate(8);m.put(roster,'<Q',character);m.put(api+0xe0,'<QQQ',roster,roster+8,roster+8)
 m.put(api+0x80,'<Q',123456789);m.put(api+0x340,'<QQQ',lotteries,lotteries+8,lotteries+8);m.put(lotteries,'<Q',lottery);m.put(lottery+0x30,'<II',555101,lottery_type)
 m.put(functor+8,'<Q',api);m.put(functor+0x10,'<III',lottery_type,555101,1 if count==1 else 2)
 m.put(result,'<QQQ',item,item+88*count,item+88*count);m.put(result+32,'<i',75)
 for i in range(count):
  m.put(item+88*i,'<8i',master_id,96+i,0,2,1,1,rarity,0);m.put(item+88*i+32,'<BB',int(i==0),0)
 m.put(response,'<i',200);m.put(ok,'<B',1)
 before=bytes(u.mem_read(api,0x700));writes=[];events=[];stats=[];modeled=set()
 def write(machine,access,address,size,value,_):
  if api<=address<api+0x700:writes.append((address-api,size))
 def hook(machine,address,size,_):
  off=address-m.base;x0,x1,x2=[machine.reg_read(r) for r in [UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2]]
  if off==0x6f8700 and not ipa:machine.mem_write(x0,bytes(0x190));modeled.add('equipment_protected_stats_constructor')
  elif off==0xca94 and not ipa:machine.reg_write(UC_ARM64_REG_X0,m.heap+0x2800);modeled.add('equipment_master_lookup')
  elif off==0x6d9c28:
   stats.append(x0)
   if ipa:return
   modeled.add('equipment_stats_refresh')
  elif off==0x3fc8c8:machine.mem_write(x0,bytes(24));modeled.add('event_string_constructor')
  elif off==0x4026a4:assert x2==result;events.append('original_result_event');modeled.add('result_event_dispatch')
  elif off==0xd3f8:modeled.add('wallet_changed_event')
  else:return
  m.finish_host()
 u.hook_add(UC_HOOK_MEM_WRITE,write);u.hook_add(UC_HOOK_CODE,hook);u.reg_write(UC_ARM64_REG_X4,message)
 m.call(0x434230,functor,result,ok,response)
 start,end,capacity=m.read(api+0x188,'<QQQ');assert end-start==8*(count+1) and capacity>=end
 pointers=m.read(start,'<'+'Q'*(count+1));assert pointers[0]==gear and len(set(pointers))==count+1
 for i,new in enumerate(pointers[1:]):
  assert m.read(new+8,'<III')==(96+i,1,master_id) and m.read(new+0x1a8,'<B')==(0,)
 assert stats==[p for new in pointers[1:] for p in (new,new)] and events==['original_result_event']
 assert bytes(u.mem_read(gear,0x1b0))==gear_before and bytes(u.mem_read(character,0x830))==character_before
 assert m.read(api+0x620,'<i')==(75,)
 allowed=set(range(0x188,0x1a0))|set(range(0x620,0x628))
 for offset,n in writes:assert set(range(offset,offset+n))<=allowed,(hex(offset),n)
 after=bytes(u.mem_read(api,0x700));assert all(a==b for i,(a,b) in enumerate(zip(before,after)) if i not in allowed)
 return {'native_sha256':NATIVE_SHA,'consumer':'0x434230','lottery_type':lottery_type,'synthetic_catalogue_id':555101,'count':count,'equipment_native_ids':list(range(96,96+count)),'equipment_master_id':master_id,'original_level':1,'wallet':75,'existing_equipment_and_characters_unchanged':True,'result_event_count':len(events),'modeled':sorted(modeled|m.modeled),'equipment_constructor_and_stats_executed':bool(ipa),'original_masters_loaded':list(m.loaded.values()),'server_pool_available':False,'physical_device_verified':False}

def verify_pool(binary,snapshot,ipa,pool):
 if not ipa:raise ValueError('Pool verification requires original IPA masters')
 data=json.loads(pool.read_text(encoding='utf8'))
 assert data['id']=='archived-start-dash-weapons-v1'
 assert data['ruleStatus']=='archived-reconstruction-not-verified-official-server'
 rows=[];seen=set()
 for group in data['groups']:
  for weapon in group['weapons']:
   id=weapon['equipmentId'];assert id not in seen and weapon['rarity']==group['rarity'];seen.add(id)
   r=verify(binary,snapshot,ipa,id,weapon['rarity'])
   rows.append({k:r[k] for k in ['equipment_master_id','original_level','existing_equipment_and_characters_unchanged','equipment_constructor_and_stats_executed','result_event_count']})
   gc.collect()
 assert len(rows)==63
 return {'scope':'synthetic-original-CPU-not-physical-device','weapons':rows,'real_account_used':False,'network':False}

if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--ipa',type=Path);p.add_argument('--pool',type=Path);p.add_argument('--count',type=int,choices=(1,11),default=1);p.add_argument('--lottery-type',type=int,choices=(1,5),default=1);p.add_argument('--out',type=Path,required=True);a=p.parse_args()
 if a.pool and a.lottery_type!=1:p.error('Archived paid pool is not an original tutorial pool')
 r=verify_pool(a.binary,a.snapshot,a.ipa,a.pool)if a.pool else verify(a.binary,a.snapshot,a.ipa,count=a.count,lottery_type=a.lottery_type)
 a.out.write_text(json.dumps(r,indent=2)+'\n');print('PASS: original weapon Scout routing preserves existing roster/gear; masters checked:',len(r['weapons'])if a.pool else 1,'instances per draw:',1 if a.pool else a.count)
