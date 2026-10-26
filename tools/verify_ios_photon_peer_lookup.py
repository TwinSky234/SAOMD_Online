"""Run original room/actor/player lookup and the scoped connect branch.

Synthetic native objects only. SDK connect, sockets, preferences and accounts
are never invoked. The offline read is modeled only at the recovered callsite.
"""
import argparse,json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine,NATIVE_SHA


def check(binary,snapshot):
    m=Machine(binary,snapshot,None)
    network,room,players,p1,p2,actors,p3=[m.heap+n for n in (0xa000,0xb000,0xc000,0xd000,0xe000,0xf000,0x11000)]
    m.put(network+8+0xd0,'<Q',room);m.put(room+0x88,'<I',3);m.put(room+0x98,'<Q',players)
    m.put(players,'<QQQ',p1,p2,p3);m.put(p1+8,'<I',1);m.put(p2+8,'<I',2);m.put(p3+8,'<I',3)
    m.put(actors,'<QIIQIIQII',123456789,1,0,987654321,2,0,111111111,3,0)
    m.put(network+0x298,'<B',5);m.put(network+0x2d0,'<QQQ',actors,actors+48,actors+48)
    before=bytes(m.u.mem_read(network,0x500));room_before=bytes(m.u.mem_read(room,0xb0))
    assert bytes(m.u.mem_read(m.base+0xf976a2,4)).split(b'\0')[0]==b'uid'
    assert m.call(0x7904e0,network+8)==room
    assert m.call(0x79b328,room,1)==p1 and m.call(0x79b328,room,2)==p2 and m.call(0x79b328,room,3)==p3 and m.call(0x79b328,room,4)==0
    assert m.call(0x79fa28,p2)==2 and m.call(0x79fa38,p2)==p2+0x28
    assert m.call(0x10e560,network,987654321)==2 and m.call(0x10e560,network,111111111)==3 and m.call(0x10e560,network,222222222)==0
    assert bytes(m.u.mem_read(network,0x500))==before and bytes(m.u.mem_read(room,0xb0))==room_before
    m.put(network+0x298,'<B',9);assert m.call(0x10e560,network,987654321)==0
    scoped=False;reached=[]
    def hook(u,address,size,_):
        if address==m.base+0x66409c:u.reg_write(UC_ARM64_REG_X0,m.master)
        elif address==m.base+0x665198:
            assert u.reg_read(UC_ARM64_REG_X30)==m.base+0x10c908 and u.reg_read(UC_ARM64_REG_X19)==network
            u.reg_write(UC_ARM64_REG_X0,0 if scoped else 1)
        elif address==m.base+0x3fbe0c:reached.append('original_online_connect_path');u.emu_stop();return
        else:return
        m.finish_host()
    m.u.hook_add(UC_HOOK_CODE,hook)
    for active in (False,True):
        scoped=active;m.u.reg_write(UC_ARM64_REG_X0,network);m.u.reg_write(UC_ARM64_REG_SP,m.stack+0x1f000);m.u.reg_write(UC_ARM64_REG_X30,m.stop)
        m.u.emu_start(m.base+0x10c8e4,m.stop,count=10000)
        # Machine's singleton boundary has already returned when the observer
        # stops execution; the original online body has reached its first call.
        assert m.u.reg_read(UC_ARM64_REG_PC)==(m.base+0x10c910 if active else m.stop)
    assert reached==['original_online_connect_path']
    return dict(native_sha256=NATIVE_SHA,room_getter='0x7904e0',actor_lookup='0x10e560',player_lookup='0x79b328',
        player_property_getter='0x79fa38',uid_key='uid',three_player_lookup_verified=True,missing_actor_rejected=True,ended_room_actor_lookup_returns_zero=True,
        original_lookup_objects_unchanged=True,scoped_connect_read='0x10c908',original_offline_path_stays_offline=True,
        verified_scoped_path_reaches_original_connect_body=True,sdk_or_network_connect_invoked=False,actual_account_or_formation_access=False,physical_device_test=False)


if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
    result=json.dumps(check(a.binary,a.snapshot),indent=2)+'\n'
    if a.out:a.out.write_text(result)
    print(result)
