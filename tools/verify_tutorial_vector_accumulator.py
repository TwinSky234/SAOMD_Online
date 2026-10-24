"""CPU proof for the fresh-only DummyDriver tutorial response accumulator."""
import argparse,hashlib,json,struct,re
from pathlib import Path
from elftools.elf.elffile import ELFFile
from capstone import Cs,CS_ARCH_ARM64,CS_MODE_ARM
from unicorn import Uc,UC_ARCH_ARM64,UC_MODE_ARM,UC_HOOK_CODE
from unicorn.arm64_const import *

def verify(path):
 with path.open('rb') as f:
  e=ELFFile(f);segs=[s for s in e.iter_segments() if s['p_type']=='PT_LOAD'];symbols={s.name:(s['st_value'],s['st_size']) for s in e.get_section_by_name('.symtab').iter_symbols()}
  u=Uc(UC_ARCH_ARM64,UC_MODE_ARM);u.mem_map(0,(max(s['p_vaddr']+s['p_memsz'] for s in segs)+4095)&~4095)
  for s in segs:u.mem_write(s['p_vaddr'],s.data())
  fn,size=symbols['sl_init_tutorial_vector'];instructions=list(Cs(CS_ARCH_ARM64,CS_MODE_ARM).disasm(bytes(u.mem_read(fn,size)),fn))
  # This callsite wrapper preserves integer registers and flags. Reject a
  # future helper that calls out, touches SIMD, or changes SP.
  for i in instructions:
   if i.mnemonic in ('bl','blr') or re.search(r'\b(?:sp|[qdsv][0-9]+)\b',i.op_str):raise ValueError('helper ABI changed')
 u.mem_map(0x10000000,0x10000);stack=0x10008000;header=stack+0x70;stop=0x10000000;thunk=stop+0x1000
 words=[]
 for r in range(0,18,2):words.append(0xa9bf0000|((r+1)<<10)|(31<<5)|r)
 words += [0xa9bf7bf2,0xd53b4210,0xa9bf7ff0,0x910483e0,0x2a1403e1]
 # Equivalent resolved-address load at the Frida writer boundary.
 assert fn<65536
 words += [0xd2800000|(fn<<5)|16,0xd63f0200,0xa8c17ff0,0xd51b4210,0xa8c17bf2]
 for r in range(16,-1,-2):words.append(0xa8c10000|((r+1)<<10)|(31<<5)|r)
 words += [0xd65f03c0]
 u.mem_write(thunk,struct.pack('<'+'I'*len(words),*words))
 regs=[UC_ARM64_REG_X0+i for i in range(29)]
 # Unicorn's X29/X30 identifiers are separate; X0..X28 are consecutive.
 def invoke(iteration,fresh,ready,initial):
  u.mem_write(symbols['fresh_eligible'][0],struct.pack('<I',fresh));u.mem_write(symbols['root_ready'][0],struct.pack('<I',ready))
  u.mem_write(header,struct.pack('<3Q',*initial))
  expected={reg:0xabc000+i*0x100 for i,reg in enumerate(regs)};expected[UC_ARM64_REG_X20]=iteration
  for reg,value in expected.items():u.reg_write(reg,value)
  u.reg_write(UC_ARM64_REG_X29,0x12340000);u.reg_write(UC_ARM64_REG_LR,stop);u.reg_write(UC_ARM64_REG_SP,stack);u.reg_write(UC_ARM64_REG_NZCV,0xa0000000)
  u.emu_start(thunk,stop,count=200)
  assert u.reg_read(UC_ARM64_REG_PC)==stop
  assert all(u.reg_read(reg)==value for reg,value in expected.items())
  assert u.reg_read(UC_ARM64_REG_X29)==0x12340000 and u.reg_read(UC_ARM64_REG_LR)==stop
  assert u.reg_read(UC_ARM64_REG_SP)==stack and u.reg_read(UC_ARM64_REG_NZCV)==0xa0000000
  return struct.unpack('<3Q',u.mem_read(header,24))
 for fresh,ready in [(0,0),(1,0),(0,1),(1,1)]:
  for iteration in (1,2,19):
   got=invoke(iteration,fresh,ready,(11,22,33));assert got==((11,22,33) if fresh and ready and iteration>1 else (0,0,0))
 # Simulated append boundary: only genuine cached rows 3 and 7 exist. Original
 # loop loses both before its final callback; repaired loop retains exactly two.
 rows=[];baseline=[];header_value=(0,0,0)
 for iteration in range(1,20):
  baseline=[]
  got=invoke(iteration,1,1,header_value)
  if got==(0,0,0):rows=[]
  if iteration in (3,7):rows.append(iteration);baseline.append(iteration)
  header_value=(0x10009000,0x10009000+16*len(rows),0x10009100) if rows else (0,0,0)
 assert baseline==[] and rows==[3,7]
 snapshot_cases=0
 if 'sl_restore_tutorial_snapshot' in symbols:
  calls=[]
  def boundary(cpu,at,size,user):
   if at in (stop+0x300,stop+0x400):
    calls.append('original' if at==stop+0x300 else 'diagnostic')
    cpu.reg_write(UC_ARM64_REG_PC,cpu.reg_read(UC_ARM64_REG_LR))
  u.hook_add(UC_HOOK_CODE,boundary)
  with path.open('rb') as f:
   e=ELFFile(f)
   for section in e.iter_sections():
    if section['sh_type']!='SHT_RELA':continue
    names=e.get_section(section['sh_link'])
    for row in section.iter_relocations():
     if row['r_info_sym'] and names.get_symbol(row['r_info_sym']).name=='__android_log_write':
      u.mem_write(row['r_offset'],struct.pack('<Q',stop+0x400))
  def call(name,x0):
   u.reg_write(UC_ARM64_REG_X0,x0);u.reg_write(UC_ARM64_REG_LR,stop);u.reg_write(UC_ARM64_REG_SP,stack)
   u.emu_start(symbols[name][0],stop,count=300)
   assert u.reg_read(UC_ARM64_REG_PC)==stop
   return u.reg_read(UC_ARM64_REG_X0)
  assert call('sl_configure_tutorial_snapshot',stop+0x300)==1
  assert call('sl_configure_tutorial_snapshot',stop+0x300)==0
  manager=stop+0x5000
  for fresh,ready in ((0,0),(1,0),(0,1),(1,1)):
   for empty in (True,False):
    u.mem_write(symbols['fresh_eligible'][0],struct.pack('<I',fresh));u.mem_write(symbols['root_ready'][0],struct.pack('<I',ready))
    image=bytearray(0x60);struct.pack_into('<Q',image,0x28,manager+0x30 if empty else manager+0x100)
    u.mem_write(manager,bytes(image));calls.clear();call('sl_restore_tutorial_snapshot',manager)
    assert calls==(['diagnostic'] if fresh and ready and empty else ['original'])
    assert bytes(u.mem_read(manager,len(image)))==bytes(image)
    snapshot_cases+=1
 return {'scope':'compiled-fresh-tutorial-vector-cpu-fixture','library_sha256':hashlib.sha256(path.read_bytes()).hexdigest(),'gate_cases':12,'empty_snapshot_gate_cases':snapshot_cases,'all_integer_registers_sp_lr_nzcv_preserved':True,'original_final_rows':baseline,'repaired_final_rows':rows,'native_tutorial_flags_written':False,'append_boundary':'fixture; original container constructor and delivery are not executed'}
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--library',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args();r=verify(a.library);a.output.write_text(json.dumps(r,indent=2)+'\n');print(json.dumps(r))

