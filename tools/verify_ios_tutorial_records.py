"""Execute original TutorialManager row decoding/tree storage with saved rows.

The manager is synthetic and no singleton/preferences or game account is used.
Original ValueMap lookups, UserTutorial decoding and std::map insertion/clear
run unchanged. The shared machine models host allocation and libc only here.
"""
import argparse,json
from pathlib import Path
import struct
from verify_ios_character_hydration import Machine,NATIVE_SHA
def check(binary,snapshot):
    m=Machine(binary,snapshot,None)
    # Original getter554060 reads this exact global; an existing manager must
    # be returned without allocating, resetting or calling tutorial init.
    assert struct.unpack_from('<II',m.raw,0x55406c)==(0xb0007253,0xf943ae60)

    state=m.map(m.lookup(m.snapshot['map'],'tutorial_state'))
    value=m.lookup(state,'tutorial');vector=m.read(value,'<Q')[0];begin,end,_=m.read(vector,'<QQQ')
    assert end-begin==32
    rows=[m.map(at) for at in range(begin,end,16)]
    manager=m.heap+0xa000;m.put(manager+0x28,'<Q',manager+0x30)
    m.u.mem_write(manager-8,b'BEFORE!!');m.u.mem_write(manager+72,b'!!AFTER!')
    def stored():
        root=m.read(manager+0x30,'<Q')[0];out=[];seen=set()
        def visit(node):
            if not node:return
            assert node not in seen and len(seen)<128;seen.add(node)
            left,right=m.read(node,'<QQ');visit(left)
            key=m.read(node+0x20,'<I')[0];obj=m.read(node+0x28,'<Q')[0]
            kind,version,step,cleared=m.read(obj,'<IIIB');assert key==kind
            out.append(dict(tutorial_type=kind,tutorial_version=version,step=step,clear_state=cleared));visit(right)
        visit(root);assert m.read(manager+0x38,'<Q')[0]==len(out);return out
    m.put(m.base+0x139d758,'<Q',manager)
    allocated=dict(m.allocations)
    assert m.call(0x554060)==manager
    assert m.allocations==allocated
    expected=[dict(tutorial_type=3,tutorial_version=1,step=4,clear_state=1),dict(tutorial_type=7,tutorial_version=2,step=8,clear_state=1)]
    for row in rows:m.call(0x5565d0,manager,row)
    assert stored()==expected,stored()
    for row in rows:m.call(0x5565d0,manager,row)
    assert stored()==expected,stored()
    m.call(0x5540c8,manager);assert stored()==[]
    assert bytes(m.u.mem_read(manager-8,8))==b'BEFORE!!' and bytes(m.u.mem_read(manager+72,8))==b'!!AFTER!'
    assert not m.loaded
    return dict(native_sha256=NATIVE_SHA,original_row_decoder='0x5565d0',existing_singleton_global='0x139d758',existing_singleton_no_allocation=True,original_manager_clear='0x5540c8',
      stored_records=expected,repeated_snapshot_preserved=True,original_container_cleanup_verified=True,
      modeled=sorted(m.modeled),physical_device_test=False,account_or_formation_accessed=False)
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
    result=json.dumps(check(a.binary,a.snapshot),indent=2)+'\n'
    if a.out:a.out.write_text(result)
    print(result)
