"""Execute actual ARM64 Party callsites/helper/getter against synthetic SDK objects."""
import argparse,hashlib,json,struct,sys
from pathlib import Path
p=argparse.ArgumentParser();p.add_argument('--library',type=Path,required=True);p.add_argument('--profile',type=Path,required=True);p.add_argument('--deps',type=Path,required=True);p.add_argument('--report',type=Path,required=True);a=p.parse_args();sys.path.insert(0,str(a.deps.resolve()))
from unicorn import Uc,UC_ARCH_ARM64,UC_MODE_ARM,UC_HOOK_CODE
from unicorn import arm64_const as R
from elftools.elf.elffile import ELFFile
raw=a.library.read_bytes();profile=json.loads(a.profile.read_text());assert hashlib.sha256(raw).hexdigest()==profile['patchedSha256']
with a.library.open('rb')as f:
 e=ELFFile(f);segments=list(e.iter_segments())
 def data(r,n):
  s=next(s for s in segments if s['p_type']=='PT_LOAD'and s['p_vaddr']<=r<s['p_vaddr']+s['p_filesz']);o=s['p_offset']+r-s['p_vaddr'];return raw[o:o+n]
code=bytes.fromhex(profile['wrapperHex']);assert data(profile['wrapperRva'],len(code))==code
passed=[]
for base in [0x10000000,0x60000000]:
 for site in profile['sites']:
  for kind in ['own-heap','own-inline','peer','zero','not-ready','wrong-vtable','local64','no-data']:
   u=Uc(UC_ARCH_ARM64,UC_MODE_ARM);pages=set()
   def write(at,b):
    for page in range(at&~4095,(at+len(b)+4095)&~4095,4096):
     if page not in pages:u.mem_map(page,4096);pages.add(page)
    u.mem_write(at,b)
   call=base+site['rva'];end=call+4;getter=base+profile['getterRva'];record=base+profile['recordRva'];obj=0x90000000;payload=obj+0x100;stack=0xa0000000
   write(call,bytes.fromhex(site['patchedHex'])+bytes.fromhex('1f2003d5'));write(base+profile['wrapperRva'],code);write(getter,data(profile['getterRva'],48));write(obj,b'\0'*0x1000);write(stack,b'\0'*8192)
   wire=100000000;local=0x100000005 if kind=='local64'else 1
   original_value=100000001 if kind=='peer'else 0 if kind=='zero'else wire
   write(payload,struct.pack('<Q',original_value));write(obj+0x10,struct.pack('<Q',payload))
   expected=payload
   if kind=='own-inline':write(obj+0x10,b'\0'*8);write(obj+8,struct.pack('<Q',wire));expected=obj+8
   if kind=='no-data':write(obj+0x10,b'\0'*8);write(obj+0x28,b'\x2a');expected=0
   published=0 if kind=='not-ready'else wire;vt=base+profile['townVtableRva']+(8 if kind=='wrong-vtable'else 0)
   record_before=struct.pack('<QQQ',vt,local,published);write(record,record_before)
   regs={}
   for i in range(19,30):reg=getattr(R,f'UC_ARM64_REG_X{i}');regs[reg]=0x43210000+i;u.reg_write(reg,regs[reg])
   u.reg_write(R.UC_ARM64_REG_SP,stack+0x1000);u.reg_write(R.UC_ARM64_REG_X0,obj)
   before_obj=bytes(u.mem_read(obj,0x200));calls=[]
   u.hook_add(UC_HOOK_CODE,lambda em,pc,n,d:calls.append(pc),begin=getter,end=getter)
   u.emu_start(call,end,count=500)
   alias=kind in ['own-heap','own-inline','local64']
   result=u.reg_read(R.UC_ARM64_REG_X0);assert result==(record+8 if alias else expected),(kind,hex(result))
   assert calls==[getter]and u.reg_read(R.UC_ARM64_REG_SP)==stack+0x1000
   assert all(u.reg_read(reg)==value for reg,value in regs.items())
   assert bytes(u.mem_read(record,24))==record_before and bytes(u.mem_read(obj,0x200))==before_obj
   passed.append({'aslr':hex(base),'site':hex(site['rva']),'case':kind,'aliased':alias})
report={'nativeSha256':profile['patchedSha256'],'actualArm64Cases':len(passed),'cases':passed,'originalGetterExecutedExactlyOnce':True,'calleeSavedRegistersAndStackPreserved':True,'sdkObjectsAndMappingUnmodified':True,'deviceTested':False}
a.report.write_text(json.dumps(report,indent=2)+'\n');print(json.dumps({k:v for k,v in report.items()if k!='cases'},indent=2))
