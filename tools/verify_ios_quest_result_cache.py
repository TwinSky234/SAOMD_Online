"""Execute build609's ordinary QuestResult constructor, consumer and cleanup.

Synthetic result only: no invented server rewards, account or device access.
The UI event boundary is observed, not rendered or treated as a battle test.
"""
import argparse,json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine,NATIVE_SHA


def check(binary,snapshot):
    m=Machine(binary,snapshot,None)
    m.put(m.base+0x1090768,'<Q',m.heap+0x9000)
    m.put(m.heap+0x9000,'<Q',0x13579bdf2468ace0)
    # libc++ empty ordered tree: begin points at its embedded end node.
    m.put(m.api+0x48,'<QQQ',m.api+0x50,0,0)
    user=m.allocate(0x158);m.put(user+0x90,'<I',2);m.put(m.api+0x60,'<Q',user)
    functor=m.allocate(16);m.put(functor+8,'<Q',m.api)
    result=m.allocate(0x330);argument=m.allocate(8);ok=m.allocate(8);message=m.allocate(24)
    m.put(argument,'<Q',result);m.put(ok,'<B',1);events=[]
    def hook(u,address,size,_):
        if address==m.base+0x3fc8c8:
            source=u.reg_read(UC_ARM64_REG_X1)
            m.string(u.reg_read(UC_ARM64_REG_X0),bytes(u.mem_read(source,256)).split(b'\0')[0])
            m.finish_host()
        elif address==m.base+0x4026a4:
            events.append(dict(result=u.reg_read(UC_ARM64_REG_X2),success=bool(u.reg_read(UC_ARM64_REG_X3))))
            m.finish_host()
    m.u.hook_add(UC_HOOK_CODE,hook)
    m.call(0x1e0d58,result)
    m.call(0x424d9c,functor,argument,ok,message)
    begin,root,count=m.read(m.api+0x48,'<QQQ')
    assert count==1 and begin==root and m.read(root+0x20,'<I')[0]==0
    assert m.read(root+0x28,'<Q')[0]==result
    assert events==[dict(result=result,success=True)]
    assert result not in m.frees and m.read(user+0x90,'<I')[0]==2
    # Retrying the same cached pointer must not create a second tree entry.
    m.call(0x424d9c,functor,argument,ok,message)
    assert m.read(m.api+0x48,'<QQQ')==(begin,root,count)
    m.put(argument,'<Q',0);m.put(ok,'<B',0)
    m.call(0x424d9c,functor,argument,ok,message)
    assert events[-1]==dict(result=0,success=False)
    assert m.read(m.api+0x48,'<QQQ')==(begin,root,count)
    m.call(0x400a04,m.api)
    assert result in m.frees and root in m.frees
    assert m.read(m.api+0x48,'<QQQ')==(m.api+0x50,0,0)
    assert m.read(m.api+0x60,'<Q')[0]==user and m.read(user+0x90,'<I')[0]==2
    return dict(native_sha256=NATIVE_SHA,constructor='0x1e0d58',consumer='0x424d9c',cleanup='0x400a04',
        original_cache_key=0,original_success_events=sum(e['success'] for e in events),original_failure_events=sum(not e['success'] for e in events),
        failed_null_result_leaves_existing_cache=True,same_pointer_retry_single_cache_entry=True,
        result_and_tree_node_released=True,selected_formation=2,selected_formation_unchanged=True,
        raw_party_result_invoked=False,rewards_invented=False,actual_runtime_activated=False,
        physical_device_test=False,modeled=sorted(m.modeled))


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path)
    p.add_argument('--out',type=Path);a=p.parse_args();report=json.dumps(check(a.binary,a.snapshot),indent=2)+'\n'
    if a.out:a.out.write_text(report)
    print(report)
