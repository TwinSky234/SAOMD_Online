"""Exercise actual ARM64 wrapper across every approved level at two load bases."""
import argparse,hashlib,json,struct,sys
from pathlib import Path
p=argparse.ArgumentParser(description=__doc__)
for n in ['library','profile','catalog','deps','report']:p.add_argument('--'+n,type=Path,required=True)
a=p.parse_args();sys.path.insert(0,str(a.deps.resolve()))
from unicorn import Uc,UC_ARCH_ARM64,UC_MODE_ARM,UC_HOOK_CODE
from unicorn import arm64_const as R
raw=a.library.read_bytes();pr=json.loads(a.profile.read_text());cat=json.loads(a.catalog.read_text())
assert hashlib.sha256(raw).hexdigest()==pr['patchedSha256']
code=bytes.fromhex(pr['wrapperHex']);assert raw[pr['wrapperRva']:pr['wrapperRva']+len(code)]==code
cases=0
for base in [0x10000000,0x60000000]:
 u=Uc(UC_ARCH_ARM64,UC_MODE_ARM);pages=set();party=0x90000000;stack=0xa0000000;level=party+0x1000;field=party+0x2000;api=party+0x3000
 def put(at,b):
  for pg in range(at&~4095,(at+len(b)+4095)&~4095,4096):
   if pg not in pages:u.mem_map(pg,4096);pages.add(pg)
  u.mem_write(at,b)
 for at in [pr['apiRva'],pr['lookupRva'],pr['setterRva'],pr['site']]:put(base+at,b'\xc0\x03\x5f\xd6')
 put(base+pr['wrapperRva'],code);put(stack-4096,bytes(4096));put(party,bytes(16384));put(base+pr['mappingRecordRva'],struct.pack('<QQQ',base,1,100000001))
 state={}
 def hook(uc,pc,size,data):
  if pc not in [base+pr['apiRva'],base+pr['lookupRva']]:return
  if pc==base+pr['lookupRva']:
   assert uc.reg_read(R.UC_ARM64_REG_X0)==api
   assert uc.reg_read(R.UC_ARM64_REG_W1)==state['quest'] and uc.reg_read(R.UC_ARM64_REG_W2)==state['native']
  result=api if pc==base+pr['apiRva'] else 0 if state['missing'] else level
  # Original calls are allowed to clobber all volatile registers.
  for i in range(19):uc.reg_write(getattr(R,'UC_ARM64_REG_X'+str(i)),0xfeed0000+i)
  uc.reg_write(R.UC_ARM64_REG_X0,result);uc.reg_write(R.UC_ARM64_REG_PC,uc.reg_read(R.UC_ARM64_REG_X30))
 u.hook_add(UC_HOOK_CODE,hook)
 def run(q,native,difficulty,wire=100000001,missing=False,mismatch=False):
  global cases
  state.update(quest=q,native=native,missing=missing)
  put(party+0x334,struct.pack('<I',q));put(level,struct.pack('<IB',q+1 if mismatch else q,difficulty));put(base+pr['mappingRecordRva']+16,struct.pack('<Q',wire))
  saved={}
  for i in range(19,30):
   reg=getattr(R,'UC_ARM64_REG_X'+str(i));saved[reg]=party if i==19 else 0x12340000+i;u.reg_write(reg,saved[reg])
  u.reg_write(R.UC_ARM64_REG_SP,stack);u.reg_write(R.UC_ARM64_REG_X0,field);u.reg_write(R.UC_ARM64_REG_W1,native);u.reg_write(R.UC_ARM64_REG_X30,base+pr['site']+4)
  before=bytes(u.mem_read(party,16384));u.emu_start(base+pr['wrapperRva'],base+pr['setterRva'],count=100)
  expected=difficulty if wire and not missing and not mismatch and difficulty else native
  assert u.reg_read(R.UC_ARM64_REG_W1)==expected and u.reg_read(R.UC_ARM64_REG_X0)==field
  assert u.reg_read(R.UC_ARM64_REG_X30)==base+pr['site']+4 and u.reg_read(R.UC_ARM64_REG_SP)==stack
  assert all(u.reg_read(r)==v for r,v in saved.items()) and bytes(u.mem_read(party,16384))==before
  cases+=1
 for q,levels in cat['approved']:
  for d in levels:run(q,1,d)
 for kwargs in [{'wire':0},{'missing':True},{'mismatch':True},{}]:run(4202021,1,0 if not kwargs else 2,**kwargs)
result={'actualArm64Cases':cases,'catalogQuests':len(cat['approved']),'calleeSavedAndStackPreserved':True,'partyAndAccountUnmodified':True,'lookupStubbed':True,'deviceTested':False}
a.report.write_text(json.dumps(result,indent=2));print(json.dumps(result))
