"""Execute original metadata and final asset completion callbacks, offline.

Only singleton/import resolution and the UI invalidation event are modeled. The
original metadata guard and bound-member dispatcher execute unchanged. No
release-complete event, filename/save data or native account is fabricated.
"""
import argparse,json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine,NATIVE_SHA

def check(binary,snapshot):
    m=Machine(binary,snapshot,None)
    m.put(m.base+0x1090768,'<Q',m.heap+0x9000);m.put(m.heap+0x9000,'<Q',0x17263548abcdef00)
    m.modeled.add('dyld_stack_guard_binding')
    scene,overlay,functor,manager=m.heap+0xa000,m.heap+0xb000,m.heap+0xc000,m.heap+0xd000
    m.put(scene+0x300,'<Q',overlay);events=[]
    def hook(u,address,size,_):
        off=address-m.base
        if off==0x4c2adc:u.reg_write(UC_ARM64_REG_X0,manager);m.modeled.add('DownloadModule_singleton')
        elif off==0xd3f8:events.append(u.reg_read(UC_ARM64_REG_X0));m.modeled.add('observe_scene_invalidation_event')
        else:return
        m.finish_host()
    m.u.hook_add(UC_HOOK_CODE,hook)
    assert m.rva_read(0x1174470+48,'<Q')[0]==m.base+0x32ff24
    event_names={}
    for name,rva in [('metadata',0x137d828),('assets',0x137d820)]:
        pointer=m.rva_read(rva,'<Q')[0];event_names[name]=bytes(m.u.mem_read(pointer,96)).split(b'\0')[0].decode()
    assert event_names==dict(metadata='DownloadEvent::finishManifestMasterDownloadEventName',assets='DownloadEvent::finishDownloadEventName')
    cases=[]
    for method,before,after in [(0x32d36c,18,19),(0x32d338,20,21)]:
        m.put(functor,'<QQqQ',m.base+0x1174470,m.base+method,0,scene)
        m.put(scene+0x308,'<B',before);m.put(overlay+0x61,'<B',1)
        old_scene=bytes(m.u.mem_read(scene,0x400));old_overlay=bytes(m.u.mem_read(overlay,0x100));events.clear()
        m.call(0x32ff24,functor)
        assert m.read(scene+0x308,'<B')[0]==after and m.read(overlay+0x61,'<B')[0]==0 and len(events)==1
        assert all(a==b for i,(a,b) in enumerate(zip(old_scene,bytes(m.u.mem_read(scene,0x400)))) if i!=0x308)
        assert all(a==b for i,(a,b) in enumerate(zip(old_overlay,bytes(m.u.mem_read(overlay,0x100)))) if i!=0x61)
        m.call(0x32ff24,functor);assert len(events)==1 # Native callbacks are themselves idempotent at their target phase.
        cases.append(dict(method=hex(method),before_phase=before,after_phase=after,overlay_flag_cleared=True,
            other_scene_bytes_unchanged=True,duplicate_invalidation_suppressed=True))
    assert m.raw[0x665198:0x6651a0]==bytes.fromhex('20008052c0035fd6'),'Global offline constant remains untouched'
    return dict(native_sha256=NATIVE_SHA,bound_callback_vtable='0x1174470',bound_invoke='0x32ff24',
        native_event_names=event_names,cases=cases,modeled=sorted(m.modeled),physical_device_test=False,global_offline_flag_modified=False,
        release_manifest_or_account_accessed=False)
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
    text=json.dumps(check(a.binary,a.snapshot),indent=2)+'\n'
    if a.out:a.out.write_text(text)
    print(text)
