"""Execute original queue send wrapper/SDK array Object ABI without a socket.

Pause at the original SDK virtual send boundary while its borrowed objects are
alive, inspect through original getters on a separate stack, then resume the
original cleanup. No native serializer/getter/constructor/destructor is mocked.
"""
import argparse,json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine,NATIVE_SHA


def check(binary,snapshot):
    m=Machine(binary,snapshot,None);trap=m.stack+0x300;pause=True;sent=[]
    def hook(u,address,size,_):
        off=address-m.base;x0=u.reg_read(UC_ARM64_REG_X0)
        if address==trap:
            if pause:u.emu_stop();return
            sent.append(True);u.reg_write(UC_ARM64_REG_X0,1)
        elif off==0x772a78:u.reg_write(UC_ARM64_REG_X0,m.allocate(x0))
        elif off==0x772abc:
            if x0:assert x0 in m.allocations and x0 not in m.frees;m.frees.add(x0)
        elif off==0xdaf838:u.mem_write(x0,bytes(u.reg_read(UC_ARM64_REG_X1)))
        elif off==0xdb0384:u.mem_write(x0,bytes([u.reg_read(UC_ARM64_REG_X1)&255])*u.reg_read(UC_ARM64_REG_X2))
        else:return
        m.modeled.add('SDK_send_boundary_allocation_or_libc_only');m.finish_host()
    m.u.hook_add(UC_HOOK_CODE,hook)
    table,key,value,objectKey,objectValue,size,view,client,vtable,options=[m.heap+n for n in (0xa000,0xa100,0xa200,0xa300,0xa400,0xa500,0xa600,0xb000,0xc000,0xd000)]
    m.call(0x772e78,table);m.put(size,'<i',1);m.put(view,'<Q',table)
    for k,n in [(2,123456789),(4,987654321)]:
        m.put(key,'<B',k);m.put(value,'<Q',n)
        for dest,source,kind in [(objectKey,key,0x62),(objectValue,value,0x6c)]:
            m.u.reg_write(UC_ARM64_REG_X4,0);m.u.reg_write(UC_ARM64_REG_X5,size);m.u.reg_write(UC_ARM64_REG_X6,1)
            m.call(0x7738a0,dest,source,kind,0)
        m.call(0x773214,table,objectKey,objectValue);m.call(0x773a40,objectKey);m.call(0x773a40,objectValue)
    # The original batch can contain senderless battle packets alongside a
    # load acknowledgement whose original sender is required by the reader.
    for index,constructor,args in [
        (1,0x1b5bb0,(7,)), (2,0x1b3adc,(7,0,m.heap+0xd100,0,0)), (3,0x1b1924,(123456789,)),
        (4,0x1b3ed8,(7,m.heap+0xd100,8,9,10,11,12)), (5,0x1b5c48,(42,)),
    ]:
        m.call(0x772e78,table+72*index);m.put(view,'<Q',table+72*index)
        m.call(constructor,view,*args)
    m.put(client+8,'<Q',vtable);m.put(vtable+0xe8,'<Q',trap)
    m.put(m.stack+0x1f000,'<I',0)
    for reg in [UC_ARM64_REG_X4,UC_ARM64_REG_X5,UC_ARM64_REG_X6,UC_ARM64_REG_X7]:m.u.reg_write(reg,0)
    m.call(0x799e9c,options,0,0,0)
    registers=[UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2,UC_ARM64_REG_X3,UC_ARM64_REG_X4,UC_ARM64_REG_X5]
    for reg,n in zip(registers,[client,0,table,6,1,options]):m.u.reg_write(reg,n)
    m.u.reg_write(UC_ARM64_REG_SP,m.stack+0x1f000);m.u.reg_write(UC_ARM64_REG_X30,m.stop)
    m.u.emu_start(m.base+0x10d538,m.stop,count=1000000)
    assert m.u.reg_read(UC_ARM64_REG_PC)==trap
    assert m.u.reg_read(UC_ARM64_REG_X0)==client+8 and m.u.reg_read(UC_ARM64_REG_X1)==0 and m.u.reg_read(UC_ARM64_REG_X3)==1
    packetObject=m.u.reg_read(UC_ARM64_REG_X2);context=m.u.context_save();stack=m.stack;m.stack-=0x10000
    assert m.call(0x7739e4,packetObject)==0x68 and m.call(0x773a04,packetObject)==1
    sizes=m.call(0x773a0c,packetObject);assert m.read(sizes,'<h')[0]==6
    holder=m.call(0x10da60,packetObject);array=m.read(holder,'<Q')[0];m.put(view,'<Q',array)
    assert m.call(0x1b7030,view)==123456789 and m.call(0x1b2a28,view,4)==987654321
    m.put(key,'<B',2)
    for index,kind,expects_sender in [(1,0x49,False),(2,0x10,False),(3,0x43,True),(4,0x15,False),(5,0x4a,False)]:
        packet=array+72*index;m.put(view,'<Q',packet)
        assert m.call(0x1b7028,view)==kind
        assert bool(m.call(0x1b1844,packet,key))==expects_sender
        if expects_sender:assert m.call(0x1b7030,view)==123456789
    m.stack=stack;m.u.context_restore(context);pause=False;m.u.emu_start(trap,m.stop,count=1000000)
    assert m.u.reg_read(UC_ARM64_REG_PC)==m.stop and m.u.reg_read(UC_ARM64_REG_X0)==1 and sent==[True]
    m.put(view,'<Q',table);assert m.call(0x1b7030,view)==123456789 and m.call(0x1b2a28,view,4)==987654321
    m.call(0x799ed4,options)
    for index in range(6):m.call(0x772e7c,table+72*index)
    assert set(m.allocations)==m.frees
    return dict(native_sha256=NATIVE_SHA,original_send_wrapper='0x10d538',original_sdk_wrapper='0x10ea2c',
        SDK_this_adjustment=8,array_type=0x68,array_dimensions=1,packet_table_bytes=72,packet_count=6,
        original_senderless_types=[0x49,0x10,0x15,0x4a],load_ack_type=0x43,
        original_sender=123456789,unrelated_field=987654321,source_table_preserved=True,original_cleanup_all_buffers_freed=True,
        modeled=sorted(m.modeled),actual_socket_or_account_or_formation_access=False,physical_device_test=False)


if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
    result=json.dumps(check(a.binary,a.snapshot),indent=2)+'\n'
    if a.out:a.out.write_text(result)
    print(result)
