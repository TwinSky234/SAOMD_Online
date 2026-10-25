"""Verify character-save fields against original decode and checked getters.

Executes the original constructor and decoder23216c through the real-master
fixture. Original passive setters are exercised only in synthetic memory to
verify that distinct protected type too. No native account/save is touched.
"""
import argparse,json
from pathlib import Path
from verify_ios_character_hydration import Machine,NATIVE_SHA

def check(binary,snapshot,ipa):
    m=Machine(binary,snapshot,ipa);obj=m.heap+0xa000
    m.u.mem_write(obj-16,b'G'*16);m.u.mem_write(obj+0x830,b'H'*16)
    m.call(0x2b0a4,obj);m.put(obj+0x68,'<Q',77)
    root=m.map(m.lookup(m.snapshot['map'],'scout_draw'));data=m.map(m.lookup(root,'data'))
    vector=m.read(m.lookup(data,'items'),'<Q')[0];base=m.map(m.read(vector,'<Q')[0]);m.call(0x23216c,obj,base)
    overlay=m.map(m.lookup(m.snapshot['map'],'character_save_overlay'));m.call(0x23216c,obj,overlay)
    # Passive skills have their own checked getter36148 and setter2b754. No
    # attempt is made here to guess a historical passive-master/status mapping.
    for i,status in enumerate([7,0xffffffff,0]):m.call(0x2b754,obj+0x3a8+i*40,status)
    before=bytes(m.u.mem_read(obj,0x830))
    fields=dict(id=m.read(obj+0x10,'<I')[0],master_character_id=m.call(0x900c,obj+0x18),level=m.call(0xcc74,obj+0x70),
        exp=m.call(0xcc74,obj+0x98),max_exp=m.read(obj+0xc0,'<i')[0],unlocked_limit_break_node_count=m.call(0xcc74,obj+0x268),
        unlocked_ability_release_level=m.call(0xcc74,obj+0x290),selected_illustration_number=m.read(obj+0x2cc,'<i')[0],
        is_used_restricted_item=m.call(0x9494,obj+0x2d8),evolution_master_character_id=m.read(obj+0x790,'<I')[0],
        selected_color_number=m.read(obj+0x7c8,'<i')[0],condition_status_main=m.read(obj+0x7e8,'<I')[0],condition_status_assist=m.read(obj+0x7ec,'<I')[0])
    assert fields==dict(id=96,master_character_id=35001,level=1,exp=1234,max_exp=5000,unlocked_limit_break_node_count=2,
        unlocked_ability_release_level=3,selected_illustration_number=1,is_used_restricted_item=1,evolution_master_character_id=0,
        selected_color_number=0,condition_status_main=258,condition_status_assist=516),fields
    abilities=[m.call(0xcc74,obj+0xc8+i*40) for i in range(10)]
    active=[m.call(0x900c,obj+0x330+i*40) for i in range(3)];passive=[m.call(0x36148,obj+0x3a8+i*40) for i in range(3)]
    assert abilities==list(range(101,109))+[0,0] and active==[6]*3 and passive==[7,0xffffffff,0]
    skill_masters={}
    for name,function,arguments in [('active',0x230f74,[obj,1]),('passive',0x231608,[obj])]:
        # These original C++ methods return vector<uint32_t> through hidden x8.
        from unicorn.arm64_const import UC_ARM64_REG_X8
        storage=m.heap+0xb000;m.u.reg_write(UC_ARM64_REG_X8,storage);m.call(function,*arguments)
        begin,end,capacity=m.read(storage,'<QQQ');assert begin<=end<=capacity and (end-begin)%4==0 and (end-begin)//4<=3
        skill_masters[name]=[m.read(at,'<I')[0] for at in range(begin,end,4)]
        if begin:m.call(0xdaf3d0,begin)
    assert len(skill_masters['active'])==3 and any(skill_masters['active']) and any(skill_masters['passive'])
    metadata={}
    for name,offset,stride in [('groups',0x798,4),('slots',0x778,16),('sorties',0x818,16)]:
        begin,end,capacity=m.read(obj+offset,'<QQQ');assert begin<=end<=capacity and (end-begin)%stride==0
        metadata[name]=bytes(m.u.mem_read(begin,end-begin)).hex() if begin else ''
    begin,end,_=m.read(obj+0x7b0,'<QQQ');metadata['colors']=[m.call(0x900c,m.read(p,'<Q')[0]+0x10) for p in range(begin,end,16)]
    metadata['dungeon']=m.read(obj+0x2bc,'<Iiii')
    assert metadata['groups']=='0b0000000c000000' and metadata['colors']==[0] and metadata['dungeon']==(123,4,1,900)
    assert m.read(obj+0x68,'<Q')[0]==77 and bytes(m.u.mem_read(obj,0x830))==before
    assert bytes(m.u.mem_read(obj-16,16))==b'G'*16 and bytes(m.u.mem_read(obj+0x830,16))==b'H'*16
    return dict(native_sha256=NATIVE_SHA,original_constructor='0x2b0a4',original_decoder='0x23216c',
        original_checked_getters=dict(integer='0xcc74',unsigned='0x900c',boolean='0x9494',passive_status='0x36148'),fields=fields,
        base_ability_values=abilities,active_skill_levels=active,passive_skill_status=passive,skill_master_ids=skill_masters,
        skill_master_helpers={'active':'0x230f74','passive':'0x231608'},disable_acceleration_skill=m.read(obj+0x2d0,'<B')[0],metadata=metadata,
        object_guards_preserved=True,readback_changed_native_object=False,modeled=sorted(m.modeled),
        original_skill_master_order_verified=True,actual_account_save_or_network_accessed=False,physical_device_test=False)
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('ipa',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
    text=json.dumps(check(a.binary,a.snapshot,a.ipa),indent=2)+'\n'
    if a.out:a.out.write_text(text)
    print(text)
