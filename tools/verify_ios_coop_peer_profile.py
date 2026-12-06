"""Run original peer profile parser against real character masters, no saves/IO.

Observe the original UserInfo decoder's preference side effect before enabling
peer loading. Synthetic preferences replace IO, not the original game decoder.
"""
import argparse,json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine,NATIVE_SHA
from verify_ios_coop_host_party import native_map,NativeUnsignedInteger as U32


def check(binary,snapshot,ipa):
    m=Machine(binary,snapshot,ipa)
    m.put(m.base+0x1090768,'<Q',m.heap+0x9000);m.put(m.heap+0x9000,'<Q',0x13579bdf2468ace0)
    preferences,table=m.heap+0xa000,m.heap+0xb000
    m.put(preferences,'<Q',table);m.put(table+0x38,'<Q',m.base+0xbbb088)
    clock=m.heap+0xd000;m.put(clock+8,'<Q',1);m.put(clock+0x18,'<Q',123)
    writes=[];callbacks=[];trap=m.stack+0x300
    def hook(u,address,size,_):
        if address==m.base+0xbbb428:u.reg_write(UC_ARM64_REG_X0,preferences)
        elif address==m.base+0xbbb088:writes.append(u.reg_read(UC_ARM64_REG_X2))
        elif address==m.base+0x506248:
            u.reg_write(UC_ARM64_REG_X0,clock);m.modeled.add('synthetic_clock_singleton')
        elif address==trap:
            vector=m.read(u.reg_read(UC_ARM64_REG_X1),'<Q')[0]
            begin,end,_=m.read(vector,'<QQQ')
            callbacks.append(dict(profiles=[m.read(p,'<Q')[0] for p in range(begin,end,8)],success=bool(m.read(u.reg_read(UC_ARM64_REG_X2),'<B')[0])))
        else:return
        m.modeled.add('observe_native_peer_callback_or_preferences_without_IO');m.finish_host()
    m.u.hook_add(UC_HOOK_CODE,hook)
    local=m.heap+0xe000;m.call(0x2ad7c,local,123456789)
    m.call(0x4bdf58,local,m.map(m.lookup(m.snapshot['map'],'user_info_hydration')))
    m.put(m.api+0x60,'<Q',local);m.put(m.api+0x80,'<Q',123456789)
    assert m.read(local+0x90,'<I')[0]==2
    api_before=bytes(m.u.mem_read(m.api,0x700));user_before=bytes(m.u.mem_read(local,0x158))
    def character(id,master,level):return dict(id=U32(id),user_id=U32(987654321),master_character_id=U32(master),level=U32(level))
    row=dict(info=dict(id=U32(987654321),name="Test Adventurer"),character=character(3,11001,70),equipment=[],sub_character=[
        dict(slot_id=2,character=character(2,25002,100),equipment=[]),dict(slot_id=3,character=character(1,35001,90),equipment=[])])
    closure,functor,vtable,response=m.heap+0xc000,m.heap+0xc100,m.heap+0xc200,m.heap+0xc300
    m.put(response,'<i',0)
    m.put(closure+0x28,'<Q',functor);m.put(functor,'<Q',vtable);m.put(vtable+48,'<Q',trap)
    def inspect(p):
        def character(p):
            assert p
            return dict(id=m.read(p+0x10,'<I')[0],master=m.call(0x900c,p+0x18),level=m.call(0xcc74,p+0x70),owner=m.read(p+0x68,'<Q')[0])
        def tree(node):
            if not node:return {}
            left,right=m.read(node,'<QQ');return tree(left)|{m.read(node+0x20,'<I')[0]:character(m.read(node+0x28,'<Q')[0])}|tree(right)
        user=m.read(p,'<Q')[0]
        leader=m.read(p+8,'<Q')[0]
        return dict(owner=m.read(user,'<Q')[0],name=m.string_bytes(user+8).decode('utf8'),leader=character(leader) if leader else None,
            backups=tree(m.read(p+0x50,'<Q')[0]),render_backups=bool(m.read(p+0xa8,'<B')[0]))
    results=[]
    for selected,flag in [(None,1),(2,1),(2,0)]:
        if selected is not None:row['info']['current_party_id']=U32(selected)
        m.put(closure+0x30,'<BB',flag,0)
        m.call(0x5b329c,closure,0,native_map(m,dict(profile=[row])),response)
        assert callbacks[-1]['success'] and len(callbacks[-1]['profiles'])==1
        result=inspect(callbacks[-1]['profiles'][0]);results.append(result)
        assert result['owner']==987654321 and result['leader']==dict(id=3,master=11001,level=70,owner=987654321)
        assert result['name']=='Test Adventurer'
        assert result['backups']=={2:dict(id=2,master=25002,level=100,owner=987654321),3:dict(id=1,master=35001,level=90,owner=987654321)}
        assert result['render_backups']==bool(flag)
        assert bytes(m.u.mem_read(m.api,0x700))==api_before and bytes(m.u.mem_read(local,0x158))==user_before
    castle_row=dict(info=dict(id=U32(123456789),name='Castle host',current_party_id=U32(2)),
        character={},equipment=[],sub_character=[])
    m.put(closure+0x30,'<BB',1,0)
    m.call(0x5b329c,closure,0,native_map(m,dict(profile=[castle_row,row])),response)
    assert callbacks[-1]['success'] and len(callbacks[-1]['profiles'])==2
    castle,peer=map(inspect,callbacks[-1]['profiles'])
    assert castle['owner']==123456789 and castle['name']=='Castle host'
    assert castle['leader'] is None and castle['backups']=={}
    assert peer['owner']==987654321 and peer['leader']['master']==11001
    assert bytes(m.u.mem_read(m.api,0x700))==api_before and bytes(m.u.mem_read(local,0x158))==user_before
    assert writes==[2,0,2,2,2,2],writes
    return dict(native_sha256=NATIVE_SHA,original_parser='0x5b329c',original_preference_write_values=writes,
        profiles=results,empty_castle_host=castle,unsafe_omitted_party_preference=0,preserving_incoming_party_preference=2,
        original_request_flag_controls_backup_rendering=True,local_UserInfo_and_GameApi_unchanged=True,
        actual_preferences_or_account_writes=False,modeled=sorted(m.modeled),physical_device_test=False,actual_network=False)


if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('ipa',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
    result=json.dumps(check(a.binary,a.snapshot,a.ipa),indent=2)+'\n'
    if a.out:a.out.write_text(result)
    print(result)
