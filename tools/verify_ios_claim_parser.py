"""Execute original build609 reward parsers on current-SDK synthetic ValueMaps.

Original decoders and their callback forwarding execute. Models libc allocation,
copy/comparison, logging and the singleton/master pointer (no live account).
The callback is observed, not a real GameApi claim consumer or popup test.
"""
import argparse,hashlib,json,struct
from pathlib import Path
import lief
from ios_snapshot_memory import relocate_snapshot
from unicorn import Uc,UC_ARCH_ARM64,UC_MODE_ARM,UC_HOOK_CODE
from unicorn.arm64_const import UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2,UC_ARM64_REG_X3,UC_ARM64_REG_X30,UC_ARM64_REG_SP,UC_ARM64_REG_PC

def check(binary,snapshot,legacy_scout_art_fixture=False,only_scout=False):
    raw=binary.read_bytes();digest=hashlib.sha256(raw).hexdigest()
    assert digest=='30e8c558f98cb9aa59d932324c10f21e8349ecc051e716edbc0d7820f7dd1d3e'
    data=relocate_snapshot(json.loads(snapshot.read_text()));m=lief.MachO.parse(str(binary)).at(0);base=m.imagebase
    reports=[]
    for kind,offset in [('normal_claim',0x5cb484),('normal_claim',0x5cc3b4),('gift_claim',0x5b549c),('scout_list',0x5c2c40),('tutorial_state',0x5a9268),('scout_draw',0x5c453c)]:
        if only_scout and kind!='scout_list':continue
        u=Uc(UC_ARCH_ARM64,UC_MODE_ARM)
        end=max(s.virtual_address+s.virtual_size for s in m.segments)
        u.mem_map(base,(end-base+4095)&~4095)
        for s in m.segments:
            if s.file_size:u.mem_write(s.virtual_address,raw[s.file_offset:s.file_offset+s.file_size])
        pages=set()
        for r in data['regions']:
            n=len(bytes.fromhex(r['hex']));pages.update(range(r['address']&~4095,(r['address']+n+4095)&~4095,4096))
        for page in sorted(pages):u.mem_map(page,4096)
        for r in data['regions']:u.mem_write(r['address'],bytes.fromhex(r['hex']))
        heap,stack=0x6000000000,0x7000000000;u.mem_map(heap,0x1000000);u.mem_map(stack,0x10000)
        stop,trap=stack+0x100,stack+0x200;cursor=heap+0x10000
        allocations,frees,callbacks,modeled=[],[],[],set();last=[]
        def put(p,f,*v):u.mem_write(p,struct.pack(f,*v))
        def read(p,f):return struct.unpack(f,u.mem_read(p,struct.calcsize(f)))
        def alloc(n):
            nonlocal cursor
            assert 0<=n<0x100000
            p=cursor;cursor+=(max(n,1)+15)&~15;allocations.append((p,n));return p
        def native_string(p,raw_string):
            if len(raw_string)<=22:u.mem_write(p,raw_string+bytes(23-len(raw_string))+bytes([len(raw_string)]))
            else:
                backing=alloc(len(raw_string)+1);u.mem_write(backing,raw_string+b'\0');put(p,'<QQQ',backing,len(raw_string),0x8000000000000000|(len(raw_string)+1))
        singleton=heap+0x1000;put(singleton+0x60,'<Q',heap+0x2000);put(heap+0x2000,'<Q',heap+0x3000)
        carrier,functor,vtable,response,query=heap+0x4000,heap+0x4100,heap+0x4200,heap+0x4300,heap+0x4400
        put(carrier+0x28,'<Q',functor);put(functor,'<Q',vtable);put(vtable+48,'<Q',trap);put(response,'<i',200)
        native_string(query,kind.encode())
        def external(machine,address,size,_):
            last.append(hex(address-base));last[:]=last[-12:]
            x0,x1,x2=[machine.reg_read(r) for r in [UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2]]
            off=address-base
            if address==trap:
                if kind=='scout_draw':
                    # LotteryResult& is passed directly, unlike RewardInfo*&.
                    start,finish,_=read(x1,'<QQQ');assert finish-start==88
                    assert read(x2,'<B')==(1,) and read(machine.reg_read(UC_ARM64_REG_X3),'<i')==(200,)
                    assert read(start,'<8i')==(35001,96,0,1,1,1,5,0)
                    assert read(start+32,'<BB')==(1,0)
                    assert read(x1+32,'<i')==(82,), 'iOS wallet offset differs from Android'
                    node=read(start+40+16,'<Q')[0];fields={}
                    while node:
                        inline=bytes(machine.mem_read(node+16,24));n=inline[23]
                        if n&128:
                            pointer,length,_=read(node+16,'<QQQ');key=bytes(machine.mem_read(pointer,length)).decode()
                        else:key=inline[:n].decode()
                        if read(node+48,'<i')[0] in [2,3]:fields[key]=read(node+40,'<i')[0]
                        node=read(node,'<Q')[0]
                    assert fields['level']==1 and fields['id']==96 and fields['master_character_id']==35001
                    callbacks.append(dict(master_id=35001,native_id=96,wallet=82,level=1,payload=start))
                    machine.reg_write(UC_ARM64_REG_PC,machine.reg_read(UC_ARM64_REG_X30));return
                if kind=='tutorial_state':
                    start,finish,_=read(x1,'<QQQ');assert read(x2,'<B')==(1,) and finish-start==32
                    assert read(start,'<i')==(3,) and read(start+16,'<i')==(7,)
                    assert read(x1+48,'<iB')==(0,0)
                    callbacks.append(dict(tutorial_ids=[3,7],payload=0))
                    machine.reg_write(UC_ARM64_REG_PC,machine.reg_read(UC_ARM64_REG_X30));return
                if kind=='scout_list':
                    ok=read(x2,'<B')[0];start,finish,_=read(x1,'<QQQ');assert ok==1 and finish-start==8
                    lottery=read(start,'<Q')[0];assert read(lottery+0x30,'<II')==(555001,2)
                    prices,prices_end,_=read(lottery+0x18,'<QQQ');assert prices_end-prices==48 and read(prices+8,'<i')==(25,)
                    # Original6094a8 reads info.button_image_path into each
                    # price's Darwin string; preview_image_path is ignored.
                    image=bytes(machine.mem_read(prices+16,24));length=image[23]
                    if length&128:
                        pointer,length,_=read(prices+16,'<QQQ');image=bytes(machine.mem_read(pointer,length))
                    else:image=image[:length]
                    assert image==b'/private/verified/banner.png',image
                    callbacks.append(dict(client_id=555001,type=2,price=25,payload=lottery))
                    machine.reg_write(UC_ARM64_REG_PC,machine.reg_read(UC_ARM64_REG_X30));return
                reward=read(x1,'<Q')[0];ok=read(x2,'<B')[0];code=read(machine.reg_read(UC_ARM64_REG_X3),'<i')[0]
                assert reward and ok==1 and code==200
                received=reward if kind=='gift_claim' else read(reward+0x98,'<Q')[0]
                assert read(received+12,'<i')==(19,)
                if kind=='normal_claim':
                    start,finish,_=read(reward+8,'<QQQ');assert finish-start==4 and read(start,'<I')==(1001,)
                callbacks.append(dict(code=code,diamond=19,payload=reward));
            elif off in [0xdaf400,0xdaf40c]:machine.reg_write(UC_ARM64_REG_X0,alloc(x0));modeled.add('allocation')
            elif off==0xdaefb0:
                # Imported libc++ __next_prime, required by the larger result
                # item ValueMap. Original hash/insertion/copy code still runs.
                assert 0<x0<10000
                n=max(x0,2)
                while any(n%d==0 for d in range(2,int(n**0.5)+1)):n+=1
                machine.reg_write(UC_ARM64_REG_X0,n);modeled.add('libcxx_next_prime')
            elif off==0xdaf3d0:
                assert heap<=x0<heap+0x1000000,'Original decoder tried to free borrowed snapshot data'
                assert x0 not in frees,'Double free';frees.append(x0);modeled.add('free')
            elif off==0xdb0360:
                a,b=bytes(machine.mem_read(x0,x2)),bytes(machine.mem_read(x1,x2));machine.reg_write(UC_ARM64_REG_X0,((a>b)-(a<b))&0xffffffffffffffff);modeled.add('memcmp')
            elif off==0xdb036c:machine.mem_write(x0,bytes(machine.mem_read(x1,x2)));modeled.add('memcpy')
            elif off==0x5740c0:
                text=bytearray()
                while len(text)<65536:
                    byte=machine.mem_read(x1+len(text),1)[0]
                    if not byte:break
                    text.append(byte)
                native_string(x0,bytes(text));modeled.add('string_constructor')
            elif off in [0xdaf088,0xdaf0ac]:
                inline=bytes(machine.mem_read(x1,24));length=inline[23]
                if length&0x80:
                    backing,length,_=read(x1,'<QQQ');text=bytes(machine.mem_read(backing,length))
                else:text=inline[:length]
                if off==0xdaf0ac and machine.mem_read(x0+23,1)[0]&0x80:
                    old=read(x0,'<Q')[0];assert heap<=old<heap+0x1000000 and old not in frees;frees.append(old)
                native_string(x0,text);modeled.add('darwin_string_copy_or_assign')
            elif off==0xdb0c0c:
                n=0
                while machine.mem_read(x0+n,1)[0]:
                    n+=1;assert n<65536
                machine.reg_write(UC_ARM64_REG_X0,n);modeled.add('strlen')
            elif off==0x89150:modeled.add('request_log')
            elif off==0x3fbe0c:machine.reg_write(UC_ARM64_REG_X0,singleton);modeled.add('singleton_master_pointer')
            else:return
            machine.reg_write(UC_ARM64_REG_PC,machine.reg_read(UC_ARM64_REG_X30))
        u.hook_add(UC_HOOK_CODE,external)
        def call(address,*args):
            for r,v in zip([UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2,UC_ARM64_REG_X3],args):u.reg_write(r,v)
            u.reg_write(UC_ARM64_REG_SP,stack+0xf000);u.reg_write(UC_ARM64_REG_X30,stop)
            try:u.emu_start(base+address,stop,count=500000)
            except Exception as e:raise AssertionError((hex(address),last,str(e))) from e
            assert u.reg_read(UC_ARM64_REG_PC)==stop,(hex(address),'did not return',last)
            return u.reg_read(UC_ARM64_REG_X0)
        node=call(0x2f7f4,data['map'],query);assert node,kind
        native_map=call(0x9c0ea4,node+40)
        if kind=='scout_list' and legacy_scout_art_fixture:
            # Upgrade only the old synthetic fixture's blank image field.
            # Original map lookup and Lottery decoder execute unchanged.
            def field(table,key):
                native_string(query,key.encode());entry=call(0x2f7f4,table,query);assert entry,key
                return entry+40
            vector=call(0x9c0e94,field(native_map,'lottery_list'))
            first=read(vector,'<Q')[0];banner=call(0x9c0ea4,first)
            info=call(0x9c0ea4,field(banner,'info'))
            image=field(info,'button_image_path');assert read(image+8,'<i')[0]==9
            native_string(read(image,'<Q')[0],b'/private/verified/banner.png')
        call(offset,carrier,0,native_map,response)
        assert len(callbacks)==1
        payload=callbacks[0].pop("payload")
        assert (payload in frees)==(kind in ["gift_claim","scout_draw"]), "Borrowed/owned output lifetime differs"
        reports.append(dict(kind=kind,parser=hex(offset),callbacks=callbacks,modeled=sorted(modeled),borrowed_data_not_freed=True))
    return dict(native_sha256=digest,snapshot_sha256=hashlib.sha256(snapshot.read_bytes()).hexdigest(),
      physical_device_test=False,real_claim_consumer_test=False,synthetic_scout_art_fixture_upgraded=legacy_scout_art_fixture,cases=reports)

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path)
    p.add_argument('--legacy-scout-art-fixture',action='store_true')
    p.add_argument('--only-scout',action='store_true')
    a=p.parse_args();text=json.dumps(check(a.binary,a.snapshot,a.legacy_scout_art_fixture,a.only_scout),indent=2)+'\n'
    if a.out:a.out.write_text(text)
    print(text)
