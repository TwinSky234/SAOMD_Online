"""Run original SDK Hashtable construction, 64-bit packet fields and copying.

No serializer/getter/setter is modeled. Only host allocation and libc primitives
are supplied. Synthetic packets never reach a socket, account or save object.
"""
import argparse,hashlib,json,struct
from pathlib import Path
import lief
from unicorn import Uc,UC_ARCH_ARM64,UC_MODE_ARM,UC_HOOK_CODE
from unicorn.arm64_const import *
SHA='30e8c558f98cb9aa59d932324c10f21e8349ecc051e716edbc0d7820f7dd1d3e'
def check(binary):
    raw=binary.read_bytes();assert hashlib.sha256(raw).hexdigest()==SHA
    image=lief.MachO.parse(str(binary)).at(0);base=image.imagebase;u=Uc(UC_ARCH_ARM64,UC_MODE_ARM)
    end=max(s.virtual_address+s.virtual_size for s in image.segments);u.mem_map(base,(end-base+4095)&~4095)
    for s in image.segments:
        if s.file_size:u.mem_write(s.virtual_address,raw[s.file_offset:s.file_offset+s.file_size])
    heap,stack=0x6000000000,0x7000000000;u.mem_map(heap,0x100000);u.mem_map(stack,0x10000)
    stop=stack+0x100;cursor=heap+0x10000;allocations={};freed=set();modeled=set();last=[]
    def put(p,f,*v):u.mem_write(p,struct.pack(f,*v))
    def alloc(n):
        nonlocal cursor
        assert 0<=n<0x10000;p=cursor;cursor+=(max(n,1)+15)&~15;allocations[p]=n;assert cursor<heap+0x100000;return p
    def hook(machine,address,size,_):
        last.append(hex(address-base));last[:]=last[-20:]
        x0,x1,x2=[machine.reg_read(r) for r in [UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2]];off=address-base
        if off in [0x772a78,0xdaf400]:machine.reg_write(UC_ARM64_REG_X0,alloc(x0));modeled.add('allocation')
        elif off in [0x772abc,0xdaf3d0]:
            if x0:assert x0 in allocations and x0 not in freed,(hex(x0),'invalid free');freed.add(x0)
            modeled.add('free')
        elif off in [0xdb036c,0xdb0378]:machine.mem_write(x0,bytes(machine.mem_read(x1,x2)));modeled.add('memcpy/memmove')
        elif off==0xdaf838:assert x1<0x10000;machine.mem_write(x0,bytes(x1));modeled.add('bzero')
        elif off==0xdb0360:
            a,b=bytes(machine.mem_read(x0,x2)),bytes(machine.mem_read(x1,x2));machine.reg_write(UC_ARM64_REG_X0,((a>b)-(a<b))&((1<<64)-1));modeled.add('memcmp')
        elif off==0xdb0384:assert x2<0x10000;machine.mem_write(x0,bytes([x1&255])*x2);modeled.add('memset')
        else:return
        machine.reg_write(UC_ARM64_REG_PC,machine.reg_read(UC_ARM64_REG_X30))
    u.hook_add(UC_HOOK_CODE,hook)
    def call(offset,*args):
        for reg,value in zip([UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2,UC_ARM64_REG_X3,UC_ARM64_REG_X4,UC_ARM64_REG_X5,UC_ARM64_REG_X6],args):u.reg_write(reg,value)
        u.reg_write(UC_ARM64_REG_SP,stack+0xf000);u.reg_write(UC_ARM64_REG_X30,stop)
        try:u.emu_start(base+offset,stop,count=1000000)
        except Exception as e:raise AssertionError((hex(offset),last,str(e))) from e
        assert u.reg_read(UC_ARM64_REG_PC)==stop,(hex(offset),'did not return',last)
        return u.reg_read(UC_ARM64_REG_X0)
    table,copy,view,key,value=heap+0x1000,heap+0x2000,heap+0x3000,heap+0x3100,heap+0x3200
    u.mem_write(table-8,b'BEFORE!!');u.mem_write(table+72,b'!!AFTER!');put(view,'<Q',table)
    call(0x772e78,table);assert call(0x1b7030,view)==0
    def field(k,n):
        put(key,'<B',k);put(value,'<Q',n)
        key_object,value_object=heap+0x4000,heap+0x4100
        # iOS's 0x1b9670 is the ARRAY overload (dimension1); its result is
        # deliberately rejected by the original scalar UID getter. Build the
        # original scalar Objects explicitly, rather than copying Android ABI.
        size=heap+0x3300;put(size,'<i',1)
        call(0x7738a0,key_object,key,0x62,0,0,size,1)
        call(0x7738a0,value_object,value,0x6c,0,0,size,1)
        call(0x773214,table,key_object,value_object)
        call(0x773a40,value_object);call(0x773a40,key_object)
    field(4,987654321);field(2,1);assert call(0x1b7030,view)==1
    call(0x772f1c,copy,table)
    cases=[]
    for n in [0,100000000,123456789,2147483647,4294967297,18446744073709551615]:
        field(2,n);assert call(0x1b7030,view)==n
        assert call(0x1b2a28,view,4)==987654321
        cases.append(dict(sender=n,unrelated_field=987654321))
    put(view,'<Q',copy);assert call(0x1b7030,view)==1 and call(0x1b2a28,view,4)==987654321
    call(0x772e7c,table);assert call(0x1b7030,view)==1
    call(0x772e7c,copy);assert set(allocations)==freed,dict(allocated=len(allocations),freed=len(freed))
    assert bytes(u.mem_read(table-8,8))==b'BEFORE!!' and bytes(u.mem_read(table+72,8))==b'!!AFTER!'
    return dict(native_sha256=SHA,original_uid_getter='0x1b7030',original_object_constructor='0x7738a0',original_hashtable_put='0x773214',scalar_dimension=0,
      original_hashtable_bytes=72,cases=cases,packet_copy_independent=True,all_owned_buffers_freed=True,modeled=sorted(modeled),
      network_attempted=False,physical_device_test=False,account_or_formation_accessed=False)
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
    result=json.dumps(check(a.binary),indent=2)+'\n'
    if a.out:a.out.write_text(result)
    print(result)
