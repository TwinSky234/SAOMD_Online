"""Reproduce the original name-layout null dereference from the Test45 IPS.

Runs original InputNameUI initialization through its first layout use. Cocos
base/director and the layout result are host boundaries; the successful case
proves control-flow continuation, not native CSB rendering or name submission.
"""
import argparse,json
from pathlib import Path
from unicorn import UC_HOOK_CODE, UcError
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine,NATIVE_SHA

def check(binary,snapshot):
 results=[]
 for available in (False,True):
  m=Machine(binary,snapshot,None)
  m.put(m.base+0x1090768,'<Q',m.heap+0x8000);m.put(m.heap+0x8000,'<Q',0x123456789abcdef0)
  ui,scale,window,node,table=[m.heap+x for x in (0x9000,0xa000,0xb000,0xc000,0xd000)]
  m.put(scale+0x40,'<ffB',1.,1.,0);m.put(window,'<ff',640.,1136.)
  m.put(node,'<Q',table);m.put(table+0x80,'<Q',m.base+0xd3f8)
  observed=[]
  def host(u,a,size,_):
   off=a-m.base
   if off==0xb0c810:u.reg_write(UC_ARM64_REG_X0,1)
   elif off==0x4678c0:u.reg_write(UC_ARM64_REG_X0,scale)
   elif off in (0x9ccc70,0x9cebc4):u.reg_write(UC_ARM64_REG_X0,window)
   elif off==0x15abd0:
    assert u.reg_read(UC_ARM64_REG_X0)==180001 and u.reg_read(UC_ARM64_REG_X1)==0
    observed.append('request-original-layout-180001');u.reg_write(UC_ARM64_REG_X0,node if available else 0)
   elif off==0xd3f8:
    assert u.reg_read(UC_ARM64_REG_X0)==node
    observed.append('original-layout-first-use');u.reg_write(UC_ARM64_REG_PC,m.stop);u.emu_stop();return
   else:return
   m.finish_host()
  m.u.hook_add(UC_HOOK_CODE,host)
  fault=None
  try:m.call(0x200524,ui)
  except AssertionError:
   fault=m.u.reg_read(UC_ARM64_REG_PC)-m.base
   if available or fault!=0x200598:raise
  assert observed==(['request-original-layout-180001','original-layout-first-use'] if available else ['request-original-layout-180001'])
  results.append({'layout_available':available,'fault_offset':hex(fault) if fault else None,'continued':available})
 return {'native_sha256':NATIVE_SHA,'cases':results,'modeled':['Cocos base initialization','director/window','layout result'],
         'rendering_verified':False,'accounts_or_formations_accessed':False}
if __name__=='__main__':
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path)
 a=p.parse_args();s=json.dumps(check(a.binary,a.snapshot),indent=2)+'\n'
 if a.out:a.out.write_text(s)
 print(s)
