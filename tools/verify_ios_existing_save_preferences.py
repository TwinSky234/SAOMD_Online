"""Execute build609's original preferences getter and legacy filename setup.

Objective-C/framework I/O and libc++ string imports are modeled; original native
control flow and selector references execute. No real app preferences or save
files are read or changed. This establishes backup sources, not full export.
"""
import argparse,json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine,NATIVE_SHA

def check(binary,snapshot):
    m=Machine(binary,snapshot,None);events=[];value=2;present=True
    def cstring(p):
        out=bytearray()
        while len(out)<4096:
            byte=m.u.mem_read(p+len(out),1)[0]
            if not byte:return out.decode()
            out.append(byte)
        raise AssertionError('Unbounded native string')
    def hook(u,address,size,_):
        off=address-m.base;x0=u.reg_read(UC_ARM64_REG_X0);x1=u.reg_read(UC_ARM64_REG_X1);x2=u.reg_read(UC_ARM64_REG_X2)
        if off==0xbba718:
            # Missing legacy XML; normal preference retrieval still executes.
            u.reg_write(UC_ARM64_REG_X0,0);m.modeled.add('legacy_XML_absent')
        elif off==0xdae7a0:
            assert (x0,x1,x2)==(13,1,1);events.append('CachesDirectory=13');u.reg_write(UC_ARM64_REG_X0,m.heap+0x800)
            m.modeled.add('NSSearchPathForDirectoriesInDomains')
        elif off==0xdb0540:
            selector=cstring(x1);events.append(selector);result=None
            if selector=='objectAtIndex:':assert x2==0;result=m.heap+0x900
            elif selector=='UTF8String:':raise AssertionError('Unexpected selector')
            elif selector=='UTF8String':result=m.heap+0x1000;m.u.mem_write(result,b'/fixture/Library/Caches\0')
            elif selector=='standardUserDefaults':result=m.heap+0xa00
            elif selector=='stringWithUTF8String:':assert cstring(x2)=='OfflinePartyId';result=m.heap+0xb00
            elif selector=='objectForKey:':assert x0==m.heap+0xa00 and x2==m.heap+0xb00;result=m.heap+0xc00 if present else 0
            elif selector=='intValue':assert x0==m.heap+0xc00;result=value
            else:raise AssertionError(selector)
            u.reg_write(UC_ARM64_REG_X0,result);m.modeled.add('Objective_C_preferences_and_path_IO')
        elif off in (0xdaf01c,0xdaefec):
            text=cstring(x1).encode()
            if off==0xdaefec:text=m.string_bytes(x0)+text
            m.string(x0,text);m.modeled.add('libcxx_string_construct_append')
        else:return
        m.finish_host()
    m.u.hook_add(UC_HOOK_CODE,hook)
    m.call(0xbbb474)
    path=m.string_bytes(m.base+0x155bb10).decode();assert path=='/fixture/Library/Caches/UserDefault.xml',path
    m.u.mem_write(m.heap+0x2000,b'OfflinePartyId\0')
    original_events=list(events);cases=[]
    for present,value,fallback,expected in [(True,2,1,2),(True,7,1,7),(False,0,3,3)]:
        events.clear();result=m.call(0xbba954,m.heap+0x3000,m.heap+0x2000,fallback)
        assert result==expected and 'standardUserDefaults' in events and 'objectForKey:' in events
        assert ('intValue' in events)==present
        cases.append(dict(stored=present,stored_value=value,fallback=fallback,returned=result,selectors=list(events)))
    return dict(native_sha256=NATIVE_SHA,original_getter='0xbba954',legacy_path_setup='0xbbb474',
        legacy_filename=path,path_selectors=original_events,cases=cases,modeled=sorted(m.modeled),
        physical_device_test=False,actual_preferences_or_save_accessed=False,complete_account_export=False)
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
    text=json.dumps(check(a.binary,a.snapshot),indent=2)+'\n'
    if a.out:a.out.write_text(text)
    print(text)
