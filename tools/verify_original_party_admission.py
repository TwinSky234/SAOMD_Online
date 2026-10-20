"""Execute the original host admission gate against synthetic Party records."""
import argparse,hashlib,io,json,struct,sys
from pathlib import Path
p=argparse.ArgumentParser();p.add_argument('--game',type=Path,required=True);p.add_argument('--deps',type=Path,required=True);p.add_argument('--report',type=Path,required=True);a=p.parse_args();sys.path.insert(0,str(a.deps.resolve()))
from elftools.elf.elffile import ELFFile
from unicorn import Uc,UC_ARCH_ARM64,UC_MODE_ARM,UC_HOOK_CODE
from unicorn.arm64_const import UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X3,UC_ARM64_REG_X30,UC_ARM64_REG_SP,UC_ARM64_REG_PC
raw=a.game.read_bytes();sha=hashlib.sha256(raw).hexdigest()
if sha!='76c67502ba8fac19d931c11bbfeaa3bbbbf83ead826c5ba6670b2ffe2ec72b44':raise ValueError('Pinned original build555 required')
elf=ELFFile(io.BytesIO(raw));cases=[]
for status in [None,0,1,2]:
 u=Uc(UC_ARCH_ARM64,UC_MODE_ARM)
 for s in elf.iter_segments():
  if s['p_type']=='PT_LOAD':
   start=s['p_vaddr']&~4095;end=(s['p_vaddr']+s['p_memsz']+4095)&~4095
   u.mem_map(start,end-start);u.mem_write(s['p_vaddr'],s.data())
 owner=0x50000000;api=owner+0x1000;party=owner+0x2000;guard=owner+0x3000;stop=0x70003000
 u.mem_map(owner,0x4000);u.mem_map(0x70000000,0x4000)
 u.mem_write(0x2488dc8,struct.pack('<Q',guard));u.mem_write(api+0x80,struct.pack('<Q',1))
 if status is not None:u.mem_write(party+0x30,bytes([status]))
 stubs={0xc8b630:0,0xc8b884:100000000,0xc8c7f0:1,0xdce210:api,0xde563c:party if status is not None else 0}
 reached=[]
 def hook(em,at,size,data):
  if at==0xca0d50:reached.append(at);em.emu_stop()
  elif at in stubs:em.reg_write(UC_ARM64_REG_X0,stubs[at]);em.reg_write(UC_ARM64_REG_PC,em.reg_read(UC_ARM64_REG_X30))
 for at in [*stubs,0xca0d50]:u.hook_add(UC_HOOK_CODE,hook,begin=at,end=at)
 u.reg_write(UC_ARM64_REG_X0,owner);u.reg_write(UC_ARM64_REG_X1,2);u.reg_write(UC_ARM64_REG_X3,owner+0x3800)
 u.reg_write(UC_ARM64_REG_SP,0x70002000);u.reg_write(UC_ARM64_REG_X30,stop)
 u.emu_start(0xca0cc8,stop,count=2000)
 assert bool(reached)==(status==1)
 cases.append({'partyRecordPresent':status is not None,'status':status,'reachedAdmission':bool(reached)})
r={'gameSha256':sha,'originalCallback':'0xca0cc8','pastPartyModelGate':'0xca0d50','cases':cases,'externalCallsStubbed':True,'liveAvatarRenderingProven':False}
a.report.write_text(json.dumps(r,indent=2)+'\n');print(json.dumps(r,indent=2))
