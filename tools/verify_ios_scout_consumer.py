"""Execute build609's Scout GameApi consumer against an isolated synthetic API.

Tests original selection, roster lookup/append, identity seeding and hydration
dispatch. Constructor, master setter and full character hydrator are MODELED:
this is deliberately not proof of complete character stats or device delivery.
No real save, account, network or game resources are modified.
"""
import argparse, hashlib, json, struct
from pathlib import Path
import lief
from unicorn import Uc, UC_ARCH_ARM64, UC_MODE_ARM, UC_HOOK_CODE, UC_HOOK_MEM_WRITE
from unicorn.arm64_const import UC_ARM64_REG_X0, UC_ARM64_REG_X1, UC_ARM64_REG_X2, UC_ARM64_REG_X3, UC_ARM64_REG_X4, UC_ARM64_REG_X30, UC_ARM64_REG_SP, UC_ARM64_REG_PC

SHA='30e8c558f98cb9aa59d932324c10f21e8349ecc051e716edbc0d7820f7dd1d3e'
def check(binary,tutorial=False):
    raw=binary.read_bytes();assert hashlib.sha256(raw).hexdigest()==SHA
    macho=lief.MachO.parse(str(binary)).at(0);base=macho.imagebase;reports=[]
    route,banner=(4,4005) if tutorial else (2,555001)
    for existing,replacement in ([(False,False)] if tutorial else [(False,False),(True,False),(True,True)]):
        u=Uc(UC_ARCH_ARM64,UC_MODE_ARM)
        end=max(s.virtual_address+s.virtual_size for s in macho.segments)
        u.mem_map(base,(end-base+4095)&~4095)
        for s in macho.segments:
            if s.file_size:u.mem_write(s.virtual_address,raw[s.file_offset:s.file_offset+s.file_size])
        heap,stack=0x6000000000,0x7000000000
        u.mem_map(heap,0x100000);u.mem_map(stack,0x10000)
        stop,setter=stack+0x100,stack+0x200
        api,functor,result,response,message=heap+0x1000,heap+0x3000,heap+0x4000,heap+0x4100,heap+0x4200
        lottery,lotteries,items,roster=heap+0x5000,heap+0x5200,heap+0x6000,heap+0x7000
        companion,target,table=heap+0x8000,heap+0x9000,heap+0xa000
        item,item_pointers=heap+0xb000,heap+0xc000
        cursor=heap+0x10000;modeled=set();hydrated=[];events=[];writes=[];frees=[];last=[]
        def put(p,fmt,*v):u.mem_write(p,struct.pack(fmt,*v))
        def read(p,fmt):return struct.unpack(fmt,u.mem_read(p,struct.calcsize(fmt)))
        def alloc(n):
            nonlocal cursor
            assert 0<n<0x10000
            p=cursor;cursor+=(n+15)&~15;return p
        put(api+0x80,'<Q',123456789)
        put(api+0x340,'<QQQ',lotteries,lotteries+8,lotteries+8);put(lotteries,'<Q',lottery)
        put(lottery+0x30,'<II',banner,route)
        put(functor+8,'<Q',api);put(functor+0x10,'<III',route,banner,1)
        if tutorial:put(api+0x620,'<i',82) # Free delivery must preserve the current wallet.
        put(result,'<QQQ',items,items+88,items+88);put(result+32,'<i',82)
        put(items,'<8i',35001,96,2003 if replacement else 0,1,1,2 if existing else 1,5,50 if replacement else 0)
        put(items+32,'<BB',not existing,0)
        put(response,'<i',200);put(heap+0x4300,'<B',1)
        put(table+16,'<Q',setter)
        for obj,owned,master,lv in [(companion,41,1001,80),(target,96,35001,80)]:
            u.mem_write(obj,bytes([0x35])*0x830)
            put(obj,'<Q',table);put(obj+0x10,'<I',owned);put(obj+0x18,'<I',master)
            put(obj+0x68,'<Q',123456789);put(obj+0x70,'<I',lv)
        put(roster,'<QQ',companion,target)
        if replacement:
            put(api+0xc8,'<QQQ',item_pointers,item_pointers+8,item_pointers+8)
            put(item_pointers,'<Q',item);put(item,'<I',2003);put(item+8,'<i',10)
        # New-character case forces the ORIGINAL vector growth/copy/free path.
        count=2 if existing else 1
        put(api+0xe0,'<QQQ',roster,roster+count*8,roster+count*8)
        companion_before=bytes(u.mem_read(companion,0x830))
        api_before=bytes(u.mem_read(api,0x1000))
        def write_hook(machine,access,address,size,value,_):
            if api<=address<api+0x1000:writes.append((address-api,size))
        u.hook_add(UC_HOOK_MEM_WRITE,write_hook)
        def code(machine,address,size,_):
            last.append(hex(address-base));last[:]=last[-12:]
            x0,x1,x2=[machine.reg_read(r) for r in [UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2]]
            off=address-base
            if address==setter:
                put(x0+0x18,'<I',x1);modeled.add('master_setter')
            elif off in [0xdaf400,0xdaf40c]:
                machine.reg_write(UC_ARM64_REG_X0,alloc(x0));modeled.add('allocation')
            elif off==0xdaf3d0:
                assert x0==roster,'Only prior pointer-vector storage may be freed';frees.append(x0);modeled.add('free')
            elif off==0xdb036c:
                machine.mem_write(x0,bytes(machine.mem_read(x1,x2)));modeled.add('memcpy')
            elif off==0x3fbe0c:machine.reg_write(UC_ARM64_REG_X0,api);modeled.add('singleton')
            elif off==0x2b0a4:
                machine.mem_write(x0,bytes(0x830));put(x0,'<Q',table);modeled.add('UserCharacter_constructor')
            elif off==0x230b04:
                assert x1==1;put(x0+0x70,'<I',1);modeled.add('initial_level_setter')
            elif replacement and off==0xcc74:
                assert x0==item+8;machine.reg_write(UC_ARM64_REG_X0,read(x0,'<I')[0]);modeled.add('protected_item_quantity_getter')
            elif replacement and off==0x28680:
                assert x0==item+8 and x1==60;put(x0,'<I',x1);modeled.add('protected_item_quantity_setter')
            elif off==0x23216c:
                # Check the REAL consumer has already seeded identity/owner and
                # passed the retained result map; don't guess a hydrator ABI.
                assert read(x0+0x10,'<I')==(96,) and read(x0+0x18,'<I')==(35001,)
                assert read(x0+0x68,'<Q')==(123456789,) and x1==items+40
                put(x0+0x70,'<I',80 if existing else 1)
                hydrated.append(x0);modeled.add('full_UserCharacter_ValueMap_hydrator')
            elif off==0x3fc8c8:
                machine.mem_write(x0,bytes(24));modeled.add('event_string_constructor')
            elif off==0x4026a4:
                assert x2==result;events.append('original_result_event');modeled.add('event_dispatch')
            elif off==0xd3f8:modeled.add('wallet_changed_event')
            else:return
            machine.reg_write(UC_ARM64_REG_PC,machine.reg_read(UC_ARM64_REG_X30))
        u.hook_add(UC_HOOK_CODE,code)
        # libc++ invokes result&, bool&&, code&&, const string&.
        for r,v in zip([UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2,UC_ARM64_REG_X3,UC_ARM64_REG_X4],
                       [functor,result,heap+0x4300,response,message]):u.reg_write(r,v)
        u.reg_write(UC_ARM64_REG_SP,stack+0xf000);u.reg_write(UC_ARM64_REG_X30,stop)
        try:u.emu_start(base+0x434230,stop,count=100000)
        except Exception as e:raise AssertionError((last,str(e))) from e
        assert u.reg_read(UC_ARM64_REG_PC)==stop,last
        assert len(hydrated)==1 and events==['original_result_event']
        begin,finish,capacity=read(api+0xe0,'<QQQ');assert finish-begin==16 and capacity>=finish
        assert read(begin,'<QQ')==(companion,hydrated[0])
        assert bytes(u.mem_read(companion,0x830))==companion_before
        assert (hydrated[0]==target)==existing
        assert read(api+0x620,'<i')==(82,) # Actual consumer stores remain_resource here.
        if tutorial:assert struct.unpack_from('<i',api_before,0x620)[0]==82
        # All original GameApi writes must stay in the observed roster-vector,
        # roster-dirty byte, wallet and result counter. No arbitrary API writes.
        allowed=set(range(0xe0,0xf8))|{0x61d}|set(range(0x620,0x628))
        for offset,n in writes:assert set(range(offset,offset+n))<=allowed,(offset,n)
        current=bytes(u.mem_read(api,0x1000))
        assert all(a==b for i,(a,b) in enumerate(zip(api_before,current)) if i not in allowed)
        assert len(frees)==(0 if existing else 1)
        if replacement:assert read(item,'<I')==(2003,) and read(item+8,'<I')==(60,)
        reports.append(dict(case='duplicate_replacement_item' if replacement else ('existing_character' if existing else 'new_character'),
            original_consumer='0x434230',route=route,banner=banner,character_id=96,master_id=35001,
            replacement_item_balance_after=60 if replacement else None,
            diamond_balance_after=82,diamond_offset='0x620',tutorial_wallet_unchanged=tutorial,
            original_companion_unchanged=True,existing_target_pointer_preserved=existing,
            api_write_ranges=[[hex(o),n] for o,n in writes],modeled=sorted(modeled)))
    return dict(native_sha256=SHA,physical_device_test=False,full_hydrator_executed=False,
        scope='Original consumer routing and scoped writes only; domain hydration modeled',cases=reports)
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('--out',type=Path);p.add_argument('--tutorial',action='store_true')
    a=p.parse_args();result=json.dumps(check(a.binary,a.tutorial),indent=2)+'\n'
    if a.out:a.out.write_text(result)
    print(result)
