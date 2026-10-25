"""Run original UserCharacter allocation initialization and protected setters.

Constructor, stat container initialization, protected storage encoders/decoders
execute unmodified. Models allocation and RNG only. Not a complete master/stat
hydration or gameplay test, and never accesses a native game save or account.
"""
import argparse,hashlib,json,struct
from pathlib import Path
import lief
from unicorn import Uc,UC_ARCH_ARM64,UC_MODE_ARM,UC_HOOK_CODE
from unicorn.arm64_const import UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2,UC_ARM64_REG_X30,UC_ARM64_REG_SP,UC_ARM64_REG_PC
def check(binary):
    raw=binary.read_bytes();sha=hashlib.sha256(raw).hexdigest()
    assert sha=='30e8c558f98cb9aa59d932324c10f21e8349ecc051e716edbc0d7820f7dd1d3e'
    m=lief.MachO.parse(str(binary)).at(0);base=m.imagebase
    u=Uc(UC_ARCH_ARM64,UC_MODE_ARM);end=max(s.virtual_address+s.virtual_size for s in m.segments)
    u.mem_map(base,(end-base+4095)&~4095)
    for s in m.segments:
        if s.file_size:u.mem_write(s.virtual_address,raw[s.file_offset:s.file_offset+s.file_size])
    heap,stack=0x6000000000,0x7000000000;u.mem_map(heap,0x100000);u.mem_map(stack,0x10000)
    obj,stop=heap+0x1000,stack+0x100;cursor=heap+0x10000;rng=0;last=[];allocations=[];frees=[];modeled=set()
    def read(p,f):return struct.unpack(f,u.mem_read(p,struct.calcsize(f)))
    def hook(machine,address,size,_):
        nonlocal cursor,rng
        last.append(hex(address-base));last[:]=last[-16:]
        x0,x1,x2=[machine.reg_read(r) for r in [UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2]]
        off=address-base
        if off in [0xdaf3f4,0xdaf400,0xdaf40c]:
            assert 0<x0<65536;p=cursor;cursor+=(x0+15)&~15;allocations.append((p,x0));machine.reg_write(UC_ARM64_REG_X0,p);modeled.add('allocation')
        elif off in [0xdaf3b8,0xdaf3d0]:
            assert x0 and x0 not in frees and any(p==x0 for p,n in allocations);frees.append(x0);modeled.add('free')
        elif off==0x6af634:machine.reg_write(UC_ARM64_REG_X0,heap+0x100);modeled.add('RNG_singleton')
        elif off==0x6af7fc:
            assert x0==heap+0x100 and x1<=x2<0x10000
            rng+=1;machine.reg_write(UC_ARM64_REG_X0,x1+(rng*17)%(x2-x1+1));modeled.add('bounded_RNG')
        elif off==0xdb036c:machine.mem_write(x0,bytes(machine.mem_read(x1,x2)));modeled.add('memcpy')
        else:return
        machine.reg_write(UC_ARM64_REG_PC,machine.reg_read(UC_ARM64_REG_X30))
    u.hook_add(UC_HOOK_CODE,hook)
    def call(offset,*args):
        for r,v in zip([UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2],args):u.reg_write(r,v)
        u.reg_write(UC_ARM64_REG_SP,stack+0xf000);u.reg_write(UC_ARM64_REG_X30,stop)
        try:u.emu_start(base+offset,stop,count=1000000)
        except Exception as e:raise AssertionError((hex(offset),last,str(e))) from e
        assert u.reg_read(UC_ARM64_REG_PC)==stop,(hex(offset),last)
        return u.reg_read(UC_ARM64_REG_X0)
    u.mem_write(obj-16,b'G'*16);u.mem_write(obj,b'\xa5'*0x830);u.mem_write(obj+0x830,b'H'*16)
    assert call(0x2b0a4,obj)==obj
    assert read(obj,'<Q')==(base+0x1139df8,)
    assert read(obj+0x10,'<I')==(0,) and read(obj+0x68,'<Q')==(0,)
    assert call(0x900c,obj+0x18)==0 and call(0xcc74,obj+0x70)==1
    # Read every original initialized core stat, rather than interpreting its
    # encrypted bytes as plain integers. They start at zero without a master.
    initial_stats=[call(0xcc74,obj+0x438+i*0x28) for i in range(10)]
    assert initial_stats==[0]*10
    call(0xb9a0,obj+0x18,35001);call(0x28680,obj+0x70,80)
    assert call(0x900c,obj+0x18)==35001 and call(0xcc74,obj+0x70)==80
    assert bytes(u.mem_read(obj-16,16))==b'G'*16 and bytes(u.mem_read(obj+0x830,16))==b'H'*16
    return dict(native_sha256=sha,constructor='0x2b0a4',allocation_bytes=0x830,
        original_constructor_executed=True,original_protected_setters_executed=True,original_stat_initialization_executed=True,
        protected_roundtrip=dict(master_id=35001,level=80),initial_stats=initial_stats,
        object_bounds_preserved=True,modeled=sorted(modeled),allocations=len(allocations),frees=len(frees),
        full_master_hydration_executed=False,physical_device_test=False)
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
    result=json.dumps(check(a.binary),indent=2)+'\n'
    if a.out:a.out.write_text(result)
    print(result)
