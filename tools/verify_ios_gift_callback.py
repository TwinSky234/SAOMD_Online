"""Execute pinned original build609 Gift GameApi callback and cleanup in Unicorn.

Real game instructions perform flag handling, old-record destruction and vector
copy. Only allocation/free, memcpy, event construction/dispatch are modeled.
This proves CPU behavior, not phone gameplay or network integration.
"""
import argparse
import hashlib
import json
from pathlib import Path
import struct
import lief
from unicorn import Uc, UC_ARCH_ARM64, UC_MODE_ARM, UC_HOOK_CODE
from unicorn.arm64_const import UC_ARM64_REG_X0, UC_ARM64_REG_X1, UC_ARM64_REG_X2, UC_ARM64_REG_X3, UC_ARM64_REG_X5, UC_ARM64_REG_X6, UC_ARM64_REG_X30, UC_ARM64_REG_SP, UC_ARM64_REG_PC


def check(path):
    raw = path.read_bytes()
    digest = hashlib.sha256(raw).hexdigest()
    assert digest == '30e8c558f98cb9aa59d932324c10f21e8349ecc051e716edbc0d7820f7dd1d3e'
    module = lief.MachO.parse(str(path)).at(0)
    results = []
    for success, count_only in [(True, False), (False, False), (True, True)]:
        u = Uc(UC_ARCH_ARM64, UC_MODE_ARM)
        base, heap, stack = module.imagebase, 0x200000000, 0x300000000
        end = max(s.virtual_address + s.virtual_size for s in module.segments)
        u.mem_map(base, (end - base + 0xfff) & ~0xfff)
        for seg in module.segments:
            if seg.file_size:
                u.mem_write(seg.virtual_address, raw[seg.file_offset:seg.file_offset + seg.file_size])
        u.mem_map(heap, 0x100000)
        u.mem_map(stack, 0x10000)
        api, closure, args, vector, records = heap, heap+0x2000, heap+0x3000, heap+0x4000, heap+0x5000
        old_record, old_text, old_vector = heap+0x6000, heap+0x6100, heap+0x6200
        allocations, frees, events = [], [], []
        cursor = heap + 0x10000
        def put(address, fmt, *values): u.mem_write(address, struct.pack(fmt,*values))
        def read(address, fmt): return struct.unpack(fmt,u.mem_read(address,struct.calcsize(fmt)))
        put(closure,'<QQIB',base+0x11ba448,api,0,count_only)
        put(api+0x624,'<I',99)
        put(api+0x628,'<QQQ',old_vector,old_vector+8,old_vector+8)
        put(old_vector,'<Q',old_record)
        put(old_record+24,'<QQQ',old_text,32,0x8000000000000040)
        put(vector,'<QQQ',vector+32,vector+48,vector+48)
        put(vector+32,'<QQ',records,records+64)
        put(records,'<I',41); put(records+8,'<B',3); put(records+16,'<I',201); put(records+52,'<i',5)
        put(records+64,'<I',42)
        put(args,'<QIB',vector,103,success)
        put(args+40,'<i',200 if success else -1)
        registers=[UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2,UC_ARM64_REG_X3,UC_ARM64_REG_X5]
        for reg,value in zip(registers,[closure,args,args+8,args+12,args+40]): u.reg_write(reg,value)
        # x4 is a const std::string&, not a pointer-to-pointer/value copy.
        from unicorn.arm64_const import UC_ARM64_REG_X4
        u.reg_write(UC_ARM64_REG_X4,args+16)
        stop=stack+0x100
        u.reg_write(UC_ARM64_REG_SP,stack+0xf000); u.reg_write(UC_ARM64_REG_X30,stop)

        def external(machine,address,size,_):
            nonlocal cursor
            offset=address-base
            if offset not in [0xdaf400,0xdaf40c,0xdaf3d0,0xdb036c,0x3fc8c8,0x4026a4]: return
            x0,x1,x2=[machine.reg_read(r) for r in [UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2]]
            if offset in [0xdaf400,0xdaf40c]:
                assert 0<x0<0x10000
                allocations.append((cursor,x0)); machine.reg_write(UC_ARM64_REG_X0,cursor)
                cursor+=(x0+15)&~15
            elif offset==0xdaf3d0:
                assert x0 not in frees, 'Double free'; frees.append(x0)
            elif offset==0xdb036c:
                assert x2<0x10000; machine.mem_write(x0,bytes(machine.mem_read(x1,x2)))
            elif offset==0x3fc8c8:
                machine.mem_write(x0,bytes(24))  # Event name is not under test.
            else:
                events.append(bool(machine.reg_read(UC_ARM64_REG_X3)))
                assert (machine.reg_read(UC_ARM64_REG_X6)&0xffffffff)==(200 if success else 0xffffffff)
            machine.reg_write(UC_ARM64_REG_PC,machine.reg_read(UC_ARM64_REG_X30))

        u.hook_add(UC_HOOK_CODE,external)
        u.emu_start(base+0x431594,stop,count=10000)
        assert u.reg_read(UC_ARM64_REG_PC)==stop, 'Original callback did not return'
        assert events==[success]
        if success and not count_only:
            assert read(api+0x624,'<I')==(103,)
            start,finish,_=read(api+0x628,'<QQQ')
            assert finish-start==16 and read(start,'<QQ')==(records,records+64)
            assert old_text in frees and old_record in frees
            # Invoke ORIGINAL GameApi clear; it must free each transferred64B
            # object, leave vector capacity intact and set end back to begin.
            u.reg_write(UC_ARM64_REG_X0,api); u.reg_write(UC_ARM64_REG_X30,stop)
            u.reg_write(UC_ARM64_REG_SP,stack+0xf000)
            u.emu_start(base+0x401358,stop,count=10000)
            assert u.reg_read(UC_ARM64_REG_PC)==stop
            assert records in frees and records+64 in frees
            assert read(api+0x628,'<QQ')[0]==read(api+0x628,'<QQ')[1]
        else:
            assert old_record not in frees and read(api+0x628,'<QQQ')==(old_vector,old_vector+8,old_vector+8)
            assert read(api+0x624,'<I')==((103,) if success else (99,))
        results.append(dict(success=success,count_only=count_only,events=events,original_callback_returned=True,
                            original_cleanup_verified=success and not count_only,modeled_allocations=len(allocations)))
    return dict(native_build=609,native_sha256=digest,callback='0x431594',cleanup='0x401358',
                record_bytes=64,description_offset=24,physical_device_test=False,cases=results)


if __name__=='__main__':
    parser=argparse.ArgumentParser(); parser.add_argument('binary',type=Path); parser.add_argument('--out',type=Path)
    args=parser.parse_args(); report=check(args.binary)
    text=json.dumps(report,indent=2)+'\n'
    if args.out: args.out.write_text(text)
    print(text)
