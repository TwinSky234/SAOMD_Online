"""Execute actual appended ARM64 code against synthetic accounts, no device IO."""
import argparse,json,struct,sys
from pathlib import Path
def verify(profile):
 from unicorn import Uc,UC_ARCH_ARM64,UC_MODE_ARM
 from unicorn import arm64_const as registers
 from build_p44869_static_town_identity import branch
 base=0x10000000;api=0x50000000;owner=0x60000000;stack=0x70000000
 passed=[]
 for patch in profile['patches']:
  for label,publish,owner_ok,local,expected_local,wire in [
   ('not-published',False,True,1,1,100000000),
   ('mapped-min',True,True,1,1,100000000),
   ('mapped-max',True,True,1,1,2147483647),
   ('other-owner',True,False,1,1,100000001),
   ('owner-id-drift',True,True,1,2,100000001),
   ('zero-wire-id',True,True,1,1,0),
   ('64-bit-local-id',True,True,0x100000005,0x100000005,100000009),
   ('no-32-bit-truncation',True,True,0x100000005,5,100000009)]:
   uc=Uc(UC_ARCH_ARM64,UC_MODE_ARM);mapped=set()
   def put(a,value):
    first=a&~4095;last=(a+len(value)+4095)&~4095
    for page in range(first,last,4096):
     if page not in mapped:uc.mem_map(page,4096);mapped.add(page)
    uc.mem_write(a,value)
   site=base+patch['siteRva'];code=base+profile['codeRva'];record=base+profile['recordRva']
   put(site,bytes.fromhex(patch['patchedHex'])+b'\x1f\x20\x03\xd5')
   put(code,bytes.fromhex(profile['codeHex']))
   expected_vtable=base+profile['townVtableRva']
   data=struct.pack('<QQQ',expected_vtable if publish else 0,expected_local,wire if publish else 0)
   put(record,data);put(api,bytes(256));put(api+0x80,struct.pack('<Q',local))
   owner_data=struct.pack('<Q',expected_vtable if owner_ok else expected_vtable+0x100)
   put(owner,owner_data);put(stack,bytes(8192))
   regids=[getattr(registers,f'UC_ARM64_REG_X{i}') for i in range(31)]
   for i,reg in enumerate(regids):uc.reg_write(reg,0x10101010+i*0x1001)
   uc.reg_write(registers.UC_ARM64_REG_X19,owner);uc.reg_write(registers.UC_ARM64_REG_X21,api)
   uc.reg_write(registers.UC_ARM64_REG_SP,stack+4096);uc.reg_write(registers.UC_ARM64_REG_NZCV,0xa0000000)
   before=[uc.reg_read(reg) for reg in regids]
   uc.emu_start(site,site+4,count=128)
   target=patch['resultRegister'];want=wire if publish and owner_ok and local==expected_local and wire else local
   assert uc.reg_read(regids[target])==want,(target,label,'result')
   for i,reg in enumerate(regids):
    if i!=target:assert uc.reg_read(reg)==before[i],(target,label,'changed register',i)
   assert uc.reg_read(registers.UC_ARM64_REG_SP)==stack+4096,(target,label,'stack')
   assert uc.reg_read(registers.UC_ARM64_REG_NZCV)==0xa0000000,(target,label,'flags')
   assert uc.mem_read(api+0x80,8)==struct.pack('<Q',local),(target,label,'account mutation')
   assert uc.mem_read(owner,8)==owner_data,(target,label,'owner mutation')
   assert uc.mem_read(record,24)==data,(target,label,'record mutation')
   passed.append(f'x{target}:{label}')
 for source,target in [(0,1),(0,1<<27),(1<<28,0)]:
  try:branch(source,target)
  except ValueError:pass
  else:raise AssertionError('Unsafe branch accepted')
 return {'nativeSha256':profile['patchedSha256'],'arm64Cases':passed,
  'casesPassed':len(passed),'allOtherRegistersAndStackAndFlagsPreserved':True,
  'sourceAccountAndOwnerAndMappingUnmodified':True,'deviceTested':False}
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--profile',type=Path,required=True);p.add_argument('--deps',type=Path,required=True);p.add_argument('--report',type=Path,required=True);a=p.parse_args()
 sys.path.insert(0,str(a.deps.resolve()));result=verify(json.loads(a.profile.read_text()))
 a.report.write_text(json.dumps(result,indent=2)+'\n');print(json.dumps(result,indent=2))
