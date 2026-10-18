"""Execute the compiled ARM64 JNI handoff state machine on synthetic memory."""
import argparse,hashlib,io,json,struct,sys
from pathlib import Path

def verify(raw):
 from elftools.elf.elffile import ELFFile
 from unicorn import Uc,UC_ARCH_ARM64,UC_MODE_ARM
 from unicorn.arm64_const import UC_ARM64_REG_X0,UC_ARM64_REG_X30,UC_ARM64_REG_SP,UC_ARM64_REG_PC
 elf=ELFFile(io.BytesIO(raw));base=0x10000000;fake=0x90000000;stop=fake+0x100
 symbols={s.name:s['st_value'] for s in elf.get_section_by_name('.dynsym').iter_symbols() if s['st_value']}
 def machine():
  uc=Uc(UC_ARCH_ARM64,UC_MODE_ARM);pages=set()
  def write(address,data):
   for page in range(address&~4095,(address+len(data)+4095)&~4095,4096):
    if page not in pages:uc.mem_map(page,4096);pages.add(page)
   uc.mem_write(address,data)
  for segment in elf.iter_segments():
   if segment['p_type']=='PT_LOAD':write(base+segment['p_vaddr'],segment.data()+b'\0'*(segment['p_memsz']-segment['p_filesz']))
  write(fake,bytes.fromhex('c0035fd6')+b'\0'*4092)
  for name in ['.rela.dyn','.rela.plt']:
   section=elf.get_section_by_name(name)
   if section is None:continue
   table=elf.get_section(section['sh_link'])
   for relocation in section.iter_relocations():
    kind=relocation['r_info_type'];addend=relocation['r_addend']
    if kind==1027:value=base+addend
    elif kind in [257,1025,1026]:
     symbol=table.get_symbol(relocation['r_info_sym']);value=base+symbol['st_value']+addend if symbol['st_value'] else fake
    else:raise ValueError('Unexpected relocation '+str(kind))
    write(base+relocation['r_offset'],struct.pack('<Q',value))
  write(0x50000000,b'\0'*0x5000);write(0x70000000,b'\0'*8192)
  def call(name,*args):
   for index in range(8):uc.reg_write(UC_ARM64_REG_X0+index,args[index] if index<len(args) else 0)
   uc.reg_write(UC_ARM64_REG_SP,0x70001000);uc.reg_write(UC_ARM64_REG_X30,stop)
   uc.emu_start(base+symbols[name],stop,count=100000)
   if uc.reg_read(UC_ARM64_REG_PC)!=stop:raise AssertionError('Function did not return: '+name)
   return uc.reg_read(UC_ARM64_REG_X0)
  return uc,write,call
 passed=[]
 for numeric in [100000000,2147483647]:
  for order in ['callback-first','scene-first']:
   uc,write,call=machine();slot=0x50000000;global_api=0x50000100;owner=0x50000200;vtable=0x60000000
   # Synthetic nativeInit writes exactly the received JNI environment/type and
   # dimensions. Exercise repeated calls with a different current environment.
   write(fake+0x200,bytes.fromhex('020c0029010400f9c0035fd6'))
   assert call('st_configure_renderer_init',fake+0x200)==1
   write(fake+0x300,bytes.fromhex('010000f9c0035fd6'))
   assert call('st_configure_renderer_lifecycle',0,fake+0x300,fake+0x200)==0
   assert call('st_configure_renderer_lifecycle',fake+0x300,fake+0x300,fake+0x200)==1
   for name in ['st_pause','st_resume']:
    call(name,0x50004300,0x60000300)
    assert bytes(uc.mem_read(0x50004300,8))==struct.pack('<Q',0x60000300)
   call('st_surface_change',0x50004400,0x60000400,1080,1920)
   assert bytes(uc.mem_read(0x50004400,16))==struct.pack('<IIQ',1080,1920,0x60000400)
   for current_env,type_arg,width,height in [(0x50004000,0x60000100,640,960),(0x50004100,0x60000200,900,1600)]:
    call('st_init',current_env,type_arg,width,height)
    assert bytes(uc.mem_read(current_env,16))==struct.pack('<IIQ',width,height,type_arg)
   api=0x50001000;vector=0x50002000;row=0x50003000
   put=lambda at,n:write(at,struct.pack('<Q',n))
   assert call('st_accept_identity',numeric)==0
   assert call('st_configure_identity',slot,global_api,vtable)==1
   for invalid in [0,1,99999999,2147483648,0xffffffffffffffff]:assert call('st_accept_identity',invalid)==0
   assert call('st_publish_identity_if_ready')==0
   if order=='callback-first':
    assert call('st_accept_identity',numeric)==1
    assert call('st_publish_identity_if_ready')==0 and call('st_identity_status')==2
   assert call('st_configure_photon_region',fake,fake,fake)==1
   put(owner,vtable+8);assert call('st_track_photon',owner,vtable+8)==1
   assert call('st_publish_identity_if_ready')==0
   # Replace the wrong-type tracked candidate with a real Town candidate.
   call('st_retire',owner)
   put(owner,vtable);assert call('st_track_photon',owner,vtable)==1
   if order=='scene-first':assert call('st_accept_identity',numeric)==1
   assert call('st_publish_identity_if_ready')==0 and call('st_identity_status')==3
   put(global_api,api);put(api+0x80,1)
   assert call('st_publish_identity_if_ready')==0 and call('st_identity_status')==4
   put(api+0xe0,vector);put(api+0xe8,vector+8);put(vector,row);put(row+0x68,2)
   assert call('st_publish_identity_if_ready')==0 and call('st_identity_status')==4
   put(row+0x68,1)
   account_before=bytes(uc.mem_read(api,0xf0));owner_before=bytes(uc.mem_read(owner,8));row_before=bytes(uc.mem_read(row,0x70))
   assert call('st_accept_identity',numeric)==1
   assert call('st_accept_identity',numeric-1 if numeric>100000000 else numeric+1)==0
   assert call('st_publish_identity_if_ready')==1 and call('st_identity_status')==5
   assert bytes(uc.mem_read(slot,24))==struct.pack('<QQQ',vtable,1,numeric)
   assert call('st_identity_numeric')==numeric
   assert call('st_publish_identity_if_ready')==1
   assert bytes(uc.mem_read(api,0xf0))==account_before
   assert bytes(uc.mem_read(owner,8))==owner_before
   assert bytes(uc.mem_read(row,0x70))==row_before
   passed.append({'numericBoundary':'min' if numeric==100000000 else 'max','order':order})
 return {'bridgeSha256':hashlib.sha256(raw).hexdigest(),'compiledArm64Scenarios':passed,
  'checks':'reject invalid/changing mapped IDs; wait for Java, Town, session and matching owners; publish only separate slot',
  'repeatedNativeInitForwardsCurrentEnvironmentTypeAndDimensions':True,
  'pauseResumeAndSurfaceChangeForwardCurrentArguments':True,
  'sourceAccountOwnerAndCharactersUnmodified':True,'deviceTested':False}

if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--library',type=Path,required=True);p.add_argument('--deps',type=Path,required=True);p.add_argument('--report',type=Path,required=True);a=p.parse_args()
 sys.path.insert(0,str(a.deps.resolve()));result=verify(a.library.read_bytes());a.report.write_text(json.dumps(result,indent=2)+'\n');print(json.dumps(result,indent=2))
