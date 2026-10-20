"""Run original profile flag propagation and party backup lookup in ARM64.

Synthetic native records only; this does not prove live rendering or battles.
"""
import argparse, hashlib, io, json, struct, sys
from pathlib import Path
p=argparse.ArgumentParser()
for name in ['game','deps','report']: p.add_argument('--'+name,type=Path,required=True)
a=p.parse_args();sys.path.insert(0,str(a.deps.resolve()))
from elftools.elf.elffile import ELFFile
from unicorn import Uc,UC_ARCH_ARM64,UC_MODE_ARM
from unicorn import arm64_const as R
raw=a.game.read_bytes();sha=hashlib.sha256(raw).hexdigest()
assert sha=='76c67502ba8fac19d931c11bbfeaa3bbbbf83ead826c5ba6670b2ffe2ec72b44'
elf=ELFFile(io.BytesIO(raw));cases=[]
for flag,slot in [(0,2),(0,3),(1,2),(1,3),(1,4)]:
 u=Uc(UC_ARCH_ARM64,UC_MODE_ARM)
 for s in elf.iter_segments():
  if s['p_type']=='PT_LOAD':
   start=s['p_vaddr']&~4095;end=(s['p_vaddr']+s['p_memsz']+4095)&~4095
   u.mem_map(start,end-start);u.mem_write(s['p_vaddr'],s.data())
 u.mem_map(0x50000000,0x10000)
 profile=0x50000000;closure=profile+0x1000;stack=profile+0x2000
 node2=profile+0x3000;node3=profile+0x3100;char2=profile+0x4000;char3=profile+0x5000
 def q(at,value):u.mem_write(at,struct.pack('<Q',value))
 q(stack+0xf0,closure);u.mem_write(closure+0x50,bytes([flag]))
 u.reg_write(R.UC_ARM64_REG_SP,stack);u.reg_write(R.UC_ARM64_REG_X19,profile)
 u.emu_start(0x134a8f0,0x134a8fc,count=3)
 assert bytes(u.mem_read(profile+0xa8,1))==bytes([flag])
 q(profile+0x48,node2);q(profile+0x50,node2);q(node2+8,node3)
 q(node2+0x20,2);q(node2+0x28,char2);q(node3+0x20,3);q(node3+0x28,char3)
 q(stack+0x28,profile+0x50)
 u.reg_write(R.UC_ARM64_REG_X21,profile);u.reg_write(R.UC_ARM64_REG_W20,slot)
 u.emu_start(0x101abc4,0x101ac48,count=100)
 result=u.reg_read(R.UC_ARM64_REG_X25)
 expected=({2:char2,3:char3}.get(slot,0) if flag else 0)
 assert result==expected,(flag,slot,result,expected)
 cases.append({'requestBackupFlag':flag,'slot':slot,'found':bool(result)})
report={'gameSha256':sha,'parserFlagCopy':'0x134a8f0','originalPartyLookup':'0x101abc4',
        'cases':cases,'syntheticRecords':True,'liveRenderingVerified':False,'battleVerified':False}
a.report.write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2))
