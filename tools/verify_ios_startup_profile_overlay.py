"""Execute the original UserInfo decoder with only authenticated profile fields.

Proves omitted fields keep their native values, including formation2 and guild
IDs beyond JSON's safe integer range. Preferences writes are observed in memory;
no account, app preference, server, player save or wallet is changed.
"""
import argparse
import json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine,NATIVE_SHA
from verify_ios_coop_host_party import native_map


def check(binary,snapshot):
    m=Machine(binary,snapshot,None)
    user,preferences,table=m.heap+0xa000,m.heap+0xb000,m.heap+0xc000
    m.put(preferences,'<Q',table);m.put(table+0x38,'<Q',m.base+0xbbb088)
    writes=[];events=[]
    def hook(u,address,size,_):
        if address==m.base+0xbbb428:u.reg_write(UC_ARM64_REG_X0,preferences)
        elif address==m.base+0xbbb088:
            assert u.reg_read(UC_ARM64_REG_X0)==preferences
            writes.append(u.reg_read(UC_ARM64_REG_X2))
        elif address==m.base+0x3fc8c8:
            source=u.reg_read(UC_ARM64_REG_X1)
            m.string(u.reg_read(UC_ARM64_REG_X0),bytes(u.mem_read(source,256)).split(b'\0')[0])
        elif address==m.base+0x4026a4:
            events.append(dict(name=m.string_bytes(u.reg_read(UC_ARM64_REG_X1)).decode(),success=bool(u.reg_read(UC_ARM64_REG_X3))))
        else:return
        m.modeled.add('observe_preferences_without_IO');m.finish_host()
    m.u.hook_add(UC_HOOK_CODE,hook)
    m.call(0x2ad7c,user,77)
    m.call(0x4bdf58,user,m.map(m.lookup(m.snapshot['map'],'user_info_hydration')))
    m.put(user+0x128,'<Q',0x123456789abcdef)
    m.put(m.api+0x60,'<Q',user);m.put(m.api+0x80,'<Q',77)
    api_before=bytes(m.u.mem_read(m.api,0x700))
    fields=dict(rank_point=(0x38,True),rank=(0x60,False),max_following_count=(0x64,False),party_capacity=(0x68,True),
        current_party_id=(0x90,False),gold=(0xc0,True),max_equipment_count=(0x98,True),level_rank_point=(0xe8,False),
        necessary_rank_point=(0xec,False),bond_point=(0xf0,True),main_title_id=(0x118,False),sub_title_id=(0x11c,False),
        max_follower_count=(0x120,False),dungeon_challenge_point=(0x130,True))
    def read():return {name:m.call(0xcc74,user+offset)if protected else m.read(user+offset,'<i')[0] for name,(offset,protected)in fields.items()}
    before=read();comment=m.string_bytes(user+0x20)
    m.call(0x4bdf58,user,native_map(m,dict(name='Registered Hero',rank=4,rank_point=678)))
    after=read();expected=dict(before,rank=4,rank_point=678)
    assert after==expected
    assert m.string_bytes(user+8)==b'Registered Hero' and m.string_bytes(user+0x20)==comment
    assert m.read(user,'<Q')[0]==77 and m.read(user+0x128,'<Q')[0]==0x123456789abcdef
    assert writes==[2,2] and before['current_party_id']==after['current_party_id']==2
    assert bytes(m.u.mem_read(m.api,0x700))==api_before
    # The verified UserAllData& / bool / string& failure ABI must emit a real
    # error without dereferencing an absent payload or clearing existing data.
    functor,args,error_text=m.heap+0xd000,m.heap+0xd100,m.heap+0xd200
    m.put(functor,'<QQ',m.base+0x11b8668,m.api);m.put(args,'<B',0);m.string(error_text,b'')
    assert m.rva_read(0x11b8668+48,'<Q')[0]==m.base+0x426350
    m.call(0x426350,functor,m.heap+0xd300,args,error_text)
    assert len(events)==1 and events[0]['success'] is False
    assert bytes(m.u.mem_read(m.api,0x700))==api_before and writes==[2,2]
    # Reproduce the missing protected constructor value, then execute the exact
    # original decoder overlay used by Test12. Selected formation and all other
    # protected/native fields must survive this zero-only compatibility repair.
    m.call(0x28680,user+0x68,0)
    zero=read();assert zero['party_capacity']==0
    m.call(0x4bdf58,user,native_map(m,dict(party_capacity=100)))
    repaired=read();assert repaired==dict(zero,party_capacity=100)
    assert m.string_bytes(user+8)==b'Registered Hero' and m.string_bytes(user+0x20)==comment
    assert bytes(m.u.mem_read(m.api,0x700))==api_before and writes==[2,2,2]
    # Established players can save or clear their comment without altering
    # the selected formation, guild, rank, or any other user data.
    for value in ('Town profile comment',''):
        m.call(0x4bdf58,user,native_map(m,dict(comment=value)))
        assert m.string_bytes(user+0x20)==value.encode()
        assert read()==repaired and m.string_bytes(user+8)==b'Registered Hero'
        assert m.read(user+0x128,'<Q')[0]==0x123456789abcdef
        assert bytes(m.u.mem_read(m.api,0x700))==api_before
    return dict(native_sha256=NATIVE_SHA,decoder='0x4bdf58',before=before,after=after,
        capacity_repair=repaired,capacity_repair_preserved_other_fields=True,preserved_owner=77,preserved_guild_id=str(0x123456789abcdef),preserved_selected_formation=2,
        original_preference_write_values=writes,all_GameApi_vector_and_identity_bytes_unchanged=True,profile_comment_edit_and_clear_verified=True,
        original_profile_failure_events=events,failure_callback_preserved_all_GameApi_fields=True,
        modeled=sorted(m.modeled),actual_preferences_or_account_writes=False,actual_network=False,physical_device_test=False)


if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
    result=json.dumps(check(a.binary,a.snapshot),indent=2)+'\n'
    if a.out:a.out.write_text(result)
    print(result)
