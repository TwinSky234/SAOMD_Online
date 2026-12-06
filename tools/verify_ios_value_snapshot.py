"""Read a current SDK's synthetic C++ ValueMap using original build609 ARM64.

Runs original string hashing/equality, hash bucket traversal, Value accessors
and JsonHelper reads. Only libc memcmp is modeled. No original game code/data
is uploaded to the compiler; snapshot contains synthetic host allocations only.
"""
import argparse
import hashlib
import json
from pathlib import Path
import struct
import lief
from unicorn import Uc, UC_ARCH_ARM64, UC_MODE_ARM, UC_HOOK_CODE
from unicorn.arm64_const import UC_ARM64_REG_X0, UC_ARM64_REG_X1, UC_ARM64_REG_X2, UC_ARM64_REG_X30, UC_ARM64_REG_SP, UC_ARM64_REG_PC


def check(binary, snapshot):
    raw=binary.read_bytes();digest=hashlib.sha256(raw).hexdigest()
    assert digest=='30e8c558f98cb9aa59d932324c10f21e8349ecc051e716edbc0d7820f7dd1d3e'
    data=json.loads(snapshot.read_text());assert data['schema']==1
    m=lief.MachO.parse(str(binary)).at(0);base=m.imagebase
    u=Uc(UC_ARCH_ARM64,UC_MODE_ARM)
    end=max(s.virtual_address+s.virtual_size for s in m.segments)
    u.mem_map(base,(end-base+4095)&~4095)
    for s in m.segments:
        if s.file_size:u.mem_write(s.virtual_address,raw[s.file_offset:s.file_offset+s.file_size])
    pages=set()
    for region in data['regions']:
        address=region['address'];size=len(bytes.fromhex(region['hex']))
        assert 0<size<65536 and not base<=address<end
        pages.update(range(address&~4095,(address+size+4095)&~4095,4096))
    for page in sorted(pages):u.mem_map(page,4096)
    for region in data['regions']:u.mem_write(region['address'],bytes.fromhex(region['hex']))
    stack=0x7000000000;u.mem_map(stack,0x10000);stop=stack+0x100
    modeled=[]
    def external(machine,address,size,_):
        if address!=base+0xdb0360:return
        a,b,n=[machine.reg_read(r) for r in [UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2]]
        assert n<65536
        left,right=bytes(machine.mem_read(a,n)),bytes(machine.mem_read(b,n))
        value=(left>right)-(left<right)
        machine.reg_write(UC_ARM64_REG_X0,value&0xffffffffffffffff)
        machine.reg_write(UC_ARM64_REG_PC,machine.reg_read(UC_ARM64_REG_X30))
        modeled.append('memcmp')
    u.hook_add(UC_HOOK_CODE,external)
    def call(offset,*args):
        for reg,v in zip([UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2],args):u.reg_write(reg,v)
        u.reg_write(UC_ARM64_REG_SP,stack+0xf000);u.reg_write(UC_ARM64_REG_X30,stop)
        u.emu_start(base+offset,stop,count=20000)
        assert u.reg_read(UC_ARM64_REG_PC)==stop,hex(offset)
        return u.reg_read(UC_ARM64_REG_X0)
    def unpack(p,fmt):return struct.unpack(fmt,u.mem_read(p,struct.calcsize(fmt)))
    queries={q['key']:q['address'] for q in data['queries']}
    expected={'diamond':2,'amount':2,'type':3,'acknowledged':8,
      'a_deliberately_long_key_for_original_string_hash':9,'data':10,'current':11,'missing-key':None}
    results=[]
    for key,tag in expected.items():
        node=call(0x2f7f4,data['map'],queries[key])
        if tag is None:assert not node
        else:
            assert node, 'Original hash lookup cannot read current SDK key: '+key
            assert unpack(node+48,'<I')==(tag,),key
            if tag in [2,3,8]:assert call(0x9bfb28,node+40)=={'diamond':14,'amount':5,'type':3,'acknowledged':1}[key]
            if tag==10:
                vector=call(0x9c0e94,node+40);a,b,_=unpack(vector,'<QQQ')
                assert b-a==32 and call(0x9bfb28,a)==11 and call(0x9bfb28,a+16)==22
            if tag==11:assert call(0x9c0ea4,node+40)==unpack(node+40,'<Q')[0]
            if tag==9:
                pointer=unpack(node+40,'<Q')[0];text,length,_=unpack(pointer,'<QQQ')
                assert bytes(u.mem_read(text,length))==b'long values require a separately owned native string allocation'
        results.append(dict(key=key,found=bool(node),native_tag=tag))
    assert call(0x6769a8,data['map'],queries['diamond'],777)==14
    assert call(0x6769a8,data['map'],queries['missing-key'],777)==777
    return dict(native_build=609,native_sha256=digest,snapshot_sha256=hashlib.sha256(snapshot.read_bytes()).hexdigest(),
      original_lookup='0x2f7f4',original_integer_helper='0x6769a8',hash_and_string_equality_executed=True,
      modeled_external_calls=sorted(set(modeled)),physical_device_test=False,cases=results)


if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path)
    a=p.parse_args();report=json.dumps(check(a.binary,a.snapshot),indent=2)+'\n'
    if a.out:a.out.write_text(report)
    print(report)
