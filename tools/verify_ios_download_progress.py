"""Execute build609 DownloadLayer progress decoding with synthetic asset events.

Only the two scene/UI sinks are observed instead of rendered. The ORIGINAL
callback reads event type, counts, percent and asset ID and decides visibility.
No asset event is fabricated in the device bridge, no HTTP/accounts are used.
"""
import argparse,hashlib,json,struct
from pathlib import Path
import lief
from unicorn import Uc,UC_ARCH_ARM64,UC_MODE_ARM,UC_HOOK_CODE
from unicorn.arm64_const import *
SHA='30e8c558f98cb9aa59d932324c10f21e8349ecc051e716edbc0d7820f7dd1d3e'
def check(binary):
    raw=binary.read_bytes();assert hashlib.sha256(raw).hexdigest()==SHA
    image=lief.MachO.parse(str(binary)).at(0);base=image.imagebase
    cases=[]
    for code,hidden,asset,expected in [(4,0,'missing/font',None),(5,0,'missing/font',True),(5,1,'missing/font',False),(5,1,'name-entry',True)]:
        u=Uc(UC_ARCH_ARM64,UC_MODE_ARM);end=max(s.virtual_address+s.virtual_size for s in image.segments)
        u.mem_map(base,(end-base+4095)&~4095)
        for s in image.segments:
            if s.file_size:u.mem_write(s.virtual_address,raw[s.file_offset:s.file_offset+s.file_size])
        heap,stack=0x6000000000,0x7000000000;u.mem_map(heap,4096);u.mem_map(stack,0x10000)
        layer,event,ui=heap+0x100,heap+0x500,heap+0x800;stop=stack+0x100;calls=[];recent=[]
        def string(p,value):
            data=value.encode();assert len(data)<=22;u.mem_write(p,data+bytes(23-len(data))+bytes([len(data)]))
        def text(p):
            data=bytes(u.mem_read(p,24));assert data[23]<23;return data[:data[23]]
        u.mem_write(layer+0x2d8,struct.pack('<Q',ui));u.mem_write(layer+0x2e8,bytes([hidden]))
        u.mem_write(event+0x40,struct.pack('<i',code));string(event+0x68,asset)
        u.mem_write(event+0x88,struct.pack('<f',25.0));u.mem_write(event+0x90,struct.pack('<ii',1,3))
        for offset,name in [(0x155b9f0,'name-entry'),(0x155ba08,'download-ui'),(0x155ba38,'font')]:string(base+offset,name)
        def hook(machine,address,size,_):
            off=address-base;recent.append(hex(off));recent[:]=recent[-20:]
            x0,x1,x2=[machine.reg_read(r) for r in [UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2]]
            if off==0x93c94:
                assert x0==ui;calls.append(dict(method=hex(off),visible=bool(x1)))
            elif off==0x939e8:
                assert x0==ui;p=struct.unpack('<f',struct.pack('<I',machine.reg_read(UC_ARM64_REG_S0)))[0]
                calls.append(dict(method=hex(off),completed=x1,total=x2,percent=p))
            elif off==0xdb0360:
                n=machine.reg_read(UC_ARM64_REG_X2);a,b=bytes(machine.mem_read(x0,n)),bytes(machine.mem_read(x1,n))
                machine.reg_write(UC_ARM64_REG_X0,((a>b)-(a<b))&((1<<64)-1))
            else:return
            machine.reg_write(UC_ARM64_REG_PC,machine.reg_read(UC_ARM64_REG_X30))
        u.hook_add(UC_HOOK_CODE,hook);u.reg_write(UC_ARM64_REG_X0,layer);u.reg_write(UC_ARM64_REG_X1,event)
        u.reg_write(UC_ARM64_REG_SP,stack+0xf000);u.reg_write(UC_ARM64_REG_X30,stop)
        try:u.emu_start(base+0x86538,stop,count=100000)
        except Exception as e:raise AssertionError(recent) from e
        assert u.reg_read(UC_ARM64_REG_PC)==stop
        target=[] if expected is None else [dict(method='0x93c94',visible=expected),dict(method='0x939e8',completed=1,total=3,percent=25.0)]
        assert calls==target,calls
        cases.append(dict(event_code=code,hidden_flag=hidden,asset=asset,calls=calls))
    return dict(native_sha256=SHA,original_progress_callback='0x86538',cases=cases,modeled=['observe original UI show/update','libc memcmp'],physical_device_test=False,account_or_formation_accessed=False)
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
    result=json.dumps(check(a.binary),indent=2)+'\n'
    if a.out:a.out.write_text(result)
    print(result)
