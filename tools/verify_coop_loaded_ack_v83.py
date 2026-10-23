"""Execute the actual ARM64 redirect, with getter/context calls stubbed.

This proves ABI, alias selection and write bounds, not network delivery.
"""
import argparse, hashlib, io, json, struct, sys
from pathlib import Path

def main():
    p=argparse.ArgumentParser(description=__doc__)
    for n in ['library','profile','deps','report']: p.add_argument('--'+n,type=Path,required=True)
    a=p.parse_args(); sys.path.insert(0,str(a.deps.resolve()))
    from elftools.elf.elffile import ELFFile
    from unicorn import Uc,UC_ARCH_ARM64,UC_MODE_ARM,UC_HOOK_CODE,UC_HOOK_MEM_WRITE
    from unicorn import arm64_const as R
    raw=a.library.read_bytes(); pr=json.loads(a.profile.read_text(encoding='utf-8'))
    assert hashlib.sha256(raw).hexdigest()==pr['patchedSha256']
    e=ELFFile(io.BytesIO(raw))
    def data(at,n):
        s=next(s for s in e.iter_segments() if s['p_type']=='PT_LOAD' and s['p_vaddr']<=at and at+n<=s['p_vaddr']+s['p_filesz'])
        o=s['p_offset']+at-s['p_vaddr']; return raw[o:o+n]
    assert data(pr['site'],4).hex()==pr['entryHex']
    assert data(pr['wrapperRva'],len(bytes.fromhex(pr['wrapperHex']))).hex()==pr['wrapperHex']
    cases=[]
    for base in [0x10000000,0x60000000]:
      for multi in [0,1,2]:
       for native in [0,1,2]:
        for wire in [0,100000000,100000001]:
         for uid in [0,1,100000000,100000001,100000002,0x100000001]:
          u=Uc(UC_ARCH_ARM64,UC_MODE_ARM); pages=set(); ctx=0x90000000; stack=0xa0002000; stop=0xa0003000
          def put(at,b):
            for pg in range(at&~4095,(at+len(b)+4095)&~4095,4096):
                if pg not in pages: u.mem_map(pg,4096); pages.add(pg)
            u.mem_write(at,b)
          put(ctx,b'\0'*0x1000); put(ctx+0x2d1,bytes([multi])); put(stack-0x1000,b'\0'*8192)
          put(base+pr['recordRva'],struct.pack('<QQQ',base+0x2278c58,native,wire))
          put(base+pr['site'],data(pr['site'],4)); put(base+pr['wrapperRva'],bytes.fromhex(pr['wrapperHex']))
          calls=[]; writes=[]
          for name in ['uidRva','contextRva']: put(base+pr[name],bytes.fromhex('c0035fd6'))
          def stub(em,at,size,unused):
            calls.append(at); em.reg_write(R.UC_ARM64_REG_X0,uid if at==base+pr['uidRva'] else ctx)
            # Caller-saved registers really may be destroyed by either callee.
            for i in range(1,19): em.reg_write(getattr(R,'UC_ARM64_REG_X'+str(i)),0xbad000+i)
            em.reg_write(R.UC_ARM64_REG_PC,em.reg_read(R.UC_ARM64_REG_X30))
          for name in ['uidRva','contextRva']: u.hook_add(UC_HOOK_CODE,stub,begin=base+pr[name],end=base+pr[name])
          put(base+pr['resumeRva'],bytes.fromhex('1f2003d5')); reached=[]
          def finish(em,at,size,unused): reached.append(at); em.emu_stop()
          u.hook_add(UC_HOOK_CODE,finish,begin=base+pr['resumeRva'],end=base+pr['resumeRva'])
          u.hook_add(UC_HOOK_MEM_WRITE,lambda em,access,at,size,value,unused:writes.append((at,size)))
          regs={}
          for i in range(19,30):
            r=getattr(R,'UC_ARM64_REG_X'+str(i)); regs[r]=0x12340000+i; u.reg_write(r,regs[r])
          u.reg_write(R.UC_ARM64_REG_X0,0x98765432);u.reg_write(R.UC_ARM64_REG_X30,stop);u.reg_write(R.UC_ARM64_REG_SP,stack)
          u.emu_start(base+pr['site'],0,count=100)
          alias=multi==1 and native==1 and wire!=0 and uid==wire
          assert reached==[base+pr['resumeRva']]
          assert u.reg_read(R.UC_ARM64_REG_X0)==(1 if alias else uid)
          assert u.reg_read(R.UC_ARM64_REG_X30)==base+pr['resumeRva'] and u.reg_read(R.UC_ARM64_REG_SP)==stack
          assert all(u.reg_read(r)==v for r,v in regs.items())
          assert calls==[base+pr['uidRva'],base+pr['contextRva']]
          assert all(stack-16<=at and at+size<=stack for at,size in writes)
          cases.append(dict(base=hex(base),multiplayer=multi,native=native,wire=wire,received=uid,aliased=alias))
    report=dict(nativeSha256=pr['patchedSha256'],actualArm64Cases=len(cases),calleeSavedAndStackPreserved=True,onlyStackWritten=True,peerIdsPreserved=True,barrierBypassed=False,getterAndContextStubbed=True,deviceTested=False,cases=cases)
    a.report.write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8')
    print(json.dumps({k:v for k,v in report.items() if k!='cases'}))

if __name__=='__main__':main()
