"""Execute the pinned quest/save quest_clear scalar-store boundary off-device."""
import argparse,hashlib,io,json,struct
from pathlib import Path
from elftools.elf.elffile import ELFFile
from unicorn import Uc,UC_ARCH_ARM64,UC_MODE_ARM,UC_HOOK_CODE
from unicorn.arm64_const import UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X8,UC_ARM64_REG_SP,UC_ARM64_REG_PC,UC_ARM64_REG_LR
SHA='16a644657ea2f563145cc84427fdef892720b61f034413e02d61ed23e03de3c6'
def verify(path):
 raw=path.read_bytes()
 if hashlib.sha256(raw).hexdigest()!=SHA:raise ValueError('pinned build555 engine required')
 e=ELFFile(io.BytesIO(raw))
 def read(a,n):
  for s in e.iter_segments():
   if s['p_type']=='PT_LOAD' and s['p_vaddr']<=a and a+n<=s['p_vaddr']+s['p_filesz']:
    o=a-s['p_vaddr']+s['p_offset'];return raw[o:o+n]
  raise ValueError('unmapped pinned range')
 assert read(0x1b82bc7,12)==b'quest_clear\0'
 assert read(0xd6bfe0,16).hex()=='9d912a94e803693968000036e02b45f9'
 rows=[]
 for value in (0,1,2,257):
  u=Uc(UC_ARCH_ARM64,UC_MODE_ARM)
  u.mem_map(0xd6b000,0x1000);u.mem_write(0xd6bfdc,read(0xd6bfdc,8));u.mem_map(0x1810000,0x1000);u.mem_map(0x10000000,0x10000)
  observed=[]
  def hook(cpu,at,size,user):
   if at==0x1810654:
    assert cpu.reg_read(UC_ARM64_REG_X0)==0x10000100
    observed.append(cpu.reg_read(UC_ARM64_REG_X1));cpu.reg_write(UC_ARM64_REG_PC,cpu.reg_read(UC_ARM64_REG_LR))
  u.hook_add(UC_HOOK_CODE,hook);u.reg_write(UC_ARM64_REG_X0,0x10000100);u.reg_write(UC_ARM64_REG_X8,value);u.reg_write(UC_ARM64_REG_SP,0x10008000)
  u.emu_start(0xd6bfdc,0xd6bfe4,count=20);assert observed==[value&255]
  rows.append({'serialized_input':value,'value_passed_to_original_scalar_setter':observed[0]})
 return {'scope':'pinned-quest-save-clear-field-cpu-fixture','engine_sha256':SHA,'json_key':'quest_clear','store_rva':'0xd6bfe0','old_unrelated_field':{'key':'clear_state','store_rva':'0xd636ec'},'cases':rows,'limits':['Protected-value decoding and full serialization are outside this small fixture.','Live positive quest_clear plus save and matching successful result must still be observed.'],'device_writes':0,'backend_writes':0}
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--engine',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args();v=verify(a.engine);a.output.write_text(json.dumps(v,indent=2)+'\n');print(json.dumps(v))
