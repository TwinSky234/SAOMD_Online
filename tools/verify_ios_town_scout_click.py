"""Execute the original iOS Town Scout click reader with isolated route tables."""
import argparse,hashlib,json,struct,zipfile
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine,NATIVE_SHA

def field(data,table,index):
    vt=table-struct.unpack_from('<i',data,table)[0]
    size=struct.unpack_from('<H',data,vt)[0]
    offset=struct.unpack_from('<H',data,vt+4+2*index)[0] if size>4+2*index else 0
    return table+offset if offset else None

def verify(binary,snapshot,ipa,weapon=False):
    banner_id, original_type, source, scene = (11,2,10021,103) if weapon else (10,1,20023,102)
    targets = (source,1555101,1555102,1555103) if weapon else (source,555001,555002)
    with zipfile.ZipFile(ipa) as archive:raw=archive.read('Payload/QAGL.app/en/data/banner.bin')
    assert hashlib.sha256(raw).hexdigest()=='c277c4338dd4f3a20d49946c112f1319b2efb91b678523041a07af50cf9b72f4'
    root=struct.unpack_from('<I',raw)[0];at=field(raw,root,0);vector=at+struct.unpack_from('<I',raw,at)[0]
    found=None
    for i in range(struct.unpack_from('<I',raw,vector)[0]):
        at=vector+4+i*4;table=at+struct.unpack_from('<I',raw,at)[0]
        id_at=field(raw,table,0)
        if id_at and struct.unpack_from('<I',raw,id_at)[0]==banner_id:found=table;break
    assert found is not None
    assert raw[field(raw,found,3)]==original_type and struct.unpack_from('<I',raw,field(raw,found,4))[0]==source
    results=[]
    for target in targets:
        m=Machine(binary,snapshot,None);widget=m.allocate(0x300);button=m.allocate(0x40);vtable=m.allocate(0x300)
        trap=m.stack+0x500;m.put(button,'<Q',vtable);m.put(vtable+0x2a0,'<Q',trap)
        backing=m.allocate(len(raw));m.u.mem_write(backing,raw);original=backing+found
        private=m.allocate(32);blob=bytearray(32)
        for off,val in [(0,14),(2,16),(4,4),(10,8),(12,12)]:struct.pack_into('<H',blob,off,val)
        struct.pack_into('<i',blob,16,16);struct.pack_into('<I',blob,20,banner_id);blob[24]=original_type;struct.pack_into('<I',blob,28,target)
        m.u.mem_write(private,bytes(blob));selected=original if target==source else private+16
        m.put(m.base+0x1090768,'<Q',m.heap+0x9000);m.put(m.heap+0x9000,'<Q',0x17263548abcdef00)
        events=[];marks=[];lookups=[]
        def hook(u,address,size,_):
            off=address-m.base
            if address==trap:u.reg_write(UC_ARM64_REG_X0,banner_id);m.finish_host()
            elif off in (0x616fc8,0x38454c,0x689760):m.finish_host()
            elif off==0x10e454:u.reg_write(UC_ARM64_REG_X0,0);m.finish_host()
            elif off==0x688978:u.reg_write(UC_ARM64_REG_X0,m.heap+0x800);m.finish_host()
            elif off==0x4383a4:
                assert u.reg_read(UC_ARM64_REG_X30)==m.base+0x617100
                assert u.reg_read(UC_ARM64_REG_X1)==banner_id
                lookups.append(banner_id);u.reg_write(UC_ARM64_REG_X0,selected);m.finish_host()
            elif off==0x217e18:
                assert u.reg_read(UC_ARM64_REG_X0)==original_type
                u.reg_write(UC_ARM64_REG_X0,1);m.finish_host()
            elif off==0xd2d8:
                events.append(m.read(u.reg_read(UC_ARM64_REG_X0),'<B3xII'));m.finish_host()
            elif off==0x4129a0:
                marks.append((u.reg_read(UC_ARM64_REG_X1),u.reg_read(UC_ARM64_REG_X2)));m.finish_host()
        m.u.hook_add(UC_HOOK_CODE,hook)
        before=bytes(m.u.mem_read(m.api,0x700))
        m.call(0x61704c,widget,button,2)
        assert events==[(10,scene,target)],events
        assert lookups==[banner_id] and marks==[(banner_id,2)]
        assert bytes(m.u.mem_read(m.api,0x700))==before and bytes(m.u.mem_read(backing,len(raw)))==raw
        m.call(0x61704c,widget,button,1)
        assert len(events)==1 and len(lookups)==1
        results.append(dict(target=target,event=events[0],original_banner_id=banner_id,shared_master_unchanged=True,account_memory_unchanged=True))
    return dict(native_sha256=NATIVE_SHA,original_click='0x61704c',lookup='0x4383a4',lookup_return='0x617100',cases=results,
                modeled=['UI touch feedback','audio','busy/release checks','button tag','master lookup return','event dispatch','banner read marker'],
                physical_device_verified=False,real_account_used=False)

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('ipa',type=Path);p.add_argument('--out',type=Path,required=True)
    p.add_argument('--weapon',action='store_true');a=p.parse_args();r=verify(a.binary,a.snapshot,a.ipa,a.weapon);a.out.write_text(json.dumps(r,indent=2)+'\n')
    print('PASS: original Town Scout click emits the original Scout scene and exact target; shared masters and account memory unchanged.')
