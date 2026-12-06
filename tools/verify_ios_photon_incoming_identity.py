"""Run original SDK scalar sender translation on deep-copied incoming tables.

All SDK constructors, insertion, lookup, copying and cleanup execute unchanged.
Only allocation/free and libc operations are supplied by the host machine.
"""
import argparse,json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine,NATIVE_SHA

def check(binary,snapshot):
    m=Machine(binary,snapshot,None)
    for call,target in [(0x10d9c8,0x1b177c),(0x10d9f8,0x1b178c)]:
        word=m.rva_read(call,'<I')[0];assert word&0xfc000000==0x94000000
        delta=word&0x3ffffff
        if delta&(1<<25):delta-=1<<26
        assert call+delta*4==target
    def sdk(u,address,size,_):
        off=address-m.base;x0=u.reg_read(UC_ARM64_REG_X0)
        if off==0x772a78:u.reg_write(UC_ARM64_REG_X0,m.allocate(x0));m.modeled.add('SDK_allocation')
        elif off==0x772abc:
            if x0:assert x0 in m.allocations and x0 not in m.frees;m.frees.add(x0)
            m.modeled.add('SDK_free')
        elif off==0xdaf838:u.mem_write(x0,bytes(u.reg_read(UC_ARM64_REG_X1)));m.modeled.add('bzero')
        elif off==0xdb0384:u.mem_write(x0,bytes([u.reg_read(UC_ARM64_REG_X1)&255])*u.reg_read(UC_ARM64_REG_X2));m.modeled.add('memset')
        else:return
        m.finish_host()
    m.u.hook_add(UC_HOOK_CODE,sdk)
    table,copy,view,key,value,objectKey,objectValue,sizes=m.heap+0xa000,m.heap+0xb000,m.heap+0xc000,m.heap+0xc100,m.heap+0xc200,m.heap+0xc300,m.heap+0xc400,m.heap+0xc500
    m.put(sizes,'<i',1)
    def object(at,data,kind):
        m.u.reg_write(UC_ARM64_REG_X4,0);m.u.reg_write(UC_ARM64_REG_X5,sizes);m.u.reg_write(UC_ARM64_REG_X6,1)
        m.call(0x7738a0,at,data,kind,0)
        assert m.call(0x7739e4,at)==kind and m.call(0x773a04,at)==0
    def put(table,k,n):
        m.put(key,'<B',k);m.put(value,'<Q',n);object(objectKey,key,0x62);object(objectValue,value,0x6c)
        m.call(0x773214,table,objectKey,objectValue);m.call(0x773a40,objectKey);m.call(0x773a40,objectValue)
    def sender(table):m.put(view,'<Q',table);return m.call(0x1b7030,view)
    reports=[]
    for local in [0,1,4294967297,18446744073709551615]:
        m.call(0x772e78,table);put(table,2,123456789);put(table,4,987654321)
        original=bytes(m.u.mem_read(table,72));m.call(0x772f1c,copy,table)
        put(copy,2,local)
        assert sender(copy)==local and sender(table)==123456789
        m.put(view,'<Q',copy);assert m.call(0x1b2a28,view,4)==987654321
        assert bytes(m.u.mem_read(table,72))==original
        m.call(0x1b177c,view,copy,local)
        assert m.call(0x1b7030,view)==local and m.read(view+0x10,'<Q')[0]==local and m.read(view+8,'<B')[0]==0
        old_frees=set(m.frees);m.call(0x1b178c,view)
        assert m.frees==old_frees,'Borrowed MessageView must not destroy the SDK table'
        # SDK event ownership is independent of the bridge's temporary view.
        m.call(0x772e7c,table);assert sender(copy)==local
        m.call(0x772e7c,copy);reports.append(dict(wire=123456789,local=local,SDK_source_unchanged=True,other_field_unchanged=True,copy_independent=True,
            original_message_view_borrows_table=True,actor_user_id_preserved=True))
    assert set(m.allocations)==m.frees,dict(allocations=len(m.allocations),frees=len(m.frees))
    return dict(native_sha256=NATIVE_SHA,original_table_copy='0x772f1c',original_table_destroy='0x772e7c',original_sender_getter='0x1b7030',
        original_message_constructor='0x1b177c',original_message_destructor='0x1b178c',
        constructor_return='0x10d9cc',destructor_return='0x10d9fc',native_message_bytes=24,SDK_table_bytes=72,
        cases=reports,all_owned_buffers_freed=True,modeled=sorted(m.modeled),physical_device_test=False,network_attempted=False,account_or_formation_accessed=False)
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
    text=json.dumps(check(a.binary,a.snapshot),indent=2)+'\n'
    if a.out:a.out.write_text(text)
    print(text)
