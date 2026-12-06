"""Execute original update-Party parser and GameApi status acknowledgement.

Only event dispatch is observed. No room, Ready flag, party status, account,
formation, quest entitlement or SDK connection is manufactured by this test.
Synthetic Party status is the input to each positive/negative control.
"""
import argparse,json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine,NATIVE_SHA
from verify_ios_coop_host_party import native_map


def check(binary,snapshot):
    m=Machine(binary,snapshot,None)
    closure,functor,table,party,response=[m.heap+n for n in (0xa000,0xb000,0xc000,0xd000,0xe000)]
    m.put(closure+0x28,'<Q',functor);m.put(functor,'<QQB',table,m.api,3)
    trap=m.stack+0x300;m.put(table+48,'<Q',trap);m.put(response,'<i',0)
    assert m.rva_read(0x11b9b38+48,'<Q')[0]==m.base+0x42daec
    events=[];native=[]
    def hook(u,address,size,_):
        if address==trap:
            native.append(dict(party=m.read(u.reg_read(UC_ARM64_REG_X1),'<Q')[0],
                ok=bool(m.read(u.reg_read(UC_ARM64_REG_X2),'<B')[0]),
                code=m.read(u.reg_read(UC_ARM64_REG_X3),'<i')[0],response_value=m.read(u.reg_read(UC_ARM64_REG_X4),'<i')[0]))
            u.reg_write(UC_ARM64_REG_PC,m.base+0x42daec);return
        if address==m.base+0x3fc8c8:
            source=u.reg_read(UC_ARM64_REG_X1)
            m.string(u.reg_read(UC_ARM64_REG_X0),bytes(u.mem_read(source,256)).split(b'\0')[0])
        elif address==m.base+0x4026a4:
            data=u.reg_read(UC_ARM64_REG_X2)
            events.append(dict(name=m.string_bytes(u.reg_read(UC_ARM64_REG_X1)).decode(),
                ok=bool(u.reg_read(UC_ARM64_REG_X3)),code=m.read(data,'<i')[0] if data else None,response_value=u.reg_read(UC_ARM64_REG_X6)))
        else:return
        m.modeled.add('original_event_observation_without_scene_dispatch');m.finish_host()
    m.u.hook_add(UC_HOOK_CODE,hook)
    root=native_map(m,dict(code=0));cases=[]
    for name,pointer,status,expected in [('depart_requested',party,3,True),('changed_status',party,1,False),('party_gone',0,3,False)]:
        m.put(m.api+0xb8,'<Q',pointer);m.put(party+0x30,'<B',status)
        before=bytes(m.u.mem_read(m.api,0x700));party_before=bytes(m.u.mem_read(party,0xd0))
        m.call(0x5b6110,closure,0,root,response)
        assert events[-1]['ok']==expected and events[-1]['response_value']==0
        assert native[-1]==dict(party=0,ok=True,code=0,response_value=0)
        assert bytes(m.u.mem_read(m.api,0x700))==before and bytes(m.u.mem_read(party,0xd0))==party_before
        cases.append(dict(case=name,event=events[-1]))
    return dict(native_sha256=NATIVE_SHA,parser='0x5b6110',native_consumer='0x42daec',cases=cases,
        original_party_and_GameApi_bytes_unchanged=True,live_ready_or_depart_hook_enabled=False,
        actual_network=False,actual_account_or_formation_access=False,physical_device_test=False)


if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
    text=json.dumps(check(a.binary,a.snapshot),indent=2)+'\n'
    if a.out:a.out.write_text(text)
    print(text)
