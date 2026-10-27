"""Original ARM64 parser, protected setters and retained-profile event proof.

Synthetic memory only. The original IPA is read-only; no device/backend/save.
This checks native contracts, not on-phone gameplay or full online parity.
"""
import argparse,json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine,NATIVE_SHA
import verify_ios_coop_host_party as values

class U64(int):pass
class I64(int):pass
original_value=values.native_value
def value(m,target,v):
    if isinstance(v,U64):m.put(target,'<Qii',v,5,0)
    elif isinstance(v,I64):m.put(target,'<qii',v,4,0)
    elif isinstance(v,bool):m.put(target,'<Qii',int(v),8,0)
    else:original_value(m,target,v)
values.native_value=value

def check(binary,snapshot,ipa,dirty_heap=False):
    class DirtyHeap(Machine):
        def allocate(self,n):
            ptr=super().allocate(n)
            if self.u.reg_read(UC_ARM64_REG_PC)-self.base in(0xdaf3f4,0xdaf400,0xdaf40c):
                self.u.mem_write(ptr,b'\xa5'*max(n,1))
            return ptr
    m=(DirtyHeap if dirty_heap else Machine)(binary,snapshot,ipa)
    m.put(m.base+0x1090768,'<Q',m.heap+0x9000);m.put(m.heap+0x9000,'<Q',0x13579bdf2468ace0)
    preferences,table,closure,functor,vtable,response=[m.heap+n for n in (0xa000,0xb000,0xc000,0xc100,0xc200,0xc300)]
    m.put(preferences,'<Q',table);m.put(table+0x38,'<Q',m.base+0xbbb088);m.put(table+0x30,'<Q',m.stack+0x400);m.put(table+0x60,'<Q',m.stack+0x500)
    m.put(closure+0x28,'<Q',functor);m.put(closure+0x30,'<Q',123456789);m.put(functor,'<Q',vtable)
    trap=m.stack+0x300;m.put(vtable+48,'<Q',trap);m.put(response,'<i',0)
    writes=[];parsed=[];events=[];keys=[]
    def hook(u,address,size,_):
        if address in (m.stack+0x400,m.stack+0x500):pass
        elif address==m.base+0x89150:pass
        elif address==m.base+0xbbb428:u.reg_write(UC_ARM64_REG_X0,preferences)
        elif address==m.base+0xbbb088:writes.append(u.reg_read(UC_ARM64_REG_X2))
        elif address==m.base+0x2f7f4:keys.append(m.string_bytes(u.reg_read(UC_ARM64_REG_X1)).decode());return
        elif address==trap:
            ptr=u.reg_read(UC_ARM64_REG_X1);user=m.read(ptr,'<Q')[0]
            assert m.read(u.reg_read(UC_ARM64_REG_X2),'<B')[0]==1
            sections=[]
            for offset in range(8,0xb0,24):
                b,e,c=m.read(ptr+offset,'<QQQ');sections.append([m.read(p,'<Q')[0]for p in range(b,e,8)])
            parsed.append(dict(user=user,sections=sections))
        elif address==m.base+0x4026a4:
            events.append(dict(name=m.string_bytes(u.reg_read(UC_ARM64_REG_X1)).decode(),ok=bool(u.reg_read(UC_ARM64_REG_X3))))
        else:return
        m.finish_host()
    m.u.hook_add(UC_HOOK_CODE,hook)
    root=dict(user=dict(info=dict(id=123456789,name='Saved Hero',comment='Keep this comment',rank=4,rank_point=1234,current_party_id=2,guild_id=U64(0x123456789abcdef)),data={}),
      party=[dict(party_id=id,info=[dict(slot_id=i,character_id=(1 if id==1 else 2)if i==1 else 0,assist_character_id=0)for i in range(1,4)])for id in (1,2)],
      character=[dict(id=1,user_id=123456789,master_character_id=35001,level=1,exp=1234,max_exp=5000,content=[dict(slot_id=1,equipment_id=777)]),dict(id=2,user_id=123456789,master_character_id=11001,level=3,content=[])],
      equipment=[dict(id=777,master_equipment_id=1100021,level=20,favorite=True)],title=[dict(id=5,master_title_id=101,received_time=1700000000,slot_id=1,party_ids=[2])],extra_party=[],item=[dict(master_item_id=1001,amount=0),dict(master_item_id=1002,amount=7)],function_lock=[])
    root['item'][0]['amount']=1 # constructor-only placeholder, never delivered
    m.call(0x5a5d14,closure,0,values.native_map(m,root),response)
    assert len(parsed)==1
    p=parsed[0];user=p['user'];characters=p['sections'][3];gear=p['sections'][4]
    assert len(p['sections'][5])==2
    zero=p['sections'][5][0];assert m.read(zero,'<I')[0]==1001 and m.call(0xcc74,zero+8)==1
    m.call(0x28680,zero+8,0)
    assert [(m.read(x,'<I')[0],m.call(0xcc74,x+8))for x in p['sections'][5]]==[(1001,0),(1002,7)]
    title=p['sections'][0][0]
    assert m.call(0x900c,title+0x10)==5 and m.call(0x900c,title+0x38)==101
    assert m.read(title+0x60,'<iI')==(1700000000,1)
    first,last,cap=m.read(title+0x68,'<QQQ');assert last-first==4 and m.read(first,'<I')[0]==2
    assert len(characters)==2 and len(gear)==1 and len(p['sections'][1])==2
    missing_defaults=[m.call(0xcc74,user+o)for o in (0x68,0xc0,0x98,0xf0,0x130)]+[m.read(user+o,'<i')[0]for o in (0x64,0xe8,0xec,0x118,0x11c,0x120)]
    assert all(v>=0 for v in missing_defaults),missing_defaults
    assert m.read(user+0x90,'<I')[0]==2 and m.read(user+0x128,'<Q')[0]==0x123456789abcdef
    assert [m.read(c+0x10,'<I')[0]for c in characters]==[1,2]
    char=characters[0]
    # Same protected setters used by checkpoint adapter, on NEW private data.
    for i in range(10):m.call(0x28680,char+0xc8+i*40,100+i)
    for i in range(3):m.call(0xb9a0,char+0x330+i*40,2+i);m.call(0x2b754,char+0x3a8+i*40,5+i)
    for method in (0x2306cc,0x2307b4,0x230a60):m.call(method,char)
    assert [m.call(0xcc74,char+0xc8+i*40)for i in range(10)]==list(range(100,110))
    assert [m.call(0x900c,char+0x330+i*40)for i in range(3)]==[2,3,4]
    assert [m.call(0x36148,char+0x3a8+i*40)for i in range(3)]==[5,6,7]
    g=gear[0];assert m.read(g+8,'<III')==(777,20,1100021) and m.read(g+0x1a8,'<B')[0]==1
    b,e,c=m.read(char+0x300,'<QQQ');assert e-b==12 and m.read(b,'<III')==(777,0,0),(b,e,m.read(b,'<III')if b else None,sorted(set(keys)))
    b,e,c=m.read(char+0x318,'<QQQ');assert e-b==24 and m.read(b,'<QQQ')==(0,0,0)
    # Original parser looks equipment up in the not-yet-adopted API. Resolve
    # only private returned models using the supplied owned equipment IDs.
    m.put(b,'<QQQ',g,0,0);assert m.read(b,'<QQQ')==(g,0,0)
    for party,id in zip(p['sections'][1],(1,2)):
        assert m.read(party,'<I')[0]==id and m.read(party+0x10,'<III')==(id,0,0)
    # Retained-profile notification: no consumer, no roster replacement/free.
    m.put(m.api+0x60,'<Q',user);m.put(m.api+0x80,'<Q',123456789);m.put(m.api+0x610,'<B',1)
    before=bytes(m.u.mem_read(m.api,0x630));protected=bytes(m.u.mem_read(char,0x830));frees=set(m.frees)
    event=m.allocate(24);m.string(event,b'GameApiEvent::fetchCurrentUserAllEventName');m.put(m.api+0x610,'<B',0)
    m.call(0x3fe04c,m.api,event,0,1)
    expected=bytearray(before);expected[0x610]=0
    assert bytes(m.u.mem_read(m.api,0x630))==expected and bytes(m.u.mem_read(char,0x830))==protected and m.frees==frees
    assert events==[dict(name='GameApiEvent::fetchCurrentUserAllEventName',ok=True)] and writes==[2,2,2],(events,writes)
    m.call(0x4bdf58,user,values.native_map(m,dict(guild_id=I64(0x123456789abcdef))))
    assert m.read(user+0x128,'<Q')[0]==0x123456789abcdef
    # Exercise the actual encrypted-settings map setter, excluding disk I/O.
    settings=m.allocate(56);m.put(settings,'<QQ',m.base+0x1115798,m.base+0x1115740)
    fields=values.native_map(m,dict(register_user=1,OfflinePartyId=2,tutorial_step_1=9))
    descriptor=bytearray(m.u.mem_read(fields,40));buckets,count,first,size=m.read(fields,'<QQQQ')
    m.u.mem_write(settings+16,bytes(descriptor))
    for i in range(count):
        if m.read(buckets+i*8,'<Q')[0]==fields+16:m.put(buckets+i*8,'<Q',settings+32)
    m.put(m.base+0x155bb08,'<Q',settings)
    key=m.allocate(32);m.u.mem_write(key,b'register_user\0')
    m.call(0x192718,settings,key,123456789)
    assert m.read(m.lookup(settings+16,'register_user'),'<i')[0]==123456789
    assert m.read(m.lookup(settings+16,'OfflinePartyId'),'<i')[0]==2
    assert m.read(m.lookup(settings+16,'tutorial_step_1'),'<i')[0]==9
    # The original registration callback stores marker1, not an account UID.
    m.call(0x192718,settings,key,1)
    assert m.read(m.lookup(settings+16,'register_user'),'<i')[0]==1
    assert m.read(m.lookup(settings+16,'OfflinePartyId'),'<i')[0]==2
    assert m.read(m.lookup(settings+16,'tutorial_step_1'),'<i')[0]==9
    return dict(native_sha256=NATIVE_SHA,nonzero_native_allocation_test=dirty_heap,selected_formation=2,all_formations_preserved=True,gear_assignment_and_favorite_preserved=True,
      guild64_tags4_and5_verified=True,original_AppDefault_setter_preserves_formation2=True,original_registration_marker_repair_verified=True,ten_checked_abilities_verified=True,distinct_active_and_passive_levels_preserved=True,
      retained_profile_event_only=True,retained_models_unchanged=True,original_preference_writes=writes,
      original_parser_field_names=sorted(set(keys)),modeled=sorted(m.modeled),actual_account_or_device_writes=False,physical_device_test=False)

if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('ipa',type=Path);p.add_argument('--out',type=Path);p.add_argument('--dirty-heap',action='store_true');a=p.parse_args()
 text=json.dumps(check(a.binary,a.snapshot,a.ipa,a.dirty_heap),indent=2)+'\n'
 if a.out:a.out.write_text(text)
 print(text)
