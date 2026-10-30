"""Run original build609 authentication parameter construction in Unicorn.

Native auth/string constructors, getter/setter and dictionary writes execute.
Host models allocation/libc, diagnostic string formatting and stops at the
OperationRequest constructor boundary; no peer/socket is used. Both the old
TOKEN-only bug and corrected USER_ID path are regression-tested.
"""
import sys,json
from pathlib import Path
sys.path.insert(0,'tools')
from verify_ios_character_hydration import Machine
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *

def check(binary,snapshot,setter):
    m=Machine(binary,snapshot,None);params={};values={};captured={};before=bytes(m.u.mem_read(m.api,0x700))
    def wide(p):
     ptr,cap,n=m.read(p+8,'<QII');assert n<=cap<=1024
     return bytes(m.u.mem_read(ptr,n*4)).decode('utf-32-le')
    def hook(u,at,size,_):
     x0,x1,x2=[u.reg_read(r) for r in [UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2]];off=at-m.base
     if off==0x772a78:u.reg_write(UC_ARM64_REG_X0,m.allocate(x0))
     elif off==0x772abc:pass
     elif off==0xdb0e64:
      n=0
      while m.read(x0+n*4,'<I')[0]:n+=1;assert n<1024
      u.reg_write(UC_ARM64_REG_X0,n)
     elif off==0xdb0e58:
      n=0
      while m.read(x1+n*4,'<I')[0]:n+=1;assert n<1024
      u.mem_write(x0,bytes(u.mem_read(x1,(n+1)*4)))
     elif off==0xdb0bc4:
      n=0
      while u.mem_read(x1+n,1)[0]:n+=1
      u.mem_write(x0,bytes(u.mem_read(x1,n+1)))
     elif off==0xdaf838:u.mem_write(x0,bytes(x1))
     elif off==0xdb0384:u.mem_write(x0,bytes([x1&255])*x2)
     elif off in (0x77b678,0x77b874,0x77d24c):
      if off==0x77b874:
       text=wide(x0).encode()+bytes(1);p=m.allocate(len(text));u.mem_write(p,text);u.reg_write(UC_ARM64_REG_X0,p)
      else:
       target=u.reg_read(UC_ARM64_REG_X8) if off==0x77d24c else x0
       if off==0x77b678:
        n=0
        while u.mem_read(x1+n,1)[0]:n+=1;assert n<4096
        text=bytes(u.mem_read(x1,n)).decode('utf-8')
       else:text=''
       p=m.allocate((len(text)+1)*4);u.mem_write(p,text.encode('utf-32-le')+bytes(4));m.put(target,'<QQII',m.read(app,'<Q')[0],p,len(text),len(text))
     elif off==0x773720:
      if x2==0x73:values[x0]={'type':'string','value':wide(x1)}
      elif x2 in (0x62,0x6f):values[x0]={'type':hex(x2),'value':m.read(x1,'<B')[0]}
      return
     elif off==0x797d30:params[m.read(x1,'<B')[0]]=values.get(x2,{'unknown':hex(x2)});return
     elif off==0x776888:pass
     elif off==0x77d220:
      captured.update(opcode=x1,parameters=dict(params));u.reg_write(UC_ARM64_REG_PC,m.stop);return
     else:return
     m.finish_host()
    m.u.hook_add(UC_HOOK_CODE,hook)
    for off,addr in [(0x1090638,m.heap+0x3000),(0x10904b8,m.heap+0x4000)]:m.put(m.base+off,'<Q',addr)
    m.put(m.heap+0x4000,'<B',1)
    app,version,user,region,auth,peer=[m.heap+x for x in [0xa000,0xa100,0xa200,0xa300,0xb000,0xc000]]
    for i,(obj,text) in enumerate([(app,'9b037705-051b-4962-bb0a-0b18097520db'),(version,'saomd-p44869-private-town-dev-v4'),(user,'SAOMD-native-auth-probe'),(region,'asia')]):
     p=m.heap+0x20000+i*0x1000;m.u.mem_write(p,text.encode('utf-32-le')+bytes(4));m.call(0x77b67c,obj,p)
    m.call(0x7a08b4,auth);m.call(setter,auth,user)
    for r,v in [(UC_ARM64_REG_X4,auth),(UC_ARM64_REG_X5,0),(UC_ARM64_REG_X6,region)]:m.u.reg_write(r,v)
    m.call(0x79d750,peer,app,version,1)
    
    
    
    
    assert before==bytes(m.u.mem_read(m.api,0x700))
    return captured

if __name__=='__main__':
 import argparse
 p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
 old=check(a.binary,a.snapshot,0x7a0a68);new=check(a.binary,a.snapshot,0x7a0a98)
 assert old['opcode']==new['opcode']==230
 assert old['parameters']=={221:{'type':'string','value':'SAOMD-native-auth-probe'}}
 assert set(new['parameters'])=={224,220,210,225}
 assert new['parameters'][225]['value']=='SAOMD-native-auth-probe' and new['parameters'][210]['value']=='asia'
 assert new['parameters'][224]['value']=='9b037705-051b-4962-bb0a-0b18097520db'
 assert new['parameters'][220]['value']=='saomd-p44869-private-town-dev-v4'
 report=dict(original_setter_bug=old,corrected_user_id=new,actual_network=False,GameApi_unchanged=True,
  modeled=['allocation/libc','ASCII diagnostic strings','debug toString','OperationRequest boundary'],actual_account_or_formation_access=False)
 text=json.dumps(report,indent=2)+'\n'
 if a.out:a.out.write_text(text)
 print(text)
