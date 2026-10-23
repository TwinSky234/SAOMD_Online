"""Execute the pinned game's actual ARM64 pointer-vector append in Unicorn.

Only external allocation, deallocation and memcpy are stubbed. This proves
pointer/capacity/old-buffer ownership behavior, not protected-item construction
or Android rendering behavior. Install pyelftools and unicorn to run.
"""
import argparse,hashlib,json,struct
from pathlib import Path
from elftools.elf.elffile import ELFFile
from unicorn import Uc,UC_ARCH_ARM64,UC_MODE_ARM,UC_HOOK_CODE
from unicorn.arm64_const import UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2,UC_ARM64_REG_LR,UC_ARM64_REG_SP,UC_ARM64_REG_PC

def verify(path):
 raw=path.read_bytes()
 assert hashlib.sha256(raw).hexdigest()=='16a644657ea2f563145cc84427fdef892720b61f034413e02d61ed23e03de3c6'
 with path.open('rb') as f:
  elf=ELFFile(f);seg=next(s for s in elf.iter_segments() if s['p_type']=='PT_LOAD' and s['p_vaddr']<=0xc8316c<s['p_vaddr']+s['p_filesz'])
  off=seg['p_offset']+0xc8316c-seg['p_vaddr'];code=raw[off:off+0xe8];copy_off=seg['p_offset']+0xe39058-seg['p_vaddr'];copy_code=raw[copy_off:copy_off+0x1c0]
 results=[]
 for mode,size,capacity in [('append',0,0),('append',1,1),('append',1,8),('append',3,3),('append',7,16),('copy',0,0),('copy',1,0),('copy',7,0)]:
  u=Uc(UC_ARCH_ARM64,UC_MODE_ARM);u.mem_map(0xc83000,0x1000);u.mem_write(0xc8316c,code)
  u.mem_map(0xe39000,0x1000);u.mem_write(0xe39058,copy_code)
  u.mem_map(0x970000,0x20000);u.mem_map(0x10000000,0x100000)
  descriptor,slot,old,arena,stop=0x10000100,0x10000200,0x10001000,0x10010000,0x10000300
  original=[0x10004000+i*64 for i in range(size)];added=0x10008000;freed=[];allocated=[]
  begin=old if capacity else 0
  u.mem_write(descriptor,struct.pack('<QQQ',begin,begin+size*8,begin+capacity*8) if mode=='append' else bytes(24))
  for i,p in enumerate(original):u.mem_write(old+i*8,struct.pack('<Q',p))
  u.mem_write(slot,struct.pack('<Q',added))
  def hook(uc,address,_size,_data):
   if address==0x97aeb0:
    n=uc.reg_read(UC_ARM64_REG_X0);assert 0<n<4096;allocated.append((arena,n));uc.reg_write(UC_ARM64_REG_X0,arena)
   elif address in (0x971a90,0x983a40):
    dest,src,n=(uc.reg_read(r) for r in [UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2]);uc.mem_write(dest,bytes(uc.mem_read(src,n)))
   elif address==0x97bf60:freed.append(uc.reg_read(UC_ARM64_REG_X0))
   elif address==stop:uc.emu_stop();return
   else:return
   uc.reg_write(UC_ARM64_REG_PC,uc.reg_read(UC_ARM64_REG_LR))
  u.hook_add(UC_HOOK_CODE,hook);u.reg_write(UC_ARM64_REG_X0,descriptor);u.reg_write(UC_ARM64_REG_X1,slot);u.reg_write(UC_ARM64_REG_LR,stop);u.reg_write(UC_ARM64_REG_SP,0x100f0000)
  if mode=='copy':u.reg_write(UC_ARM64_REG_X1,old);u.reg_write(UC_ARM64_REG_X2,old+size*8)
  u.emu_start(0xc8316c if mode=='append' else 0xe39058,stop,count=1000)
  b,e,c=struct.unpack('<QQQ',u.mem_read(descriptor,24));count=size+1 if mode=='append' else size;actual=list(struct.unpack('<'+'Q'*count,u.mem_read(b,count*8))) if count else []
  assert actual==(original+[added] if mode=='append' else original) and e-b==count*8 and c>=e
  assert freed==([old] if mode=='append' and capacity else []) and all(p not in freed for p in original+[added])
  assert len(allocated)==(1 if mode=='append' or size else 0)
  results.append({'mode':mode,'size':size,'capacity':capacity,'new_capacity':(c-b)//8,'old_buffer_freed':bool(freed),'item_objects_freed':False})
 return {'cases':results,'native_constructor_tested':False}

if __name__=='__main__':
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('elf',type=Path);print(json.dumps(verify(p.parse_args().elf),indent=2))
