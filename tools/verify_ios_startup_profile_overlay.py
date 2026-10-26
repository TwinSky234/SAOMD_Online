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
    writes=[]
    def hook(u,address,size,_):
        if address==m.base+0xbbb428:u.reg_write(UC_ARM64_REG_X0,preferences)
        elif address==m.base+0xbbb088:
            assert u.reg_read(UC_ARM64_REG_X0)==preferences
            writes.append(u.reg_read(UC_ARM64_REG_X2))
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
    return dict(native_sha256=NATIVE_SHA,decoder='0x4bdf58',before=before,after=after,
        preserved_owner=77,preserved_guild_id=str(0x123456789abcdef),preserved_selected_formation=2,
        original_preference_write_values=writes,all_GameApi_vector_and_identity_bytes_unchanged=True,
        modeled=sorted(m.modeled),actual_preferences_or_account_writes=False,actual_network=False,physical_device_test=False)


if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
    result=json.dumps(check(a.binary,a.snapshot),indent=2)+'\n'
    if a.out:a.out.write_text(result)
    print(result)
