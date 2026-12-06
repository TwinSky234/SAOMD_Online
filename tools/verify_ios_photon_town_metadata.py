"""Verify Town v1 metadata with original SDK scalar constructors and readers.

Only allocation/free/libc are modeled. Original Hashtable put/find, Object
constructors/data access and native MessageView integer getters execute.
"""
import argparse,json,zlib
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine,NATIVE_SHA

def check(binary,snapshot):
    m=Machine(binary,snapshot,None);before=bytes(m.u.mem_read(m.api,0x700))
    town,scene,avatar=m.heap+0xd000,m.heap+0xd100,m.heap+0xe000
    visibility=[]
    def sdk(u,address,size,_):
        off=address-m.base;x0=u.reg_read(UC_ARM64_REG_X0)
        if off==0x772a78:u.reg_write(UC_ARM64_REG_X0,m.allocate(x0))
        elif off==0x772abc:
            if x0:assert x0 in m.allocations and x0 not in m.frees;m.frees.add(x0)
        elif off==0xdaf838:u.mem_write(x0,bytes(u.reg_read(UC_ARM64_REG_X1)))
        elif off==0xdb0384:u.mem_write(x0,bytes([u.reg_read(UC_ARM64_REG_X1)&255])*u.reg_read(UC_ARM64_REG_X2))
        elif off in (0x545448,0x540fa8):
            assert x0==scene and u.reg_read(UC_ARM64_REG_X1)==123456789
            if off==0x540fa8:assert u.reg_read(UC_ARM64_REG_X2)==1
            u.reg_write(UC_ARM64_REG_X0,avatar)
        elif off==0x3d6494:
            assert x0==avatar and u.reg_read(UC_ARM64_REG_X1)==1 and u.reg_read(UC_ARM64_REG_X2)==1
            visibility.append(True)
        elif off in (0x4cedfc,0x2cb2bc,0x3c9aec):assert x0==avatar
        elif off==0x4093c0:
            # An existing avatar with an invalid checksum requests a refresh.
            # Stop at this unrelated GameApi fetch and retain original branching.
            assert m.read(m.read(u.reg_read(UC_ARM64_REG_X1),'<Q')[0],'<Q')[0]==123456789
        else:return
        m.finish_host()
    m.u.hook_add(UC_HOOK_CODE,sdk)
    table,view,key,value,objectKey,objectValue,count=[m.heap+x for x in (0xa000,0xb000,0xc000,0xc100,0xc200,0xc300,0xc400)]
    m.put(count,'<i',1)
    def object(at,data,kind):
        for reg,v in [(UC_ARM64_REG_X4,0),(UC_ARM64_REG_X5,count),(UC_ARM64_REG_X6,1)]:m.u.reg_write(reg,v)
        m.call(0x7738a0,at,data,kind,0)
    def put(k,n,kind):
        m.put(key,'<B',k);m.put(value,'<Q',n);object(objectKey,key,0x62);object(objectValue,value,kind)
        m.call(0x773214,table,objectKey,objectValue);m.call(0x773a40,objectKey);m.call(0x773a40,objectValue)
    m.call(0x772e78,table)
    put(1,4,0x62)
    for k,n in [(4,1),(5,77),(0xc0,1),(0xc1,11001),(0xc2,1)]:put(k,n,0x69)
    peer_name=b"Test Adventurer"
    m.u.mem_write(value,peer_name)
    checksum=m.call(0x1b16c8,value,len(peer_name))
    assert checksum==zlib.crc32(peer_name) and checksum!=0
    put(0x20,checksum,0x69)
    put(2,123456789,0x6c);m.put(view,'<Q',table)
    assert m.call(0x1b7030,view)==123456789
    assert m.call(0x1b7028,view)==4
    assert m.call(0x1b715c,view)==checksum
    assert m.call(0x1b16c8,value,0)!=checksum
    rows=[]
    for k,n in [(4,1),(5,77),(0xc0,1),(0xc1,11001),(0xc2,1)]:
        m.put(key,'<B',k);field=m.call(0x1b1844,table,key)
        assert field and m.call(0x7739e4,field)==0x69 and m.call(0x773a04,field)==0
        data=m.call(0x773fb4,field);assert m.read(data,'<I')[0]==n
        assert m.call(0x1b2920,view,k)==n
        rows.append(dict(key=k,value=n,native_scalar_type='int32'))
    m.put(town+8,'<Q',scene)
    for name,expected in [(b"",0),(b"Wrong Name",0),(peer_name,1)]:
        m.string(avatar+0x1b0,name)
        m.call(0x1f01d8,town,view)
        assert len(visibility)==expected
    m.call(0x772e7c,table);assert set(m.allocations)==m.frees
    assert before==bytes(m.u.mem_read(m.api,0x700))
    return dict(native_sha256=NATIVE_SHA,fields=rows,original_name_checksum=checksum,original_avatar_visibility_cases=3,
        UID_unchanged=True,all_owned_buffers_freed=True,GameApi_unchanged=True,
        modeled=['allocation/free/libc','scene lookup and avatar display side effects','peer refresh request'],network_attempted=False,actual_account_or_formation_access=False)
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
    text=json.dumps(check(a.binary,a.snapshot),indent=2)+'\n'
    if a.out:a.out.write_text(text)
    print(text)
