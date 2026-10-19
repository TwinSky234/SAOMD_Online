"""Execute the actual build555 Shop handler before/after the candidate in ARM64.
Mocks only its external party/offline/sound calls; never contacts a game server.
"""
import argparse,hashlib,itertools,json,re,struct,sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT.parent/'deps'))
from unicorn import Uc,UC_ARCH_ARM64,UC_MODE_ARM,UC_HOOK_CODE
from unicorn.arm64_const import *
PIN='482f1e6b243f4b732b76e3bbfdccabfe73f4d8a3b8e6250eb71d818dc09a0a58'

def patch_native_route(raw):
 if hashlib.sha256(raw).hexdigest()!=PIN:raise ValueError('Exact V42 native image required')
 source=(ROOT/'client/diamond_shop_entry.js').read_text(encoding='utf-8')
 words=lambda name:[int(v,16) for v in re.search(name+r'=\[([^]]+)\]',source)[1].split(',')]
 before=struct.pack('<5I',*words('DIAMOND_ENTRY_BEFORE'));after=struct.pack('<5I',*words('DIAMOND_ENTRY_AFTER'))
 if raw[0xb23908:0xb2391c]!=before:raise ValueError('Shop route mismatch')
 return raw[:0xb23908]+after+raw[0xb2391c:]

def validate(library):
 raw=library.read_bytes()
 if hashlib.sha256(raw).hexdigest()!=PIN:raise ValueError('Exact V42 native image required')
 source=(ROOT/'client/diamond_shop_entry.js').read_text(encoding='utf-8')
 words=lambda name:[int(v,16) for v in re.search(name+r'=\[([^]]+)\]',source)[1].split(',')]
 before=struct.pack('<5I',*words('DIAMOND_ENTRY_BEFORE'));after=struct.pack('<5I',*words('DIAMOND_ENTRY_AFTER'))
 assert raw[0xb23908:0xb2391c]==before
 assert patch_native_route(raw)[0xb23908:0xb2391c]==after
 def run(patched,kind,offline,party,missing):
  uc=Uc(UC_ARCH_ARM64,UC_MODE_ARM)
  uc.mem_map(0xb23000,0x1000);uc.mem_write(0xb23000,raw[0xb23000:0xb24000])
  if patched:uc.mem_write(0xb23908,after)
  uc.mem_map(0x20000000,0x10000);uc.mem_map(0x30000000,0x10000);uc.mem_map(0x40000000,0x1000)
  put=lambda addr,val:uc.mem_write(addr,struct.pack('<Q',val))
  put(0x20000000,0x20003000);put(0x20003000+0x548,0x40000000)
  put(0x20001020,0 if missing else 0x20002000);uc.mem_write(0x20002024,struct.pack('<I',kind))
  for reg,value in [(UC_ARM64_REG_X0,0x20000000),(UC_ARM64_REG_X1,0x20001000),(UC_ARM64_REG_SP,0x30008000),(UC_ARM64_REG_LR,0x40000000)]:uc.reg_write(reg,value)
  result=['blocked']
  calls={0xb238f0:1,0xb238f4:party,0xb23900:1,0xb23904:0 if kind==2 and not missing else offline,0xb23944:1,0xb2394c:1}
  def hook(u,pc,size,data):
   if pc in calls:u.reg_write(UC_ARM64_REG_X0,calls[pc]);u.reg_write(UC_ARM64_REG_PC,pc+4)
   elif pc==0xb23984:result[0]='diamond';u.emu_stop()
   elif pc==0xb23970:result[0]=f'scene:{u.reg_read(UC_ARM64_REG_W1)}:{u.reg_read(UC_ARM64_REG_W2)}';u.emu_stop()
   elif pc==0x40000000:u.emu_stop()
  uc.hook_add(UC_HOOK_CODE,hook);uc.emu_start(0xb238dc,0,count=200)
  assert uc.reg_read(UC_ARM64_REG_SP)==0x30008000
  return result[0]
 total=changes=0
 for kind,offline,party,missing in itertools.product([0,1,2,3,0xffffffff],[0,1,2,3],[0,1],[False,True]):
  old=run(False,kind,offline,party,missing);new=run(True,kind,offline,party,missing)
  desired='diamond' if kind==0 and not party and not missing else old
  assert new==desired,(kind,offline,party,missing,old,new,desired)
  changes+=old!=new;total+=1
 return {'nativeSha256':PIN,'actualArm64CasesPassed':total,'changedCases':changes,'scoutAndOtherRoutesPreserved':True,'nullPayloadAndPartyRestrictionsPreserved':True,'patchBytes':after.hex()}
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('library',type=Path);a=p.parse_args();print(json.dumps(validate(a.library),indent=2))
