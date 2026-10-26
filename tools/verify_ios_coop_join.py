"""Run original iOS co-op join parsing and GameApi admission consumers offline.

The parser's stack string is observed only during its synchronous callback.
The native consumer really copies room/slot/quest/difficulty into a synthetic
GameApi; quest lookup and UI event dispatch are explicit modeled boundaries.
There is no SDK, network, account, formation or real save in this fixture.
"""
import argparse,json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine,NATIVE_SHA

def check(binary,snapshot,slot=2):
    m=Machine(binary,snapshot,None)
    # dyld normally binds __stack_chk_guard. Supply only that imported cell;
    # keep the original prologue/epilogue canary comparison executing.
    m.put(m.base+0x1090768,'<Q',m.heap+0x9000);m.put(m.heap+0x9000,'<Q',0x13579bdf2468ace0)
    m.modeled.add('dyld_stack_guard_binding')
    root=m.map(m.lookup(m.snapshot['map'],'coop_join'))
    assert slot in (0,2)
    if slot==0:
        data=m.map(m.lookup(root,'data'));m.put(m.lookup(data,'slot_no'),'<i',0)
    captured=[];events=[]
    def hook(u,address,size,_):
        off=address-m.base
        if off==0x89150: # Original logging singleton, no role in decoding.
            m.modeled.add('logging');m.finish_host()
        elif off==0x5b7f44:
            string=u.reg_read(UC_ARM64_REG_X1)
            captured.append(dict(room=m.string_bytes(string).decode(),slot=u.reg_read(UC_ARM64_REG_X2)&0xffffffff,
                quest=u.reg_read(UC_ARM64_REG_X3)&0xffffffff,difficulty=u.reg_read(UC_ARM64_REG_X4)&255,
                ok=bool(u.reg_read(UC_ARM64_REG_X5)),code=u.reg_read(UC_ARM64_REG_X6)&0xffffffff))
            m.modeled.add('observe_join_callback_boundary');m.finish_host()
        elif off==0x3ff004:
            assert u.reg_read(UC_ARM64_REG_X0)==m.api
            assert u.reg_read(UC_ARM64_REG_X1)==1002001 and u.reg_read(UC_ARM64_REG_X2)==3
            u.reg_write(UC_ARM64_REG_X0,0);m.modeled.add('absent_fixture_quest_lookup');m.finish_host()
        elif off==0x3fc8c8:
            m.string(u.reg_read(UC_ARM64_REG_X0),b'');m.modeled.add('UI_event_string');m.finish_host()
        elif off==0x4026a4:
            events.append(dict(success=bool(u.reg_read(UC_ARM64_REG_X3)),code=u.reg_read(UC_ARM64_REG_X6)&0xffffffff))
            m.modeled.add('observe_UI_event_dispatch');m.finish_host()
    m.u.hook_add(UC_HOOK_CODE,hook)
    closure=m.heap+0xa000;response=m.heap+0xa100;m.put(response,'<i',0)
    m.call(0x5b7c7c,closure,0,root,response)
    expected=dict(room='43463',slot=slot,quest=1002001,difficulty=3,ok=True,code=0)
    assert captured==[expected],captured
    consumers=[]
    for vtable,invoke in [(0x11b9d58,0x42e20c),(0x11b9e68,0x42e644)]:
        assert m.rva_read(vtable+48,'<Q')[0]==m.base+invoke
        m.u.mem_write(m.api,bytes(0x1000));before=bytes(m.u.mem_read(m.api,0x1000))
        functor=m.heap+0xb000;args=m.heap+0xb100;room=m.heap+0xb200
        m.put(functor+8,'<Q',m.api);m.string(room,b'43463')
        m.put(args,'<QiIBBi',room,slot,1002001,3,1,0)
        # Signature pointer-by-value passes std::string**. Scalar arguments are
        # forwarded by reference; DifficultyLevel and bool each occupy one byte.
        regs=[UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2,UC_ARM64_REG_X3,UC_ARM64_REG_X4,UC_ARM64_REG_X5,UC_ARM64_REG_X6]
        for r,v in zip(regs,[functor,args,args+8,args+12,args+16,args+17,args+18]):m.u.reg_write(r,v)
        m.u.reg_write(UC_ARM64_REG_SP,m.stack+0x1f000);m.u.reg_write(UC_ARM64_REG_X30,m.stop)
        try:m.u.emu_start(m.base+invoke,m.stop,count=100000)
        except Exception as error:raise AssertionError((hex(invoke),m.last,str(error))) from error
        assert m.u.reg_read(UC_ARM64_REG_PC)==m.stop
        assert m.string_bytes(m.api+0x5d0)==b'43463'
        assert m.read(m.api+0x5e8,'<IIB')==(slot,1002001,3)
        after=bytes(m.u.mem_read(m.api,0x1000))
        assert all(a==b for i,(a,b) in enumerate(zip(before,after)) if not 0x5d0<=i<0x5f1)
        consumers.append(dict(vtable=hex(vtable),invoke=hex(invoke),room='43463',slot=slot,quest=1002001,difficulty=3,other_GameApi_bytes_unchanged=True))
    failure_consumers=[]
    for vtable,invoke in [(0x11b9d58,0x42e20c),(0x11b9e68,0x42e644)]:
        before=bytes(m.u.mem_read(m.api,0x1000))
        m.string(room,b'');m.put(args,'<QiIBBi',room,0,0,0,0,-1)
        for r,v in zip(regs,[functor,args,args+8,args+12,args+16,args+17,args+18]):m.u.reg_write(r,v)
        m.u.reg_write(UC_ARM64_REG_SP,m.stack+0x1f000);m.u.reg_write(UC_ARM64_REG_X30,m.stop)
        m.u.emu_start(m.base+invoke,m.stop,count=100000)
        assert m.u.reg_read(UC_ARM64_REG_PC)==m.stop
        assert before==bytes(m.u.mem_read(m.api,0x1000))
        failure_consumers.append(dict(invoke=hex(invoke),GameApi_unchanged=True))
    assert events==[dict(success=True,code=0)]*2+[dict(success=False,code=4294967295)]*2,events
    return dict(native_sha256=NATIVE_SHA,original_parser='0x5b7c7c',parser_result=captured[0],consumers=consumers,failure_consumers=failure_consumers,
        modeled=sorted(m.modeled),pending_slot=(slot==0),native_admission_observed=False,
        physical_device_test=False,network_attempted=False,account_or_formation_accessed=False)
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path);p.add_argument('--pending-slot',action='store_true');a=p.parse_args()
    text=json.dumps(check(a.binary,a.snapshot,0 if a.pending_slot else 2),indent=2)+'\n'
    if a.out:a.out.write_text(text)
    print(text)
