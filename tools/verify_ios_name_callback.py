"""Verify original iOS name acknowledgement, including its unsafe error path.

The original GameApi callback runs; only libc++ string assignment and Cocos
event construction/dispatch are modeled. No saved profile or network is used.
"""
import argparse,hashlib,json,struct
from pathlib import Path
import lief
from unicorn import Uc,UC_ARCH_ARM64,UC_MODE_ARM,UC_HOOK_CODE
from unicorn.arm64_const import UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2,UC_ARM64_REG_X3,UC_ARM64_REG_X6,UC_ARM64_REG_X30,UC_ARM64_REG_SP,UC_ARM64_REG_PC

def check(binary):
    raw=binary.read_bytes();sha=hashlib.sha256(raw).hexdigest()
    assert sha=='30e8c558f98cb9aa59d932324c10f21e8349ecc051e716edbc0d7820f7dd1d3e'
    m=lief.MachO.parse(str(binary)).at(0);base=m.imagebase
    data=next(s for s in m.segments if s.name=='__DATA')
    def read_rva(rva,n):
        s=next(s for s in m.segments if s.virtual_address<=base+rva<s.virtual_address+s.file_size)
        return raw[s.file_offset+base+rva-s.virtual_address:][:n]
    assert struct.unpack('<Q',read_rva(0x11b8ab8+48,8))[0]==base+0x427d48
    assert read_rva(0x1d8850,4)==bytes.fromhex('c0035fd6'),'Dummy updateUserInfo is a no-op'
    reports=[]
    cases=[(ok,p,'Same comment') for ok in [True,False] for p in [True,False]]
    cases.extend((True,True,comment) for comment in ['New comment',''])
    for success,present,comment in cases:
        u=Uc(UC_ARCH_ARM64,UC_MODE_ARM);end=max(s.virtual_address+s.virtual_size for s in m.segments)
        u.mem_map(base,(end-base+4095)&~4095)
        for s in m.segments:
            if s.file_size:u.mem_write(s.virtual_address,raw[s.file_offset:s.file_offset+s.file_size])
        heap,stack=0x6000000000,0x7000000000;u.mem_map(heap,0x10000);u.mem_map(stack,0x10000)
        api,user,functor,ok,response=heap+0x1000,heap+0x3000,heap+0x4000,heap+0x5000,heap+0x5100
        stop=stack+0x100;events=[];last=[]
        def put(p,fmt,*values):u.mem_write(p,struct.pack(fmt,*values))
        def string(p,s):
            encoded=s.encode();assert len(encoded)<=22;u.mem_write(p,encoded+bytes(23-len(encoded))+bytes([len(encoded)]))
        put(api+0x60,'<Q',user if present else 0);put(api+0x80,'<Q',12345)
        put(functor+8,'<Q',api);string(functor+0x10,'New Player');string(functor+0x28,comment)
        string(user+8,'Adventurer');string(user+0x20,'Same comment')
        put(ok,'<B',success);put(response,'<i',200 if success else -1)
        old_api=bytes(u.mem_read(api,0x1000));old_user=bytes(u.mem_read(user,0x100))
        def hook(machine,address,size,_):
            off=address-base;last.append(hex(off));last[:]=last[-10:]
            x0,x1,x2=[machine.reg_read(r) for r in [UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2]]
            if off==0xdaf0ac:
                assert x0 in [user+8,user+0x20] and x1 in [functor+0x10,functor+0x28]
                machine.mem_write(x0,bytes(machine.mem_read(x1,24)))
            elif off==0x3fc8c8:machine.mem_write(x0,bytes(24))
            elif off==0x4026a4:
                assert x2==(user if present else 0) and machine.reg_read(UC_ARM64_REG_X3)==success
                events.append(dict(ok=success,code=machine.reg_read(UC_ARM64_REG_X6)&0xffffffff))
            else:return
            machine.reg_write(UC_ARM64_REG_PC,machine.reg_read(UC_ARM64_REG_X30))
        u.hook_add(UC_HOOK_CODE,hook)
        for r,v in zip([UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2],[functor,ok,response]):u.reg_write(r,v)
        u.reg_write(UC_ARM64_REG_SP,stack+0xf000);u.reg_write(UC_ARM64_REG_X30,stop)
        try:u.emu_start(base+0x427d48,stop,count=10000)
        except Exception as e:raise AssertionError((last,str(e))) from e
        assert u.reg_read(UC_ARM64_REG_PC)==stop and len(events)==1
        current=bytes(u.mem_read(user,0x100))
        assert current[8:32]==(bytes(u.mem_read(functor+0x10,24)) if present else old_user[8:32])
        assert current[32:56]==(bytes(u.mem_read(functor+0x28,24)) if present else old_user[32:56])
        assert all(a==b for i,(a,b) in enumerate(zip(old_user,current)) if not 8<=i<56)
        assert bytes(u.mem_read(api,0x1000))==old_api
        reports.append(dict(success_argument=success,native_user_present=present,name_written=present,comment_unchanged=current[32:56]==old_user[32:56],api_unchanged=True,events=events))
    return dict(native_sha256=sha,callback_vtable='0x11b8ab8',callback_invoke='0x427d48',
        driver_update_slot=27,dummy_method='0x1d8850',dummy_method_is_ret=True,
        callback_writes_name_even_on_failure=True,physical_device_test=False,
        modeled=['libcxx_string_assignment','Cocos_event_construction_and_dispatch'],cases=reports)
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
    result=json.dumps(check(a.binary),indent=2)+'\n'
    if a.out:a.out.write_text(result)
    print(result)
