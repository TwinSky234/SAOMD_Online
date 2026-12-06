"""Execute original iOS Photon connect/disconnect state callbacks, offline.

The Cocos event dispatcher is observed. No callback is fabricated, no socket
opens, and no real GameApi/account object is installed in the emulator.
"""
import argparse,hashlib,json,struct
from pathlib import Path
import lief
from unicorn import Uc,UC_ARCH_ARM64,UC_MODE_ARM,UC_HOOK_CODE,UC_HOOK_MEM_WRITE
from unicorn.arm64_const import UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X30,UC_ARM64_REG_SP,UC_ARM64_REG_PC

def check(binary):
    raw=binary.read_bytes();digest=hashlib.sha256(raw).hexdigest();assert digest=='30e8c558f98cb9aa59d932324c10f21e8349ecc051e716edbc0d7820f7dd1d3e'
    m=lief.MachO.parse(str(binary)).at(0);base=m.imagebase;cases=[]
    for name,function,status,previous,expected,early_stop in [
      ('connect_success',0x10dab0,0,2,3,False),('connect_error_state_prefix',0x10dab0,32767,2,9,True),
      ('disconnect_after_connect',0x10db98,0,3,9,False),('disconnect_after_room',0x10db98,0,5,9,False)]:
        u=Uc(UC_ARCH_ARM64,UC_MODE_ARM);end=max(s.virtual_address+s.virtual_size for s in m.segments);u.mem_map(base,(end-base+4095)&~4095)
        for segment in m.segments:
            if segment.file_size:u.mem_write(segment.virtual_address,raw[segment.file_offset:segment.file_offset+segment.file_size])
        heap,stack=0x6000000000,0x7000000000;u.mem_map(heap,4096);u.mem_map(stack,0x10000);owner=heap+0x100;stop=stack+0x100
        before=bytearray((i*7+3)%256 for i in range(0x330));before[0x298]=previous;before[0x323]=2
        u.mem_write(owner,bytes(before));events=[];writes=[]
        def memory(machine,access,address,size,value,_):
            if owner<=address<owner+len(before):writes.append((address-owner,size,value))
        def code(machine,address,size,_):
            if address==base+0xd2d8:
                p=machine.reg_read(UC_ARM64_REG_X0);event=list(machine.mem_read(p,3));events.append(event)
                # Error callback also reports through the game's event broker.
                # Stop after observing its original state transition, before
                # entering any broker/UI dependency. Report that scope clearly.
                if early_stop:machine.reg_write(UC_ARM64_REG_PC,stop)
                else:machine.reg_write(UC_ARM64_REG_PC,machine.reg_read(UC_ARM64_REG_X30))
        u.hook_add(UC_HOOK_MEM_WRITE,memory);u.hook_add(UC_HOOK_CODE,code)
        u.reg_write(UC_ARM64_REG_X0,owner);u.reg_write(UC_ARM64_REG_X1,status);u.reg_write(UC_ARM64_REG_SP,stack+0xf000);u.reg_write(UC_ARM64_REG_X30,stop)
        u.emu_start(base+function,stop,count=10000);assert u.reg_read(UC_ARM64_REG_PC)==stop
        after=bytes(u.mem_read(owner,len(before)));assert events==[[2,previous,expected]] and writes==[(0x298,1,expected)]
        preserved=bytearray(before);preserved[0x298]=expected;assert after==bytes(preserved)
        cases.append(dict(name=name,function=hex(function),native_event=events[0],writes=[dict(offset=hex(o),bytes=n,value=v) for o,n,v in writes],
          account_and_formation_objects_not_accessed=True,full_callback_return=not early_stop))
    return dict(native_sha256=digest,physical_device_test=False,network_attempted=False,modeled=['observe_cocos_custom_event_dispatch'],cases=cases)
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('--out',type=Path);a=p.parse_args();text=json.dumps(check(a.binary),indent=2)+'\n'
    if a.out:a.out.write_text(text)
    print(text)
