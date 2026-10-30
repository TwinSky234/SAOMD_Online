"""Run original build609 Photon auth/string code, without network or accounts.

Only allocation/free and libc copies are modeled. The original constructors,
user-ID setter, auth copy and destructors execute. This is ABI evidence, not a
connection, room, avatar or battle test.
"""
import argparse,hashlib,json,struct
from pathlib import Path
import lief
from unicorn import Uc,UC_ARCH_ARM64,UC_MODE_ARM,UC_HOOK_CODE
from unicorn.arm64_const import UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2,UC_ARM64_REG_X30,UC_ARM64_REG_SP,UC_ARM64_REG_PC

def check(binary):
    raw=binary.read_bytes();digest=hashlib.sha256(raw).hexdigest()
    assert digest=='30e8c558f98cb9aa59d932324c10f21e8349ecc051e716edbc0d7820f7dd1d3e'
    m=lief.MachO.parse(str(binary)).at(0);base=m.imagebase;u=Uc(UC_ARCH_ARM64,UC_MODE_ARM)
    end=max(s.virtual_address+s.virtual_size for s in m.segments);u.mem_map(base,(end-base+4095)&~4095)
    for s in m.segments:
        if s.file_size:u.mem_write(s.virtual_address,raw[s.file_offset:s.file_offset+s.file_size])
    heap,stack=0x6000000000,0x7000000000;u.mem_map(heap,0x100000);u.mem_map(stack,0x10000)
    stop=stack+0x100;cursor=heap+0x10000;allocations={};freed=set();modeled=set();last=[]
    def put(p,f,*v):u.mem_write(p,struct.pack(f,*v))
    def read(p,f):return struct.unpack(f,u.mem_read(p,struct.calcsize(f)))
    def alloc(n):
        nonlocal cursor
        assert 0<=n<0x10000
        p=cursor;cursor+=(max(n,1)+15)&~15;allocations[p]=n;return p
    def external(machine,address,size,_):
        last.append(hex(address-base));last[:]=last[-16:]
        x0,x1,x2=[machine.reg_read(r) for r in [UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2]];off=address-base
        if off in [0x772a78,0xdaf400]:machine.reg_write(UC_ARM64_REG_X0,alloc(x0));modeled.add('allocation')
        elif off in [0x772abc,0xdaf3d0]:
            if x0:
                assert x0 in allocations and x0 not in freed,(hex(x0),'invalid free');freed.add(x0)
            modeled.add('free')
        elif off==0xdb036c:machine.mem_write(x0,bytes(machine.mem_read(x1,x2)));modeled.add('memcpy')
        elif off==0xdaf838:assert x1<0x10000;machine.mem_write(x0,bytes(x1));modeled.add('bzero')
        elif off==0xdb0e58:
            n=0
            while read(x1+n*4,'<I')[0]:n+=1;assert n<256
            machine.mem_write(x0,bytes(machine.mem_read(x1,(n+1)*4)));modeled.add('wcscpy')
        elif off==0xdb0e64:
            n=0
            while read(x0+n*4,'<I')[0]:n+=1;assert n<256
            machine.reg_write(UC_ARM64_REG_X0,n);modeled.add('wcslen')
        else:return
        machine.reg_write(UC_ARM64_REG_PC,machine.reg_read(UC_ARM64_REG_X30))
    u.hook_add(UC_HOOK_CODE,external)
    def call(offset,*args):
        for reg,value in zip([UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2],args):u.reg_write(reg,value)
        u.reg_write(UC_ARM64_REG_SP,stack+0xf000);u.reg_write(UC_ARM64_REG_X30,stop)
        try:u.emu_start(base+offset,stop,count=100000)
        except Exception as e:raise AssertionError((hex(offset),last,str(e))) from e
        assert u.reg_read(UC_ARM64_REG_PC)==stop,(hex(offset),'did not return',last)
    def jstring(address):
        pointer,capacity,length=read(address+8,'<QII');assert 0<=length<=capacity<=256
        return bytes(u.mem_read(pointer,length*4)).decode('utf-32-le')
    auth,copy,source=heap+0x1000,heap+0x2000,heap+0x3000
    # Allocate the enclosing object ourselves, surrounded by sentinels.
    u.mem_write(auth-8,b'BEFORE!!');u.mem_write(auth+120,b'!!AFTER!')
    call(0x7a08b4,auth)
    assert read(auth,'<Q')==(base+0x128dc00,) and read(auth+8,'<B')==(255,)
    assert all(jstring(auth+o)=='' for o in [16,72,96])
    uid='123456789';wide=uid.encode('utf-32-le')+bytes(4);backing=heap+0x4000;u.mem_write(backing,wide)
    call(0x77b67c,source,backing)
    assert jstring(source)==uid and read(source+8,'<Q')[0]!=backing
    call(0x7a0a98,auth,source)
    call(0x77b7e4,source)
    assert jstring(auth+96)==uid and read(auth+8,'<B')==(255,)
    assert jstring(auth+16)=='' and jstring(auth+72)==''
    assert read(auth+96+8,'<Q')[0]!=backing,'User ID must be copied, not borrowed'
    call(0x10e608,copy,auth)
    assert jstring(copy+96)==uid and read(copy+8,'<B')==(255,)
    assert jstring(copy+72)==''
    assert read(copy+104,'<Q')!=read(auth+104,'<Q'),'Connect auth copy must own its ID'
    call(0x7a0e74,auth)
    assert jstring(copy+96)==uid,'SDK retained a pointer into the destroyed input'
    call(0x7a0e74,copy)
    assert set(allocations)==freed,dict(allocations=len(allocations),freed=len(freed))
    assert bytes(u.mem_read(auth-8,8))==b'BEFORE!!' and bytes(u.mem_read(auth+120,8))==b'!!AFTER!'
    return dict(native_sha256=digest,physical_device_validated=False,network_attempted=False,
      cases=['original_wide_string_constructor_and_destructor','original_default_auth_no_historical_tokens','original_user_id_setter_deep_copy',
        'original_connect_auth_copy_survives_input_destruction','original_destructors_free_all_owned_buffers',
        '120_byte_auth_object_bounds'],modeled=sorted(modeled),allocations=len(allocations))

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
    result=json.dumps(check(a.binary),indent=2)+'\n'
    if a.out:a.out.write_text(result)
    print(result)
