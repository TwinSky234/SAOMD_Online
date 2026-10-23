"""ARM64 entry/return proof; engine/context queries are explicit stubs."""
import argparse,hashlib,io,json,struct,sys
from pathlib import Path
p=argparse.ArgumentParser()
for n in ['library','profile','deps','report']:p.add_argument('--'+n,type=Path,required=True)
a=p.parse_args();sys.path.insert(0,str(a.deps.resolve()))
from elftools.elf.elffile import ELFFile
from unicorn import Uc,UC_ARCH_ARM64,UC_MODE_ARM,UC_HOOK_CODE
from unicorn import arm64_const as R
raw=a.library.read_bytes();pr=json.loads(a.profile.read_text());assert hashlib.sha256(raw).hexdigest()==pr['patchedSha256']
elf=ELFFile(io.BytesIO(raw))
def data(r,n):
 s=next(s for s in elf.iter_segments()if s['p_type']=='PT_LOAD'and s['p_vaddr']<=r<s['p_vaddr']+s['p_filesz']);o=s['p_offset']+r-s['p_vaddr'];return raw[o:o+n]
assert data(pr['site'],4).hex()==pr['entryHex']
cases=[]
for base in [0x10000000,0x60000000]:
 for multi in [0,1]:
  for wire in [0,100000001]:
   for actor in [0,0x90003000]:
    u=Uc(UC_ARCH_ARM64,UC_MODE_ARM);pages=set()
    def put(at,b):
     for page in range(at&~4095,(at+len(b)+4095)&~4095,4096):
      if page not in pages:u.mem_map(page,4096);pages.add(page)
     u.mem_write(at,b)
    ctx=0x90000000;engine=ctx+0x1000;stack=0xa0002000;stop=0xa0003000
    put(ctx,b'\0'*0x4000);put(ctx+0x2d1,bytes([multi]));put(stack-0x1000,b'\0'*8192)
    put(base+pr['recordRva'],struct.pack('<QQQ',base+0x2278c58,1,wire))
    put(base+pr['site'],bytes.fromhex(pr['entryHex'])+b'\x1f\x20\x03\xd5')
    put(base+pr['wrapperRva'],bytes.fromhex(pr['wrapperHex']))
    for name in ['contextRva','engineRva','localActorRva']:put(base+pr[name],b'\xc0\x03\x5f\xd6')
    def stub(em,at,size,unused):
     value=ctx if at==base+pr['contextRva']else engine if at==base+pr['engineRva']else actor
     em.reg_write(R.UC_ARM64_REG_X0,value);em.reg_write(R.UC_ARM64_REG_X1,0xdeadbeef)
     em.reg_write(R.UC_ARM64_REG_PC,em.reg_read(R.UC_ARM64_REG_X30))
    for name in ['contextRva','engineRva','localActorRva']:u.hook_add(UC_HOOK_CODE,stub,begin=base+pr[name],end=base+pr[name])
    reached=[]
    def finish(em,at,size,unused):reached.append(at);em.emu_stop()
    put(stop,b'\x1f\x20\x03\xd5')
    for at in [stop,base+pr['resumeRva']]:u.hook_add(UC_HOOK_CODE,finish,begin=at,end=at)
    regs={}
    for i in range(19,30):reg=getattr(R,'UC_ARM64_REG_X'+str(i));regs[reg]=0x12340000+i;u.reg_write(reg,regs[reg])
    u.reg_write(R.UC_ARM64_REG_X0,0x90002000);u.reg_write(R.UC_ARM64_REG_X1,1);u.reg_write(R.UC_ARM64_REG_X30,stop);u.reg_write(R.UC_ARM64_REG_SP,stack)
    u.emu_start(base+pr['site'],0,count=150)
    delayed=bool(multi and wire and not actor)
    assert reached==[stop if delayed else base+pr['resumeRva']]
    assert u.reg_read(R.UC_ARM64_REG_X0)==0x90002000 and u.reg_read(R.UC_ARM64_REG_X1)==1
    assert u.reg_read(R.UC_ARM64_REG_X30)==stop and all(u.reg_read(r)==v for r,v in regs.items())
    assert u.reg_read(R.UC_ARM64_REG_SP)==stack-(0 if delayed else 128)
    assert bytes(u.mem_read(ctx,0x4000))==bytes([0])*0x2d1+bytes([multi])+bytes([0])*(0x4000-0x2d2)
    cases.append({'base':hex(base),'multiplayer':bool(multi),'mappingReady':bool(wire),'localActorPresent':bool(actor),'uiDelayed':delayed})
result={'nativeSha256':pr['patchedSha256'],'actualArm64Cases':len(cases),'cases':cases,'argumentsAndReturnAddressPreserved':True,'originalPrologueReplayedOnResume':True,'actorAndAccountUnmodified':True,'engineAndContextQueriesStubbed':True,'deviceTested':False}
a.report.write_text(json.dumps(result,indent=2)+'\n');print(json.dumps({k:v for k,v in result.items()if k!='cases'}))
