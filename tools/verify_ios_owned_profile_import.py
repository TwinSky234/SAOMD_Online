"""Probe the ORIGINAL full-profile parser using an isolated owned-only fixture.

No app/ledger/backend is used. Unlike the user-info overlay this executes the
original character and formation payload path; it is not runtime activation.
"""
import argparse,json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine,NATIVE_SHA
from verify_ios_coop_host_party import native_map,NativeUnsignedInteger as U32


def check(binary,snapshot,ipa,master=35001,selected=2):
    m=Machine(binary,snapshot,ipa)
    m.put(m.base+0x1090768,'<Q',m.heap+0x9000);m.put(m.heap+0x9000,'<Q',0x13579bdf2468ace0)
    preferences,table,closure,functor,vtable,response=[m.heap+n for n in (0xa000,0xb000,0xc000,0xc100,0xc200,0xc300)]
    m.put(preferences,'<Q',table);m.put(table+0x38,'<Q',m.base+0xbbb088);m.put(table+0x30,'<Q',m.stack+0x400);m.put(table+0x60,'<Q',m.stack+0x500)
    m.put(closure+0x28,'<Q',functor);m.put(closure+0x30,'<Q',123456789);m.put(functor,'<Q',vtable)
    trap=m.stack+0x300;m.put(vtable+48,'<Q',trap);m.put(response,'<i',0)
    writes=[];callbacks=[];keys=[];events=[]
    m.put(m.api+0x80,'<Q',1)
    m.put(functor+8,'<Q',m.api)
    def hook(u,address,size,_):
        if address in (m.stack+0x400,m.stack+0x500):m.modeled.add('function_lock_preference_boundary')
        elif address==m.base+0x3fc8c8:
            source=u.reg_read(UC_ARM64_REG_X1);m.string(u.reg_read(UC_ARM64_REG_X0),bytes(u.mem_read(source,256)).split(b'\0')[0])
        elif address==m.base+0x89150:m.modeled.add('progress_end_boundary')
        elif address==m.base+0xbbb428:u.reg_write(UC_ARM64_REG_X0,preferences)
        elif address==m.base+0xbbb088:writes.append(u.reg_read(UC_ARM64_REG_X2))
        elif address==m.base+0x2f7f4:
            keys.append(m.string_bytes(u.reg_read(UC_ARM64_REG_X1)).decode());return
        elif address==trap:
            data=u.reg_read(UC_ARM64_REG_X1);user=m.read(data,'<Q')[0]
            row=dict(incoming_user=user,ok=bool(m.read(u.reg_read(UC_ARM64_REG_X2),'<B')[0]),owner=m.read(user,'<Q')[0],selected=m.read(user+0x90,'<I')[0],vectors=[])
            for offset in range(8,0xb0,24):
                first,last,cap=m.read(data+offset,'<QQQ');row['vectors'].append(dict(offset=hex(offset),bytes=last-first,capacity=cap-first,objects=[m.read(p,'<Q')[0]for p in range(first,last,8)]))
            row['parties']=[dict(id=m.read(p,'<I')[0],owner=m.read(p+8,'<Q')[0],members=m.read(p+0x10,'<III'),assists=m.read(p+0x1c,'<III'))for p in row['vectors'][1]['objects']]
            callbacks.append(row)
            if len(callbacks)==3:
                # Rejected third payload: original parser still releases its
                # vector buffers. Keep only copied object addresses for the
                # isolated destructor proof after parser return.
                m.finish_host();return
            if len(callbacks)==1:
                assert m.read(m.api+0x80,'<Q')[0]==1 and m.read(m.api+0x60,'<Q')[0]==0
                for offset in (0xc8,0xe0,0xf8,0x110,0x188,0x1a8):assert m.read(m.api+offset,'<QQQ')==(0,0,0)
                assert row['owner']==123456789 and row['selected']==selected
                m.put(m.api+0x80,'<Q',123456789)
            else:assert m.read(m.api+0x80,'<Q')[0]==123456789
            u.reg_write(UC_ARM64_REG_PC,m.base+0x426350);return
        elif address==m.base+0x3fe04c:
            assert u.reg_read(UC_ARM64_REG_X30)==m.base+0x426544
            assert u.reg_read(UC_ARM64_REG_X0)==m.api and u.reg_read(UC_ARM64_REG_X3)==1
            adopted=m.read(m.api+0x60,'<Q')[0]
            assert m.read(adopted,'<Q')[0]==123456789 and m.read(adopted+0x90,'<I')[0]==selected
            begin,end,_=m.read(m.api+0xe0,'<QQQ');assert end-begin==8
            assert m.read(m.read(begin,'<Q')[0]+0x68,'<Q')[0]==123456789
            if len(callbacks)==2:assert callbacks[-1]['incoming_user'] in m.frees
            events.append('original_full_profile_consumer_success')
        else:return
        m.finish_host()
    m.u.hook_add(UC_HOOK_CODE,hook)
    root=dict(user=dict(info=dict(id=U32(123456789),name='Fresh Hero',rank=1,current_party_id=selected),data={}),
        title=[],party=[dict(party_id=U32(selected),info=[dict(slot_id=i,character_id=1 if i==1 else 0,assist_character_id=0)for i in range(1,4)])],extra_party=[],equipment=[],character=[dict(id=U32(1),user_id=U32(123456789),master_character_id=U32(master),level=1)],item=[],function_lock=[])
    if master==11001:
        # Production NativeJSON emits signed-int tags for these positive values.
        root['user']['info']['id']=123456789
        root['party'][0]['party_id']=selected
        root['character'][0].update(id=1,user_id=123456789,master_character_id=master)
    value=native_map(m,root)
    try:
        m.call(0x5a5d14,closure,0,value,response)
        first_user=m.read(m.api+0x60,'<Q')[0]
        first_character=callbacks[0]['vectors'][3]['objects'][0]
        m.call(0x5a5d14,closure,0,value,response)
    except Exception:
        print('Last original map keys:',keys[-18:]);raise
    assert len(callbacks)==2 and all(row['ok'] for row in callbacks)
    assert events==['original_full_profile_consumer_success']*2
    assert m.read(m.api+0x60,'<Q')[0]==first_user
    assert callbacks[1]['incoming_user'] in m.frees and first_user not in m.frees
    assert first_character in m.frees
    user=m.read(m.api+0x60,'<Q')[0]
    assert m.read(user,'<Q')[0]==123456789 and m.read(user+0x90,'<I')[0]==selected
    begin,end,cap=m.read(m.api+0xf8,'<QQQ')
    assert end-begin==8 and cap>=end
    party=m.read(begin,'<Q')[0]
    assert m.read(party,'<I')[0]==selected and m.read(party+8,'<Q')[0]==0
    assert m.read(party+0x10,'<IIIIII')==(1,0,0,0,0,0)
    begin,end,cap=m.read(m.api+0xe0,'<QQQ')
    assert end-begin==8 and cap>=end
    character=m.read(begin,'<Q')[0]
    assert m.read(character+0x10,'<I')[0]==1 and m.read(character+0x68,'<Q')[0]==123456789
    assert m.call(0x900c,character+0x18)==master and m.call(0xcc74,character+0x70)==1
    assert len(writes)>=6 and all(value==selected for value in writes)
    api_before=bytes(m.u.mem_read(m.api,0xc00))
    m.call(0x5a5d14,closure,0,value,response)
    rejected=callbacks[2]
    assert bytes(m.u.mem_read(m.api,0xc00))==api_before
    rejected_user=rejected['incoming_user']
    rejected_party=rejected['vectors'][1]['objects'][0]
    rejected_character=rejected['vectors'][3]['objects'][0]
    assert all(p not in m.frees for p in (rejected_user,rejected_party,rejected_character))
    scratch=m.allocate(0xba0)
    buffers=[]
    for source,destination in ((1,0xf8),(2,0x110),(4,0x188),(5,0xc8)):
        objects=rejected['vectors'][source]['objects']
        if objects:
            buffer=m.allocate(len(objects)*8);buffers.append(buffer)
            for i,object in enumerate(objects):m.put(buffer+i*8,'<Q',object)
            m.put(scratch+destination,'<QQQ',buffer,buffer+len(objects)*8,buffer+len(objects)*8)
    for cleanup in (0x400d04,0x400988,0x400c9c):m.call(cleanup,scratch)
    for section in (0,3):
        for object in rejected['vectors'][section]['objects']:
            table=m.read(object,'<Q')[0];destroy=m.read(table+8,'<Q')[0]
            m.call(destroy-m.base,object)
    m.call(0x41fee0,rejected_user);m.call(0xdaf3d0,rejected_user)
    assert all(p in m.frees for p in (rejected_user,rejected_party,rejected_character))
    assert all(p not in m.frees for p in buffers)
    assert bytes(m.u.mem_read(m.api,0xc00))==api_before
    assert first_user not in m.frees and character not in m.frees and party not in m.frees
    return dict(native_sha256=NATIVE_SHA,original_parser='0x5a5d14',original_consumer='0x426350',first_empty_API_uid_bound_from=1,first_empty_API_uid_bound_to=123456789,existing_profile_uid_rewritten=False,
        full_payload_bytes=176,character_vector_offset='0x50',equipment_vector_offset='0x68',
        original_profile_refreshes=2,original_success_events=len(events),native_uid=123456789,
        profile_event_after_owned_adoption_verified=True,profile_event_caller='0x426544',profile_event_success_argument=3,
        selected_formation=selected,party_owner_field_zero=True,members=[1,0,0],assists=[0,0,0],
        roster=[dict(id=1,master=master,level=1,owner=123456789)],
        existing_user_retained=True,incoming_refresh_user_destroyed=True,old_character_destroyed=True,
        rejected_payload_pointees_destroyed=True,rejected_cleanup_live_api_unchanged=True,
        rejected_cleanup_borrowed_buffers_not_freed=True,
        preference_writes=writes,modeled=sorted(m.modeled),master_files=list(m.loaded.values()),
        actual_account_or_formation_access=False,actual_runtime_activated=False,physical_device_test=False)



if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('ipa',type=Path);p.add_argument('--out',type=Path);p.add_argument('--fresh-starter',action='store_true');a=p.parse_args()
    result=json.dumps(check(a.binary,a.snapshot,a.ipa,11001 if a.fresh_starter else 35001,1 if a.fresh_starter else 2),indent=2)+'\n'
    if a.out:a.out.write_text(result)
    print(result)
