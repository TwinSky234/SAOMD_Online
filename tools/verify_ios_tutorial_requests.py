"""Execute original build609 GameApi tutorial request producers, without saves.

The driver boundary is observed instead of performing HTTP or native callbacks.
Original request map construction and closure construction/cleanup execute.
"""
import argparse,json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import UC_ARM64_REG_X0,UC_ARM64_REG_X3,UC_ARM64_REG_X4,UC_ARM64_REG_X5
from verify_ios_character_hydration import Machine,NATIVE_SHA

def check(binary,snapshot):
    m=Machine(binary,snapshot,None)
    m.put(m.base+0x1090768,'<Q',m.heap+0x9000)
    m.put(m.heap+0x9000,'<Q',0x17263548abcdef00)
    driver,table=m.heap+0xa000,m.heap+0xb000
    m.put(driver,'<Q',table);m.put(m.api+0x10,'<Q',driver);m.put(m.api+0x80,'<Q',100000001)
    for slot,rva in [(91,0x1df4a8),(93,0x1df4c8)]:m.put(table+slot*8,'<Q',m.base+rva)
    m.put(m.base+0x1559c70,'<QQQQf',0,0,0,0,1.0)
    seen=[]
    def observe(u,address,size,_):
        off=address-m.base
        if off not in (0x1df4a8,0x1df4c8):return
        assert u.reg_read(UC_ARM64_REG_X0)==driver
        assert u.reg_read(UC_ARM64_REG_X3)==100000001
        body=u.reg_read(UC_ARM64_REG_X4);container=u.reg_read(UC_ARM64_REG_X5)
        target=m.read(container+24,'<Q')[0];vtable=m.read(target,'<Q')[0]-m.base
        node=m.read(body+16,'<Q')[0];fields={}
        while node:
            assert len(fields)<3
            key=m.string_bytes(node+16).decode()
            value,tag=m.read(node+40,'<qi');assert tag in (2,3,4,5),(key,value,tag)
            fields[key]=value;node=m.read(node,'<Q')[0]
        kind=fields['tutorial_type']
        key='tutorial_version' if off==0x1df4a8 else 'step'
        assert set(fields)=={'tutorial_type',key};value=fields[key]
        record=dict(driver=hex(off),type=kind,field=key,value=value,callback_vtable=hex(vtable))
        if key=='tutorial_version':
            assert m.read(target+8,'<Q')[0]==m.api
            assert m.read(target+16,'<II')==(kind,value)
            record['captured_type_version_match']=True
        seen.append(record);m.finish_host()
    m.u.hook_add(UC_HOOK_CODE,observe)
    for kind in range(1,20):
        m.call(0x410578,m.api,kind,1)
        m.call(0x410748,m.api,kind,4)
        assert seen[-2]['callback_vtable']=='0x11bafa8' and seen[-2]['value']==1
        assert seen[-1]['callback_vtable']=='0x11bb028' and seen[-1]['value']==4
        assert seen[-2]['type']==seen[-1]['type']==kind
    assert len(seen)==38
    return dict(native_sha256=NATIVE_SHA,requests=seen,modeled=sorted(m.modeled|{'driver_boundary','dyld_stack_guard_binding'}),
                physical_device_test=False,account_or_formation_accessed=False)

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
    result=json.dumps(check(a.binary,a.snapshot),indent=2)+'\n'
    if a.out:a.out.write_text(result)
    print(result)
