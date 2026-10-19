"""Execute the compiled ARM64 JNI handoff state machine on synthetic memory."""
import argparse,hashlib,io,json,struct,sys
from pathlib import Path

def verify(raw):
 from elftools.elf.elffile import ELFFile
 from unicorn import Uc,UC_ARCH_ARM64,UC_MODE_ARM,UC_HOOK_CODE
 from unicorn.arm64_const import UC_ARM64_REG_X0,UC_ARM64_REG_X30,UC_ARM64_REG_SP,UC_ARM64_REG_PC,UC_ARM64_REG_S0,UC_ARM64_REG_S1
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
  write(fake+0x80,bytes.fromhex('c0035fd6'))
  def copy_memory(emu,address,size,context):
   dest=emu.reg_read(UC_ARM64_REG_X0);source=emu.reg_read(UC_ARM64_REG_X0+1);length=emu.reg_read(UC_ARM64_REG_X0+2)
   assert length<=4096
   emu.mem_write(dest,bytes(emu.mem_read(source,length)))
  uc.hook_add(UC_HOOK_CODE,copy_memory,begin=fake+0x80,end=fake+0x80)
  for name in ['.rela.dyn','.rela.plt']:
   section=elf.get_section_by_name(name)
   if section is None:continue
   table=elf.get_section(section['sh_link'])
   for relocation in section.iter_relocations():
    kind=relocation['r_info_type'];addend=relocation['r_addend']
    if kind==1027:value=base+addend
    elif kind in [257,1025,1026]:
     symbol=table.get_symbol(relocation['r_info_sym']);value=base+symbol['st_value']+addend if symbol['st_value'] else fake+0x80 if symbol.name=='memcpy' else fake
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
 # Execute the complete compiled frame pump with explicit host/guest roles.
 # A guest must receive setter(0) AND still connect/update; repeated frames
 # must not reconnect. This catches the old unconditional setter(1) defect.
 uc,write,call=machine();party=0x50000200;vt=0x50001000
 targets=[fake+0x400+i*0x10 for i in range(4)];events=[]
 for target in targets:write(target,bytes.fromhex('c0035fd6'))
 write(party,struct.pack('<Q',vt));write(vt+31*8,struct.pack('<Q',targets[1]))
 def frame_call(emu,address,size,context):
  kind=targets.index(address);events.append((kind,emu.reg_read(UC_ARM64_REG_X0),emu.reg_read(UC_ARM64_REG_X0+1)))
 uc.hook_add(UC_HOOK_CODE,frame_call,begin=targets[0],end=targets[-1])
 assert call('st_configure',targets[0],targets[1],targets[2],targets[3],vt)==1
 assert call('st_request_role',party,2)==0
 for host in [0,1,0]:
  call('st_retire',party);events.clear()
  assert call('st_request_role',party,host)==1
  call('st_frame',0x1234,0x5678)
  setters=[event for event in events if event[0]==2]
  assert len(setters)==1 and setters[0][1:]==(party,host)
  assert sum(event[0]==3 for event in events)==1
  assert sum(event[0]==1 for event in events)==1
  call('st_frame',0x1234,0x5678)
  assert sum(event[0]==2 for event in events)==1
  assert sum(event[0]==3 for event in events)==1
  assert sum(event[0]==1 for event in events)==2
 passed.append({'compiledFrameRoles':[0,1,0],'guestConnectsAndUpdates':True,'repeatDoesNotReconnect':True})
 # Execute the actual compiled input wrappers, including AArch64's separate
 # float registers, untouched Java references and both JNI return types.
 input_checked=[]
 if 'st_configure_renderer_input' in symbols:
  uc,write,call=machine();target=fake+0x400
  write(target,bytes.fromhex('c0035fd6'));observed=[];returned=[1]
  def capture(emu,address,size,context):
   observed.append(([emu.reg_read(UC_ARM64_REG_X0+i) for i in range(5)],
     [emu.reg_read(UC_ARM64_REG_S0),emu.reg_read(UC_ARM64_REG_S1)]))
   emu.reg_write(UC_ARM64_REG_X0,returned[0])
  uc.hook_add(UC_HOOK_CODE,capture,begin=target,end=target)
  assert call('st_configure_renderer_input',0,*([target]*7))==0
  assert call('st_configure_renderer_input',*([target]*8))==1
  assert call('st_configure_renderer_input',*([target]*8))==0
  for env_arg in [0x50004300,0x50004400]:
   for name in ['st_touch_begin','st_touch_end']:
    uc.reg_write(UC_ARM64_REG_S0,0xc2f78000);uc.reg_write(UC_ARM64_REG_S1,0x447a1000)
    call(name,env_arg,0x60000300,37)
    regs,floats=observed[-1]
    assert regs[:3]==[env_arg,0x60000300,37] and floats==[0xc2f78000,0x447a1000]
   for name in ['st_touch_move','st_touch_cancel']:
    call(name,env_arg,0x60000300,0x61000000,0x62000000,0x63000000)
    assert observed[-1][0]==[env_arg,0x60000300,0x61000000,0x62000000,0x63000000]
   for result in [0,1]:
    returned[0]=result
    assert call('st_key',env_arg,0x60000300,4,1)==result
    assert observed[-1][0][:4]==[env_arg,0x60000300,4,1]
   call('st_insert',env_arg,0x60000300,0x64000000)
   assert observed[-1][0][:3]==[env_arg,0x60000300,0x64000000]
   for text_ref in [0,0x65000000]:
    returned[0]=text_ref;assert call('st_content',env_arg,0x60000300)==text_ref
    assert observed[-1][0][:2]==[env_arg,0x60000300]
   call('st_delete',env_arg,0x60000300)
   assert observed[-1][0][:2]==[env_arg,0x60000300]
  input_checked=['touch-float-registers','touch-array-references','boolean-return','string-reference-return','current-thread-environment','reject-partial-or-repeat-configuration']
  # Read the real compiled RegisterNatives table through a synthetic JNI vtable.
  # This catches wrong method signatures/counts independently of JS fixtures.
  uc,write,call=machine();registered=[]
  env_arg=0x50004000;table=0x50001000
  put=lambda at,n:write(at,struct.pack('<Q',n))
  put(env_arg,table)
  for index in [6,23,215,228]:
   address=fake+0x500+index*4;put(table+index*8,address);write(address,bytes.fromhex('c0035fd6'))
  def cstring(address):
   return bytes(uc.mem_read(address,128)).split(b'\0',1)[0].decode()
  def jni(emu,address,size,context):
   index=(address-fake-0x500)//4
   if index==6:
    assert cstring(emu.reg_read(UC_ARM64_REG_X0+1))=='org/cocos2dx/lib/Cocos2dxRenderer'
    emu.reg_write(UC_ARM64_REG_X0,0x60000300)
   elif index==215:
    assert emu.reg_read(UC_ARM64_REG_X0)==env_arg
    methods=emu.reg_read(UC_ARM64_REG_X0+2);count=emu.reg_read(UC_ARM64_REG_X0+3)
    for n in range(count):
     name,sig,fn=struct.unpack('<QQQ',bytes(uc.mem_read(methods+n*24,24)))
     assert base<=fn<base+0x100000
     registered.append((cstring(name),cstring(sig)))
    emu.reg_write(UC_ARM64_REG_X0,0)
   else:emu.reg_write(UC_ARM64_REG_X0,0)
  uc.hook_add(UC_HOOK_CODE,jni,begin=fake+0x500,end=fake+0x500+228*4)
  assert call('st_configure_passthrough',fake)==1
  assert call('st_configure_renderer_init',fake)==1
  assert call('st_configure_renderer_lifecycle',fake,fake,fake)==1
  assert call('st_configure_renderer_input',*([fake]*8))==1
  assert call('st_bind_renderer',env_arg)==1
  expected=[('nativeRender','()V'),('nativeInit','(II)V'),('nativeOnPause','()V'),('nativeOnResume','()V'),
    ('nativeOnSurfaceChanged','(II)V'),('nativeTouchesBegin','(IFF)V'),('nativeTouchesEnd','(IFF)V'),
    ('nativeTouchesMove','([I[F[F)V'),('nativeTouchesCancel','([I[F[F)V'),('nativeKeyEvent','(IZ)Z'),
    ('nativeInsertText','(Ljava/lang/String;)V'),('nativeGetContentText','()Ljava/lang/String;'),('nativeDeleteBackward','()V')]
  assert registered==expected
  input_checked.append('compiled-register-natives-13-exact-signatures')
 return {'bridgeSha256':hashlib.sha256(raw).hexdigest(),'compiledArm64Scenarios':passed,
  'compiledInputForwardingChecks':input_checked,
  'checks':'reject invalid/changing mapped IDs; wait for Java, Town, session and matching owners; publish only separate slot',
  'repeatedNativeInitForwardsCurrentEnvironmentTypeAndDimensions':True,
  'pauseResumeAndSurfaceChangeForwardCurrentArguments':True,
  'sourceAccountOwnerAndCharactersUnmodified':True,'deviceTested':False}

if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--library',type=Path,required=True);p.add_argument('--deps',type=Path,required=True);p.add_argument('--report',type=Path,required=True);a=p.parse_args()
 sys.path.insert(0,str(a.deps.resolve()));result=verify(a.library.read_bytes());a.report.write_text(json.dumps(result,indent=2)+'\n');print(json.dumps(result,indent=2))
