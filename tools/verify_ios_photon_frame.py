"""Execute the original NetworkLogic frame through its SDK dispatch wrapper.

Uses empty outgoing queues and observes the game/peer virtual sinks. No sockets,
network callbacks, account singleton or formation are installed in the fixture.
This verifies scheduling ABI/order, not a connection or multiplayer session.
"""
import argparse,hashlib,json,struct
from pathlib import Path
import lief
from unicorn import Uc,UC_ARCH_ARM64,UC_MODE_ARM,UC_HOOK_CODE
from unicorn.arm64_const import *
SHA='30e8c558f98cb9aa59d932324c10f21e8349ecc051e716edbc0d7820f7dd1d3e'
def check(binary):
    raw=binary.read_bytes();assert hashlib.sha256(raw).hexdigest()==SHA
    image=lief.MachO.parse(str(binary)).at(0);base=image.imagebase;cases=[]
    for kind in [1,2]:
      for phase in [2,4,8,9]:
        u=Uc(UC_ARCH_ARM64,UC_MODE_ARM);end=max(s.virtual_address+s.virtual_size for s in image.segments)
        u.mem_map(base,(end-base+4095)&~4095)
        for s in image.segments:
            if s.file_size:u.mem_write(s.virtual_address,raw[s.file_offset:s.file_offset+s.file_size])
        heap,stack=0x6000000000,0x7000000000;u.mem_map(heap,0x10000);u.mem_map(stack,0x10000)
        owner,table,peerTable=heap+0x100,heap+0x1000,heap+0x2000
        gameSink,peerSink,stop=heap+0x3000,heap+0x3100,stack+0x100;calls=[];original=[]
        def put(p,f,*v):u.mem_write(p,struct.pack(f,*v))
        put(owner,'<Q',table);put(owner+16,'<Q',peerTable)
        put(table+0x120,'<Q',gameSink);put(peerTable+0x20,'<Q',peerSink)
        put(owner+0x298,'<B',phase);put(owner+0x323,'<B',kind)
        put(owner+0x2d0,'<Q',123);put(owner+0x2d8,'<Q',99)
        before=bytes(u.mem_read(owner,0x330))
        def hook(machine,address,size,_):
            if address in [base+0x10d138,base+0x10d234,base+0x790f94]:original.append(hex(address-base));return
            if address not in [gameSink,peerSink]:return
            x0,x1=[machine.reg_read(r) for r in [UC_ARM64_REG_X0,UC_ARM64_REG_X1]]
            if address==gameSink:assert x0==owner;calls.append('game_virtual_tick')
            else:assert x0==owner+16 and x1==1;calls.append('peer_dispatch_enabled')
            machine.reg_write(UC_ARM64_REG_PC,machine.reg_read(UC_ARM64_REG_X30))
        u.hook_add(UC_HOOK_CODE,hook);u.reg_write(UC_ARM64_REG_X0,owner)
        u.reg_write(UC_ARM64_REG_SP,stack+0xf000);u.reg_write(UC_ARM64_REG_X30,stop)
        u.emu_start(base+0x10d0f0,stop,count=100000);assert u.reg_read(UC_ARM64_REG_PC)==stop
        assert original==['0x10d138','0x10d234','0x790f94'] and calls==['game_virtual_tick','peer_dispatch_enabled']
        expected=bytearray(before);struct.pack_into('<Q',expected,0x2d8,123)
        assert bytes(u.mem_read(owner,0x330))==bytes(expected)
        cases.append(dict(kind=kind,phase=phase,original_calls=original,observed_sinks=calls,peer_this_adjustment=16,packet_queue_empty=True))
    return dict(native_sha256=SHA,original_frame='0x10d0f0',cases=cases,modeled=['observe game virtual tick','observe peer dispatch virtual sink'],
      network_attempted=False,physical_device_test=False,account_or_formation_accessed=False)
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
    result=json.dumps(check(a.binary),indent=2)+'\n'
    if a.out:a.out.write_text(result)
    print(result)
