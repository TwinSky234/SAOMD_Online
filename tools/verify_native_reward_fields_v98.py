"""Verify three result JSON field stores by executing the actual ARM64 decoder.

Only ValueMap lookup and scalar conversion are stubbed. Does not prove server
roll rules, EXP distribution, wallet semantics, or eligibility to grant rewards.
"""
import argparse,hashlib,json,struct
from pathlib import Path
from elftools.elf.elffile import ELFFile
from unicorn import Uc,UC_ARCH_ARM64,UC_MODE_ARM,UC_HOOK_CODE
from unicorn.arm64_const import UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X19,UC_ARM64_REG_X24,UC_ARM64_REG_X25,UC_ARM64_REG_LR,UC_ARM64_REG_SP,UC_ARM64_REG_PC

FIELDS={'clear_user_exp':0x80,'clear_character_exp':0x84,'total_gold':0x88}
def verify(path,original=None):
 raw=path.read_bytes();assert hashlib.sha256(raw).hexdigest()=='16a644657ea2f563145cc84427fdef892720b61f034413e02d61ed23e03de3c6'
 with path.open('rb') as f:
  elf=ELFFile(f);segs=[dict(s.header) for s in elf.iter_segments() if s['p_type']=='PT_LOAD']
 def chunk(a,n):
  s=next(s for s in segs if s['p_vaddr']<=a and a+n<=s['p_vaddr']+s['p_filesz']);off=s['p_offset']+a-s['p_vaddr'];return raw[off:off+n]
 cases=[]
 for values in [(0,0,0),(60,228,1908)]:
  u=Uc(UC_ARCH_ARM64,UC_MODE_ARM)
  for page in (0x136a000,0x1c28000,0xb0e000,0x1811000):u.mem_map(page,0x1000)
  u.mem_write(0x136a778,chunk(0x136a778,0xcc));u.mem_write(0x1c28000,chunk(0x1c28000,0x1000));u.mem_map(0x10000000,0x100000)
  sp,target,map_ptr,node=0x10010000,0x10020000,0x10030000,0x10040000;sentinel=bytes([0xcc])*0x330;u.mem_write(target,sentinel)
  expected=dict(zip(FIELDS,values));observed=[]
  def hook(uc,address,_size,_data):
   if address==0xb0e504:
    assert uc.reg_read(UC_ARM64_REG_X0)==map_ptr
    key_ptr=uc.reg_read(UC_ARM64_REG_X1);length=uc.mem_read(key_ptr,1)[0]>>1;key=bytes(uc.mem_read(key_ptr+1,length)).decode()
    assert key in expected;observed.append(key);uc.mem_write(node+0x28,struct.pack('<I',expected[key]));uc.reg_write(UC_ARM64_REG_X0,node)
   elif address==0x1811144:
    p=uc.reg_read(UC_ARM64_REG_X0);assert p==node+0x28;uc.reg_write(UC_ARM64_REG_X0,struct.unpack('<I',uc.mem_read(p,4))[0])
   else:return
   uc.reg_write(UC_ARM64_REG_PC,uc.reg_read(UC_ARM64_REG_LR))
  u.hook_add(UC_HOOK_CODE,hook);u.reg_write(UC_ARM64_REG_SP,sp);u.reg_write(UC_ARM64_REG_X19,sp+0xd50);u.reg_write(UC_ARM64_REG_X24,target);u.reg_write(UC_ARM64_REG_X25,map_ptr)
  u.emu_start(0x136a778,0x136a844,count=200)
  actual=bytes(u.mem_read(target,0x330));assert observed==list(FIELDS)
  assert all(struct.unpack_from('<I',actual,off)[0]==expected[key] for key,off in FIELDS.items())
  assert actual[:0x80]==sentinel[:0x80] and actual[0x8c:]==sentinel[0x8c:]
  cases.append(expected)
 out={'verified_native_offsets':{k:hex(v) for k,v in FIELDS.items()},'cases':cases,'grant_authorized':False}
 if original:
  data=original.read_bytes();out['original_240_native_sha256']=hashlib.sha256(data).hexdigest();out['original_240_key_presence']={k:(b'\0'+k.encode()+b'\0') in data for k in FIELDS}
 return out
if __name__=='__main__':
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('elf',type=Path);p.add_argument('--original',type=Path);a=p.parse_args();print(json.dumps(verify(a.elf,a.original),indent=2))
