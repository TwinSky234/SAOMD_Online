"""Execute original build555 party dispatcher against synthetic host/guest state."""
import argparse,hashlib,io,json,struct,sys
from pathlib import Path
p=argparse.ArgumentParser();p.add_argument('--game',type=Path,required=True);p.add_argument('--deps',type=Path,required=True);p.add_argument('--report',type=Path,required=True);a=p.parse_args();sys.path.insert(0,str(a.deps.resolve()))
from elftools.elf.elffile import ELFFile
from unicorn import Uc,UC_ARCH_ARM64,UC_MODE_ARM,UC_HOOK_CODE
from unicorn.arm64_const import UC_ARM64_REG_X0,UC_ARM64_REG_X30,UC_ARM64_REG_SP,UC_ARM64_REG_PC
raw=a.game.read_bytes()
if hashlib.sha256(raw).hexdigest()!='76c67502ba8fac19d931c11bbfeaa3bbbbf83ead826c5ba6670b2ffe2ec72b44':raise ValueError('Original build555 game required')
elf=ELFFile(io.BytesIO(raw));results=[]
for host in [0,1]:
 u=Uc(UC_ARCH_ARM64,UC_MODE_ARM);pages=set()
 def write(at,b):
  for page in range(at&~4095,(at+len(b)+4095)&~4095,4096):
   if page not in pages:u.mem_map(page,4096);pages.add(page)
  u.mem_write(at,b)
 for seg in elf.iter_segments():
  if seg['p_type']=='PT_LOAD':
   start=seg['p_vaddr']&~4095;end=(seg['p_vaddr']+seg['p_memsz']+4095)&~4095
   u.mem_map(start,end-start);pages.update(range(start,end,4096));u.mem_write(seg['p_vaddr'],seg.data())
 write(0x50000000,b'\0'*0x4000);write(0x70000000,b'\0'*0x4000)
 owner=0x50000000;context=0x50001000;api=0x50002000;guard=0x50003000;stop=0x70003000
 write(0x2488dc8,struct.pack('<Q',guard));write(owner+0x321,bytes([host]))
 calls=[]
 stubs={0xd5c188:context,0xd5ee40:0,0xd77180:0,0xdce210:api,0xca18dc:0}
 # Stop before the real SDK operation; all preceding dispatch instructions run.
 def hook(emu,at,size,data):
  if at in [0xc990f0,0xc99860]:calls.append('create' if at==0xc990f0 else 'join');emu.emu_stop()
  elif at in stubs:emu.reg_write(UC_ARM64_REG_X0,stubs[at]);emu.reg_write(UC_ARM64_REG_PC,emu.reg_read(UC_ARM64_REG_X30))
 for at in [*stubs,0xc990f0,0xc99860]:u.hook_add(UC_HOOK_CODE,hook,begin=at,end=at)
 u.reg_write(UC_ARM64_REG_X0,owner);u.reg_write(UC_ARM64_REG_SP,0x70002000);u.reg_write(UC_ARM64_REG_X30,stop)
 u.emu_start(0xc996f0,stop,count=10000)
 assert calls==(['create'] if host else ['join']),calls
 results.append({'nativeRole':host,'originalOperation':calls[0]})
# Execute the original host's auto-slot scan with a valid 3-player room.
# The network callback's slot preference is zero; the first empty slot wins.
from unicorn.arm64_const import UC_ARM64_REG_X19,UC_ARM64_REG_W23
u.reg_write(UC_ARM64_REG_X19,owner);write(owner+0x328,struct.pack('<I',3))
slot_results=[]
for occupied,expected in [([100000001,0,0],2),([100000001,100000000,0],3)]:
 for index,uid in enumerate(occupied):write(owner+0x3b8+index*24,struct.pack('<Q',uid))
 u.emu_start(0xca1054,0xca10ac,count=1000)
 selected=u.reg_read(UC_ARM64_REG_W23);assert selected==expected
 slot_results.append({'occupied':occupied,'originalSelectedSlot':selected})
r={'gameSha256':hashlib.sha256(raw).hexdigest(),'originalDispatcher':hex(0xc996f0),'originalPredicate':hex(0xc8c7f0),'results':results,'originalAutoSlotCases':slot_results,'syntheticStateOnly':True,'sdkConnectionTested':False}
a.report.write_text(json.dumps(r,indent=2)+'\n');print(json.dumps(r,indent=2))
