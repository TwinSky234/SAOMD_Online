"""Run original DownloadLayer enter/exit and callback ownership without a scene.

Only superclass scene entry/exit, singleton lookup and unrelated exit bookkeeping
are modeled. Original DownloadModule function copying, swapping and disposal run.
"""
import argparse,json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2
from verify_ios_character_hydration import Machine,NATIVE_SHA

def check(binary,snapshot):
    m=Machine(binary,snapshot,None)
    m.put(m.base+0x1090768,'<Q',m.heap+0x9000);m.put(m.heap+0x9000,'<Q',0x17263548abcdef00)
    layer,manager,bookkeeping=m.heap+0xa000,m.heap+0xb000,m.heap+0xc000
    m.put(layer,'<Q',m.base+0x10b4f30)
    assert m.rva_read(0x10b4f30+0x310,'<Q')[0]==m.base+0x8644c
    assert m.rva_read(0x10b4f30+0x318,'<Q')[0]==m.base+0x86c20
    events=[]
    def hook(u,address,size,_):
        off=address-m.base
        if off==0x4c2adc:u.reg_write(UC_ARM64_REG_X0,manager);m.modeled.add('DownloadModule_singleton')
        elif off in (0x9f6a0c,0x9f6abc):
            assert u.reg_read(UC_ARM64_REG_X0)==layer
            events.append('super-enter' if off==0x9f6a0c else 'super-exit');m.modeled.add('superclass_scene_lifecycle')
        elif off==0x2fbaa0:u.reg_write(UC_ARM64_REG_X0,bookkeeping);m.modeled.add('exit_bookkeeping_singleton')
        elif off==0x2fbde0:
            assert u.reg_read(UC_ARM64_REG_X0)==bookkeeping and u.reg_read(UC_ARM64_REG_X1)==layer
            assert u.reg_read(UC_ARM64_REG_X2)==0;m.modeled.add('unrelated_exit_bookkeeping')
        else:return
        m.finish_host()
    m.u.hook_add(UC_HOOK_CODE,hook)
    for _ in range(2):
        assert m.read(manager+0x38,'<Q')[0]==0
        m.call(0x8644c,layer)
        callable=m.read(manager+0x38,'<Q')[0];assert callable
        assert m.read(callable,'<QQqQ')==(m.base+0x10b5588,m.base+0x86538,0,layer)
        m.call(0x86c20,layer)
        assert m.read(manager+0x38,'<Q')[0]==0
    assert events==['super-enter','super-exit']*2
    return dict(native_sha256=NATIVE_SHA,layer_vtable='0x10b4f30',on_enter='0x8644c',on_exit='0x86c20',
        progress_callback='0x86538',original_callback_copy_and_clear=True,repeated_lifecycle=True,
        modeled=sorted(m.modeled|{'dyld_stack_guard_binding'}),physical_device_test=False,account_or_formation_accessed=False)

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
    result=json.dumps(check(a.binary,a.snapshot),indent=2)+'\n'
    if a.out:a.out.write_text(result)
    print(result)
