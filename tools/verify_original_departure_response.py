"""Execute original response arguments and the Party start-phase branch.

Only external map decoding/singleton access is stubbed. No live quest proof.
"""
import argparse,hashlib,io,json,struct,sys
from pathlib import Path
p=argparse.ArgumentParser()
for name in ['game','deps','report']:p.add_argument('--'+name,type=Path,required=True)
a=p.parse_args();sys.path.insert(0,str(a.deps.resolve()))
from elftools.elf.elffile import ELFFile
from unicorn import Uc,UC_ARCH_ARM64,UC_MODE_ARM,UC_HOOK_CODE
from unicorn import arm64_const as R
raw=a.game.read_bytes();sha=hashlib.sha256(raw).hexdigest()
assert sha=='76c67502ba8fac19d931c11bbfeaa3bbbbf83ead826c5ba6670b2ffe2ec72b44'
elf=ELFFile(io.BytesIO(raw))
def machine():
 u=Uc(UC_ARCH_ARM64,UC_MODE_ARM)
 for s in elf.iter_segments():
  if s['p_type']=='PT_LOAD':
   start=s['p_vaddr']&~4095;end=(s['p_vaddr']+s['p_memsz']+4095)&~4095
   u.mem_map(start,end-start);u.mem_write(s['p_vaddr'],s.data())
 u.mem_map(0x50000000,0x10000);u.mem_map(0x70000000,0x10000)
 u.mem_write(0x2488dc8,struct.pack('<Q',0x5000f000))
 u.reg_write(R.UC_ARM64_REG_SP,0x70008000);u.reg_write(R.UC_ARM64_REG_X30,0x7000f100)
 return u
def q(u,at,v):u.mem_write(at,struct.pack('<Q',v))
def x(u,i):return u.reg_read(getattr(R,'UC_ARM64_REG_X'+str(i)))
def val(u,at,n=4):return int.from_bytes(u.mem_read(at,n),'little')
u=machine();closure=0x50000000;callback=closure+0x100;vt=closure+0x200;error=closure+0x300
q(u,closure+0x40,callback);q(u,callback,vt);q(u,vt+0x30,0x7000f000)
received=[]
def response(em,at,size,data):
 if at==0xfcff30:
  em.reg_write(R.UC_ARM64_REG_X0,0);em.reg_write(R.UC_ARM64_REG_PC,x(em,30))
 else:
  received.append({'nilProfile':val(em,x(em,1),8)==0,'success':val(em,x(em,2),1),'code':val(em,x(em,3)),'error':val(em,x(em,4))});em.emu_stop()
for at in [0xfcff30,0x7000f000]:u.hook_add(UC_HOOK_CODE,response,begin=at,end=at)
u.reg_write(R.UC_ARM64_REG_X0,closure);u.reg_write(R.UC_ARM64_REG_X2,closure+0x400);u.reg_write(R.UC_ARM64_REG_X3,error)
u.emu_start(0x1347988,0x7000f100,count=500)
assert received==[{'nilProfile':True,'success':1,'code':0,'error':0}]
cases=[]
for status,ok,payload in [(3,1,True),(1,1,True),(3,0,True),(3,1,False)]:
 u=machine();owner=0x50000000;event=owner+0x1000;resp=owner+0x2000;party=owner+0x3000;api=owner+0x4000
 q(u,event+0x20,resp);q(u,resp,owner+0x5000 if payload else 0);u.mem_write(resp+8,bytes([ok]));u.mem_write(party+0x30,bytes([status]))
 outcome=[]
 def branch(em,at,size,data):
  if at in [0xdce210,0xde563c]:
   em.reg_write(R.UC_ARM64_REG_X0,api if at==0xdce210 else party);em.reg_write(R.UC_ARM64_REG_PC,x(em,30))
  else:outcome.append(at);em.emu_stop()
 for at in [0xdce210,0xde563c,0xc9f280,0xc9f30c,0xc9f3c4,0xc9f490]:u.hook_add(UC_HOOK_CODE,branch,begin=at,end=at)
 u.reg_write(R.UC_ARM64_REG_X0,owner);u.reg_write(R.UC_ARM64_REG_X1,event)
 u.emu_start(0xc9f210,0x7000f100,count=300)
 phase=val(u,owner+0x483,1);assert phase==int(status==3 and ok==1 and payload)
 cases.append({'partyStatus':status,'success':ok,'hasPayload':payload,'originalStartPhase':phase})
report={'gameSha256':sha,'parser':'0x1347988','partyHandler':'0xc9f210','response':received[0],'cases':cases,
        'externalCallsStubbed':True,'liveBattleVerified':False}
a.report.write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2))
