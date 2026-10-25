"""Verify original build609 UserInfo fields and selected-party side effect.

Original constructor, ValueMap decoder and protected accessors execute. The
preferences singleton/setter are modeled to observe the otherwise real write
to OfflinePartyId. No app preferences, account, network or save is accessed.
"""
import argparse,json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine,NATIVE_SHA

def check(binary,snapshot):
    m=Machine(binary,snapshot,None);obj,preferences,vtable=m.heap+0xa000,m.heap+0xb000,m.heap+0xc000
    m.put(preferences,'<Q',vtable);m.put(vtable+0x38,'<Q',m.base+0xbbb088);writes=[];strings=[]
    def cstring(p):
        out=bytearray()
        while len(out)<4096:
            byte=m.u.mem_read(p+len(out),1)[0]
            if not byte:return out.decode()
            out.append(byte)
        raise AssertionError('Unbounded original key')
    def hook(u,address,size,_):
        off=address-m.base
        if off==0x676ac4:strings.append(m.string_bytes(u.reg_read(UC_ARM64_REG_X1)).decode());return
        if off==0xbbb428:u.reg_write(UC_ARM64_REG_X0,preferences);m.modeled.add('preferences_singleton')
        elif off==0xbbb088:
            assert u.reg_read(UC_ARM64_REG_X0)==preferences
            writes.append(dict(key=cstring(u.reg_read(UC_ARM64_REG_X1)),value=u.reg_read(UC_ARM64_REG_X2)))
            m.modeled.add('observe_OfflinePartyId_setter_without_preferences_IO')
        else:return
        m.finish_host()
    m.u.hook_add(UC_HOOK_CODE,hook)
    m.u.mem_write(obj-16,b'G'*16);m.u.mem_write(obj+0x158,b'H'*16)
    m.call(0x2ad7c,obj,77);fields=m.map(m.lookup(m.snapshot['map'],'user_info_hydration'));m.call(0x4bdf58,obj,fields)
    offsets=dict(rank_point=(0x38,True),rank=(0x60,False),max_following_count=(0x64,False),party_capacity=(0x68,True),
        current_party_id=(0x90,False),gold=(0xc0,True),max_equipment_count=(0x98,True),level_rank_point=(0xe8,False),
        necessary_rank_point=(0xec,False),bond_point=(0xf0,True),main_title_id=(0x118,False),sub_title_id=(0x11c,False),
        max_follower_count=(0x120,False),dungeon_challenge_point=(0x130,True))
    expected=dict(rank_point=12345,rank=9,max_following_count=100,party_capacity=5,current_party_id=2,gold=54321,
        max_equipment_count=300,level_rank_point=1111,necessary_rank_point=2222,bond_point=33,main_title_id=101,sub_title_id=202,max_follower_count=300,dungeon_challenge_point=10)
    before=bytes(m.u.mem_read(obj,0x158))
    actual={key:m.call(0xcc74,obj+offset) if protected else m.read(obj+offset,'<i')[0] for key,(offset,protected) in offsets.items()}
    assert actual==expected and m.read(obj,'<Q')[0]==77 and m.read(obj+0x128,'<Q')[0]==0
    assert m.string_bytes(obj+8)==b'iPhone Hero' and m.string_bytes(obj+0x20)==b'Original saved comment on the iPhone'
    assert before==bytes(m.u.mem_read(obj,0x158)) # Getter readback does not write original fields.
    assert writes==[dict(key='OfflinePartyId',value=2)] and strings==['name','comment']
    assert {r['key'] for r in m.field_reads}==set(expected)|{'guild_id'}
    assert bytes(m.u.mem_read(obj-16,16))==b'G'*16 and bytes(m.u.mem_read(obj+0x158,16))==b'H'*16
    return dict(native_sha256=NATIVE_SHA,original_constructor='0x2ad7c',original_decoder='0x4bdf58',
        original_protected_getter='0xcc74',fields=actual,field_offsets={k:dict(offset=hex(v[0]),protected=v[1]) for k,v in offsets.items()},
        name_offset='0x8',comment_offset='0x20',guild_offset='0x128',original_decoder_preference_writes=writes,
        readback_changed_native_fields=False,object_guards_preserved=True,modeled=sorted(m.modeled),
        actual_preferences_account_or_save_accessed=False,physical_device_test=False)
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
    text=json.dumps(check(a.binary,a.snapshot),indent=2)+'\n'
    if a.out:a.out.write_text(text)
    print(text)
