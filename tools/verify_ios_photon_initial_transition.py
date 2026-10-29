"""Execute build609's first Network state transition without sockets or saves."""
import argparse,json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import UC_ARM64_REG_X0
from verify_ios_character_hydration import Machine,NATIVE_SHA

def check(binary,snapshot):
    m=Machine(binary,snapshot,None)
    network=m.heap+0x15000
    m.put(network+0x298,'<B',1)
    m.put(network+0x323,'<B',1)
    before=bytes(m.u.mem_read(m.api,0x700))
    events=[]
    def hook(u,address,size,_):
        if address==m.base+0xd2d8:
            events.append(bytes(u.mem_read(u.reg_read(UC_ARM64_REG_X0),3)).hex())
            m.finish_host()
    m.u.hook_add(UC_HOOK_CODE,hook)
    m.call(0x10d138,network)
    assert m.read(network+0x298,'<B')[0]==9
    assert events==['010109'],events
    # This is the real SDK constructor's store of disconnected state0.
    assert bytes(m.u.mem_read(m.base+0x7907b4,4))==bytes.fromhex('3fb301b9')
    assert before==bytes(m.u.mem_read(m.api,0x700))
    return dict(native_sha256=NATIVE_SHA,original_network_transition=[1,9],
        original_event_bytes=events,SDK_constructor_state=0,GameApi_unchanged=True,
        modeled=['event-dispatch boundary'],actual_network=False,actual_save_access=False)

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path)
    a=p.parse_args();text=json.dumps(check(a.binary,a.snapshot),indent=2)+'\n'
    if a.out:a.out.write_text(text)
    print(text)
