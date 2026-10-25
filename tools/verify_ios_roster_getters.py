"""Run original protected master/level getters without modeling either getter.

Synthetic encrypted storage exercises original checksum and XOR decoding. Only
the original tamper-abort call is intercepted; no game save or account is used.
"""
import argparse,hashlib,json,struct
from pathlib import Path
import lief
from unicorn import Uc,UC_ARCH_ARM64,UC_MODE_ARM,UC_HOOK_CODE
from unicorn.arm64_const import UC_ARM64_REG_X0,UC_ARM64_REG_X30,UC_ARM64_REG_SP,UC_ARM64_REG_PC
def check(binary):
    raw=binary.read_bytes();sha=hashlib.sha256(raw).hexdigest()
    assert sha=='30e8c558f98cb9aa59d932324c10f21e8349ecc051e716edbc0d7820f7dd1d3e'
    m=lief.MachO.parse(str(binary)).at(0);base=m.imagebase;reports=[]
    for offset,value,tampered in [(0x900c,35001,False),(0xcc74,80,False),(0xcc74,1,False),(0x900c,35001,True)]:
        u=Uc(UC_ARCH_ARM64,UC_MODE_ARM);end=max(s.virtual_address+s.virtual_size for s in m.segments)
        u.mem_map(base,(end-base+4095)&~4095)
        for s in m.segments:
            if s.file_size:u.mem_write(s.virtual_address,raw[s.file_offset:s.file_offset+s.file_size])
        heap,stack=0x6000000000,0x7000000000;u.mem_map(heap,0x1000);u.mem_map(stack,0x10000)
        obj,buffer=heap+0x100,heap+0x200;stop=stack+0x100
        key,word0,word1=0x13579bdf,0x1f2e3d4c,0xabcddcba
        checksum=key^word0^word1
        u.mem_write(buffer,struct.pack('<III',word0,word1,key^value))
        u.mem_write(obj,struct.pack('<QIIQQQ',buffer,checksum^(1 if tampered else 0),key,0,(~2)&((1<<64)-1),(~2)&((1<<64)-1)))
        before=bytes(u.mem_read(heap,0x1000));aborted=[]
        def hook(machine,address,size,_):
            if address==base+0xdafae4:
                assert machine.reg_read(UC_ARM64_REG_X0)==1;aborted.append(True);machine.emu_stop()
        u.hook_add(UC_HOOK_CODE,hook)
        u.reg_write(UC_ARM64_REG_X0,obj);u.reg_write(UC_ARM64_REG_SP,stack+0xf000);u.reg_write(UC_ARM64_REG_X30,stop)
        u.emu_start(base+offset,stop,count=1000)
        assert bool(aborted)==tampered
        if not tampered:assert u.reg_read(UC_ARM64_REG_PC)==stop and u.reg_read(UC_ARM64_REG_X0)==value
        assert bytes(u.mem_read(heap,0x1000))==before
        reports.append(dict(getter=hex(offset),expected=value,tampered=tampered,aborted=bool(aborted),storage_unchanged=True))
    return dict(native_sha256=sha,original_getters_executed=True,physical_device_test=False,cases=reports)
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
    result=json.dumps(check(a.binary),indent=2)+'\n'
    if a.out:a.out.write_text(result)
    print(result)
