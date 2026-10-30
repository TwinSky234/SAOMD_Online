"""Execute original host predicate, distinguishing random-name mode from role.

Synthetic memory only. GameContext singleton is modeled as an ordinary empty
context; original field reads and conditional branches run unchanged.
"""
import argparse,json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import UC_ARM64_REG_X0
from verify_ios_character_hydration import Machine,NATIVE_SHA

def check(binary,snapshot):
    m=Machine(binary,snapshot,None)
    network,context=m.heap+0xa000,m.heap+0xb000
    before=bytes(m.u.mem_read(m.api,0x700))
    def singleton(u,address,size,_):
        if address==m.base+0x10b3c:
            u.reg_write(UC_ARM64_REG_X0,context);m.finish_host()
    m.u.hook_add(UC_HOOK_CODE,singleton);rows=[]
    for host in (0,1):
        for mode in (0,1):
            m.put(network+0x321,'<BB',host,mode)
            state=bytes(m.u.mem_read(network,0x500))
            result=m.call(0x10e464,network)
            assert result==host and state==bytes(m.u.mem_read(network,0x500))
            rows.append(dict(host=host,name_generation=mode,result=result))
    assert before==bytes(m.u.mem_read(m.api,0x700))
    return dict(native_sha256=NATIVE_SHA,original_host_getter='0x10e464',
        host_byte='0x321',random_name_byte='0x322',cases=rows,
        native_network_and_GameApi_unchanged=True,
        modeled=['GameContext singleton boundary'],actual_account_or_formation_access=False)

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path)
    a=p.parse_args();text=json.dumps(check(a.binary,a.snapshot),indent=2)+'\n'
    if a.out:a.out.write_text(text)
    print(text)
