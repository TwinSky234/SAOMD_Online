"""Execute build609's weapon animation/result type selectors on original masters.

The animation's actual lookup path reproduces type1's null Item lookup for a
weapon master, then verifies type2 reads its original encrypted equipment text. Result UI
dispatch executes unchanged until its display boundary (rendering is modeled).
The original tutorial result handler and final-step table are also observed.
No phone, account, save, network or physical rendering is used.
"""
import argparse,json,hashlib
from pathlib import Path
from unicorn import UC_HOOK_CODE,UcError
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine,NATIVE_SHA

def verify(binary,snapshot,ipa,master_id=1300103):
 m=Machine(binary,snapshot,ipa);u=m.u
 item,result,ui,widget=m.heap+0x3000,m.heap+0x4000,m.heap+0xa000,m.heap+0xb000
 m.put(m.base+0x1090768,'<Q',m.heap+0x9000);m.put(m.heap+0x9000,'<Q',0x123456789abcdef0)
 m.put(result,'<QQQ',item,item+88,item+88)
 m.put(item,'<8i',master_id,1,0,2,1,1,3,0);m.put(item+32,'<BB',1,0)
 observed=[];phase=''
 def host(machine,address,size,_):
  off=address-m.base
  if phase=='result' and off==0x1f6800:m.finish_host()
  elif phase=='result' and off==0x1f7c70:
   # Borrowed first result item; original selector/map-copy still execute.
   m.put(machine.reg_read(UC_ARM64_REG_X0),'<QQQ',item,0,0);m.finish_host()
  elif phase=='result' and off in (0x1f51d8,0x1f59a4,0x1f6018,0x1f640c):
   observed.append((hex(off),machine.reg_read(UC_ARM64_REG_X1),machine.reg_read(UC_ARM64_REG_X2)))
   machine.reg_write(UC_ARM64_REG_PC,m.stop)
  elif phase=='animation' and off==0x345d7c:
   text=machine.reg_read(UC_ARM64_REG_X0);assert text
   length=m.read(text,'<I')[0];assert 0<length<1024
   observed.append(dict(bytes=length,sha256=hashlib.sha256(bytes(machine.mem_read(text+4,length))).hexdigest()))
   machine.reg_write(UC_ARM64_REG_PC,m.stop)
  elif phase=='guide' and off==0x4ba60c:
   assert machine.reg_read(UC_ARM64_REG_X0)==ui;m.finish_host()
  elif phase=='guide' and off==0x4fdba8:
   observed.append((machine.reg_read(UC_ARM64_REG_X0),machine.reg_read(UC_ARM64_REG_X1)))
   machine.reg_write(UC_ARM64_REG_PC,m.stop)
 u.hook_add(UC_HOOK_CODE,host)
 cases=[]
 for kind in (1,2):
  m.put(item+12,'<I',kind);observed.clear();phase='result'
  m.call(0x729e0c,ui,result)
  assert len(observed)==1 and observed[0][0]==('0x1f59a4' if kind==1 else '0x1f51d8')
  assert observed[0][1:]==(master_id,1)
  display=observed[0][0];observed.clear();phase='animation'
  for reg,value in [(UC_ARM64_REG_X19,widget),(UC_ARM64_REG_X22,item),(UC_ARM64_REG_X23,item+12),
                    (UC_ARM64_REG_X29,m.stack+0x1e000),(UC_ARM64_REG_SP,m.stack+0x1d000)]:u.reg_write(reg,value)
  failed=False
  try:u.emu_start(m.base+0x345bb0,m.stop,count=100000)
  except UcError:
   failed=True;assert kind==1 and u.reg_read(UC_ARM64_REG_PC)==m.base+0x345e38,m.last
  if kind==1:assert failed and not observed
  else:assert not failed and len(observed)==1 and observed[0]
  cases.append(dict(item_type=kind,result_display=display,animation_null_item_lookup=failed,
                    equipment_text=observed[0] if observed else None))
 phase='guide';observed.clear();m.call(0x263040,ui,0)
 assert observed==[(15,1)] # original result handler writes clear_state_15=true
 assert m.rva_read(0xedf25c+14*4,'<I')==(1,) # original type15 final step
 return dict(native_sha256=NATIVE_SHA,master_equipment_id=master_id,cases=cases,
             original_equipment_guide_clear_write=[15,1],original_final_step=1,
             masters=list(m.loaded.values()),modeled=sorted(m.modeled|{'borrowed first item','result display/render boundary','base result handler','preference write boundary'}),
             account_or_formation_accessed=False,physical_device_verified=False)

if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--ipa',type=Path,required=True);p.add_argument('--out',type=Path,required=True);a=p.parse_args()
 report=verify(a.binary,a.snapshot,a.ipa);a.out.write_text(json.dumps(report,indent=2)+'\n')
 print('PASS: original type1 reproduces null Item lookup; type2 selects Equipment display/text; original guide15 completion verified. Rendering not tested.')
