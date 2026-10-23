"""Execute the exact patched co-op BL and wrapper under ARM64 emulation."""
import argparse, hashlib, io, json, struct, sys
from pathlib import Path
p=argparse.ArgumentParser()
for n in ['library','profile','deps','report']:p.add_argument('--'+n,type=Path,required=True)
a=p.parse_args();sys.path.insert(0,str(a.deps.resolve()))
from unicorn import Uc,UC_ARCH_ARM64,UC_MODE_ARM
from unicorn import arm64_const as R
from elftools.elf.elffile import ELFFile
raw=a.library.read_bytes();profile=json.loads(a.profile.read_text())
assert hashlib.sha256(raw).hexdigest()==profile['patchedSha256']
elf=ELFFile(io.BytesIO(raw))
def data(r,n):
 s=next(s for s in elf.iter_segments() if s['p_type']=='PT_LOAD' and s['p_vaddr']<=r< s['p_vaddr']+s['p_filesz'])
 off=s['p_offset']+r-s['p_vaddr'];return raw[off:off+n]
assert data(profile['site'],4).hex()==profile['patchedHex']
assert data(profile['wrapperRva'],len(bytes.fromhex(profile['wrapperHex']))).hex()==profile['wrapperHex']
cases=[]
for base in [0x10000000,0x60000000]:
 for quest,difficulty,wire in [(4202021,1,100000001),(4202021,2,100000000),(4202021,0,100000000),(4202021,3,100000000),(4202022,1,100000001),(0,1,100000001),(4202021,1,0)]:
  u=Uc(UC_ARCH_ARM64,UC_MODE_ARM);pages=set()
  def put(at,b):
   for page in range(at&~4095,(at+len(b)+4095)&~4095,4096):
    if page not in pages:u.mem_map(page,4096);pages.add(page)
   u.mem_write(at,b)
  party=0x90000000;field=party+0x1000;record=base+profile['mappingRecordRva'];setter=base+profile['setterRva']
  put(party,b'\0'*8192);put(party+0x334,struct.pack('<I',quest));put(record,struct.pack('<QQQ',base+0x2278c58,1,wire))
  put(base+profile['site'],bytes.fromhex(profile['patchedHex']));put(base+profile['wrapperRva'],bytes.fromhex(profile['wrapperHex']));put(setter,b'\xc0\x03\x5f\xd6')
  before=bytes(u.mem_read(party,8192));mapping=bytes(u.mem_read(record,24))
  saved={}
  for i in range(19,30):
   reg=getattr(R,'UC_ARM64_REG_X'+str(i));value=party if i==19 else 0x12340000+i;saved[reg]=value;u.reg_write(reg,value)
  u.reg_write(R.UC_ARM64_REG_SP,0xa0000000);u.reg_write(R.UC_ARM64_REG_X0,field);u.reg_write(R.UC_ARM64_REG_W1,difficulty)
  u.emu_start(base+profile['site'],setter,count=80)
  expected=2 if quest==4202021 and difficulty==1 and wire else difficulty
  assert u.reg_read(R.UC_ARM64_REG_W1)==expected
  assert u.reg_read(R.UC_ARM64_REG_X0)==field and u.reg_read(R.UC_ARM64_REG_X30)==base+profile['site']+4
  assert all(u.reg_read(reg)==v for reg,v in saved.items()) and u.reg_read(R.UC_ARM64_REG_SP)==0xa0000000
  assert bytes(u.mem_read(party,8192))==before and bytes(u.mem_read(record,24))==mapping
  cases.append({'aslr':hex(base),'questId':quest,'difficulty':difficulty,'mappingReady':bool(wire),'setterArgument':expected})
result={'actualArm64Cases':len(cases),'cases':cases,'nativeSha256':profile['patchedSha256'],'originalSetterCalledByTailBranch':True,'calleeSavedRegistersAndStackPreserved':True,'partyAndMappingUnmodified':True,'setterBodyEmulated':False,'battleEntryVerified':False}
a.report.write_text(json.dumps(result,indent=2)+'\n');print(json.dumps({k:v for k,v in result.items() if k!='cases'}))
