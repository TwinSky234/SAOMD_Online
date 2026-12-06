"""Run the original synchronous result dispatcher, without the grant consumer.

Director/event sink and string copying are modeled. This checks the actual
borrowed GameApiEvent ABI and result identity stores, not physical UI playback.
"""
import argparse, hashlib, json, struct
from pathlib import Path
import lief
from unicorn import Uc, UC_ARCH_ARM64, UC_MODE_ARM, UC_HOOK_CODE
from unicorn.arm64_const import UC_ARM64_REG_X0, UC_ARM64_REG_X1, UC_ARM64_REG_X2, UC_ARM64_REG_X3, UC_ARM64_REG_X4, UC_ARM64_REG_X5, UC_ARM64_REG_X6, UC_ARM64_REG_X30, UC_ARM64_REG_SP, UC_ARM64_REG_PC
SHA='30e8c558f98cb9aa59d932324c10f21e8349ecc051e716edbc0d7820f7dd1d3e'
def check(path):
 raw=path.read_bytes();assert hashlib.sha256(raw).hexdigest()==SHA
 macho=lief.MachO.parse(str(path)).at(0);base=macho.imagebase
 u=Uc(UC_ARCH_ARM64,UC_MODE_ARM);end=max(s.virtual_address+s.virtual_size for s in macho.segments)
 u.mem_map(base,(end-base+4095)&~4095)
 for s in macho.segments:
  if s.file_size:u.mem_write(s.virtual_address,raw[s.file_offset:s.file_offset+s.file_size])
 # Verified original consumer copies callback id/countType (eight bytes) into
 # the parser-owned result+28. The recovery presenter uses these same fields.
 assert bytes(u.mem_read(base+0x43438c,8))==bytes.fromhex('e84241f8481700f9')
 nameptr=struct.unpack('<Q',u.mem_read(base+0x137e078,8))[0]
 assert bytes(u.mem_read(nameptr,80)).split(b'\0')[0]==b'GameApiEvent::drawLotteryEventName'
 heap,stack=0x6000000000,0x7000000000;u.mem_map(heap,0x10000);u.mem_map(stack,0x10000)
 event,result,message,director,sink=heap+0x100,heap+0x200,heap+0x300,heap+0x400,heap+0x500
 u.mem_write(base+0x1090768,struct.pack('<Q',heap+0x600)) # loader's stack guard binding
 u.mem_write(result+0x28,struct.pack('<II',4005,1));u.mem_write(director+0xb0,struct.pack('<Q',sink))
 before=bytes(u.mem_read(heap,0x10000));calls=[];last=[]
 def hook(m,address,size,data):
  off=address-base;last.append(hex(off));last[:]=last[-12:]
  x0,x1,x2=[m.reg_read(r) for r in (UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2)]
  if off==0xdaf088:
   assert x1==message;m.mem_write(x0,bytes(24));calls.append('message-copy')
  elif off==0x9ccc70:m.reg_write(UC_ARM64_REG_X0,director)
  elif off==0xb307ac:
   assert x0==sink and x1==event
   payload=bytes(m.mem_read(x2,48))
   assert struct.unpack_from('<Q',payload)[0]==result and payload[8]==1
   assert struct.unpack_from('<i',payload,40)[0]==200
   calls.append('synchronous-ui-event')
  else:return
  m.reg_write(UC_ARM64_REG_PC,m.reg_read(UC_ARM64_REG_X30))
 u.hook_add(UC_HOOK_CODE,hook);stop=stack+0x100
 for r,v in zip((UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2,UC_ARM64_REG_X3,UC_ARM64_REG_X4,UC_ARM64_REG_X5,UC_ARM64_REG_X6),(0,event,result,1,0,message,200)):u.reg_write(r,v)
 u.reg_write(UC_ARM64_REG_SP,stack+0xf000);u.reg_write(UC_ARM64_REG_X30,stop)
 try:u.emu_start(base+0x4026a4,stop,count=10000)
 except Exception as e:raise AssertionError((last,str(e))) from e
 assert u.reg_read(UC_ARM64_REG_PC)==stop and calls==['message-copy','synchronous-ui-event'],last
 assert bytes(u.mem_read(heap,0x10000))==before
 return dict(native_sha256=SHA,dispatcher='0x4026a4',event='GameApiEvent::drawLotteryEventName',
  defer=False,borrowed_result=True,grant_consumer_called=False,heap_unchanged=True,
  physical_device_test=False,modeled=['message string copy','Director singleton','UI event sink'])
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
 result=json.dumps(check(a.binary),indent=2)+'\n'
 if a.out:a.out.write_text(result)
 print(result)
