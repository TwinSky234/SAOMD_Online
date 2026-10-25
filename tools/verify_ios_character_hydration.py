"""Execute original build609 character constructor/hydrator on real IPA masters.

Native constructor, ValueMap reads, master lookup, protected fields and stat
calculations are not replaced. Host bindings supply file bytes, allocation/RNG
and libc primitives. The IPA, accounts and saves are opened read-only or absent.
"""
import argparse,hashlib,json,struct,zipfile,math
from pathlib import Path
import lief
from unicorn import Uc,UC_ARCH_ARM64,UC_MODE_ARM,UC_HOOK_CODE
from unicorn.arm64_const import *
from ios_snapshot_memory import relocate_snapshot

NATIVE_SHA='30e8c558f98cb9aa59d932324c10f21e8349ecc051e716edbc0d7820f7dd1d3e'
MASTER_SHA={
 'data/character.bin':'9c943292b9e838e2824a8223e86486563cf320d61ba06d348c815d09cafcbbcf',
 'data/character_max_level_rarity.bin':'1493e33581d9783541adb0b01900d95027fecfe111a37f655ce4726dff867c7b',
 'data/define.bin':'783959461ff504b4cf38a2f4ff090da72a23dbe648b5596f2e6fddcce62e4157',
 'data/character_color.bin':'eefd4fc1ec41654f0058970df20ae9d16f80efbf72aa136129d3c1e68cdb50df',
 'data/slot_skill.bin':'e9c9eb30607d4d0762aa248cfa65b1c8993653fa66be38d1e00b728a425a2b39'}
class Machine:
    def __init__(self,binary,snapshot,ipa):
        self.raw=binary.read_bytes();assert hashlib.sha256(self.raw).hexdigest()==NATIVE_SHA
        self.m=lief.MachO.parse(str(binary)).at(0);self.base=self.m.imagebase
        self.u=Uc(UC_ARCH_ARM64,UC_MODE_ARM);end=max(s.virtual_address+s.virtual_size for s in self.m.segments)
        self.u.mem_map(self.base,(end-self.base+4095)&~4095)
        for s in self.m.segments:
            if s.file_size:self.u.mem_write(s.virtual_address,self.raw[s.file_offset:s.file_offset+s.file_size])
        data=relocate_snapshot(json.loads(snapshot.read_text()));self.snapshot=data
        pages=set()
        for r in data['regions']:
            n=len(bytes.fromhex(r['hex']));pages.update(range(r['address']&~4095,(r['address']+n+4095)&~4095,4096))
        for page in sorted(pages):self.u.mem_map(page,4096)
        for r in data['regions']:self.u.mem_write(r['address'],bytes.fromhex(r['hex']))
        self.heap,self.stack=0x6000000000,0x7000000000
        self.u.mem_map(self.heap,0x2000000);self.u.mem_map(self.stack,0x20000)
        self.stop,self.search_return=self.stack+0x100,self.stack+0x200
        self.cursor=self.heap+0x10000;self.allocations={};self.frees=set();self.rng=0;self.last=[];self.modeled=set();self.searches=[]
        self.master=self.heap+0x2000;self.api=self.heap+0x6000;self.field_reads=[]
        self.archive=zipfile.ZipFile(ipa) if ipa else None;self.files={};self.loaded={}
        for i in range(500):
            p=self.rva_read(0x123cbc0+i*8,'<Q')[0]-self.base
            if not 0<=p<0x1090000:break
            name=self.raw[p:p+160].split(b'\0')[0].decode('ascii')
            if not name.startswith('data/') or not name.endswith('.bin'):break
            self.files[i]=name
        assert self.files[5]=='data/character.bin' and self.files[78]=='data/character_level.bin' and self.files[103]=='data/character_max_level_rarity.bin'
        self.u.hook_add(UC_HOOK_CODE,self.hook)
    def rva_read(self,p,fmt):
        address=self.base+p;s=next(s for s in self.m.segments if s.virtual_address<=address<s.virtual_address+s.file_size)
        return struct.unpack_from(fmt,self.raw,s.file_offset+address-s.virtual_address)
    def read(self,p,fmt):return struct.unpack(fmt,self.u.mem_read(p,struct.calcsize(fmt)))
    def put(self,p,fmt,*v):self.u.mem_write(p,struct.pack(fmt,*v))
    def allocate(self,n):
        assert 0<=n<0x100000;p=self.cursor;self.cursor+=(max(n,1)+15)&~15
        assert self.cursor<self.heap+0x2000000;self.allocations[p]=n;return p
    def string(self,p,data):
        if len(data)<=22:self.u.mem_write(p,data+bytes(23-len(data))+bytes([len(data)]))
        else:
            backing=self.allocate(len(data)+1);self.u.mem_write(backing,data+b'\0');self.put(p,'<QQQ',backing,len(data),0x8000000000000000|(len(data)+1))
    def string_bytes(self,p):
        inline=bytes(self.u.mem_read(p,24));n=inline[23]
        if n&128:
            address,n,_=self.read(p,'<QQQ');assert n<65536;return bytes(self.u.mem_read(address,n))
        assert n<=22;return inline[:n]
    def file(self,wrapper):
        offset=wrapper-self.master;assert offset>=0 and offset%16==0,hex(offset)
        i=offset//16;name=self.files[i]
        if i not in self.loaded:
            data=self.archive.read('Payload/QAGL.app/en/'+name)
            assert 0<len(data)<0x10000000
            if name in MASTER_SHA:assert hashlib.sha256(data).hexdigest()==MASTER_SHA[name],name
            address=0x8000000000+i*0x10000000;self.u.mem_map(address,(len(data)+4095)&~4095);self.u.mem_write(address,data)
            self.loaded[i]=dict(address=address,bytes=len(data),name=name,sha256=hashlib.sha256(data).hexdigest())
        return self.loaded[i]['address']
    def finish_host(self):self.u.reg_write(UC_ARM64_REG_PC,self.u.reg_read(UC_ARM64_REG_X30))
    def search_next(self):
        state=self.searches[-1]
        if state['lo']>=state['hi']:
            self.searches.pop();self.u.reg_write(UC_ARM64_REG_X0,0);self.u.reg_write(UC_ARM64_REG_PC,state['return']);return
        state['mid']=(state['lo']+state['hi'])//2
        self.u.reg_write(UC_ARM64_REG_X0,state['key']);self.u.reg_write(UC_ARM64_REG_X1,state['base']+state['mid']*state['size'])
        self.u.reg_write(UC_ARM64_REG_X30,self.search_return);self.u.reg_write(UC_ARM64_REG_PC,state['compare'])
    def hook(self,machine,address,size,_):
        self.last.append(hex(address-self.base));self.last[:]=self.last[-24:]
        regs=[UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2,UC_ARM64_REG_X3,UC_ARM64_REG_X4]
        x0,x1,x2,x3,x4=[machine.reg_read(r) for r in regs];off=address-self.base
        if off in [0x6769a8,0x6769e8,0x676a6c,0x676b10,0x676b50,0x676b88]:
            self.field_reads.append(dict(key=self.string_bytes(x1).decode(),reader=hex(off),fallback=x2 if off in [0x6769a8,0x6769e8,0x676a6c,0x676b10] else None))
        if address==self.search_return:
            state=self.searches[-1];result=struct.unpack('<i',struct.pack('<I',x0&0xffffffff))[0]
            if result==0:
                self.searches.pop();machine.reg_write(UC_ARM64_REG_X0,state['base']+state['mid']*state['size']);machine.reg_write(UC_ARM64_REG_PC,state['return']);return
            if result<0:state['hi']=state['mid']
            else:state['lo']=state['mid']+1
            self.search_next();return
        if off in [0xdaf3f4,0xdaf400,0xdaf40c]:machine.reg_write(UC_ARM64_REG_X0,self.allocate(x0));self.modeled.add('allocation')
        elif off in [0xdaf3b8,0xdaf3d0,0xdaf1c0]:
            if x0:assert x0 in self.allocations and x0 not in self.frees,('invalid free',hex(x0));self.frees.add(x0)
            self.modeled.add('free')
        elif off==0x6af634:machine.reg_write(UC_ARM64_REG_X0,self.heap+0x100);self.modeled.add('RNG_singleton')
        elif off==0x6af7fc:
            assert x0==self.heap+0x100 and x1<=x2<65536;self.rng+=1
            machine.reg_write(UC_ARM64_REG_X0,x1+(self.rng*17)%(x2-x1+1));self.modeled.add('bounded_RNG')
        elif off==0x66409c:machine.reg_write(UC_ARM64_REG_X0,self.master);self.modeled.add('master_singleton')
        elif off==0x3fbe0c:machine.reg_write(UC_ARM64_REG_X0,self.api);self.modeled.add('empty_game_api_singleton')
        elif off==0xbc07f0:machine.reg_write(UC_ARM64_REG_X0,self.file(x0));self.modeled.add('original_IPA_file_IO')
        elif off==0xdaf82c:
            assert 0<x2<1000000 and 0<x3<256
            self.searches.append(dict(key=x0,base=x1,lo=0,hi=x2,size=x3,compare=x4,**{'return':machine.reg_read(UC_ARM64_REG_X30)}))
            self.modeled.add('libc_bsearch_with_original_comparator');self.search_next();return
        elif off==0xdaefb0:
            n=max(x0,2);assert n<100000
            while any(n%d==0 for d in range(2,int(n**0.5)+1)):n+=1
            machine.reg_write(UC_ARM64_REG_X0,n);self.modeled.add('libcxx_next_prime')
        elif off in [0xdb036c,0xdb0378]:machine.mem_write(x0,bytes(machine.mem_read(x1,x2)));self.modeled.add('memcpy' if off==0xdb036c else 'memmove')
        elif off==0xdb0360:
            a,b=bytes(machine.mem_read(x0,x2)),bytes(machine.mem_read(x1,x2));machine.reg_write(UC_ARM64_REG_X0,((a>b)-(a<b))&((1<<64)-1));self.modeled.add('memcmp')
        elif off==0x5740c0:
            text=bytearray()
            while len(text)<65536:
                byte=machine.mem_read(x1+len(text),1)[0]
                if not byte:break
                text.append(byte)
            self.string(x0,bytes(text));self.modeled.add('libcxx_string_constructor')
        elif off in [0xdaf088,0xdaf0ac]:
            text=self.string_bytes(x1)
            if off==0xdaf0ac and machine.mem_read(x0+23,1)[0]&128:
                old=self.read(x0,'<Q')[0];assert old in self.allocations and old not in self.frees;self.frees.add(old)
            self.string(x0,text);self.modeled.add('libcxx_string_copy_or_assign')
        elif off==0xdb0c0c:
            n=0
            while machine.mem_read(x0+n,1)[0]:n+=1;assert n<65536
            machine.reg_write(UC_ARM64_REG_X0,n);self.modeled.add('strlen')
        elif off==0xdb0684:
            a=struct.unpack('<f',struct.pack('<I',machine.reg_read(UC_ARM64_REG_S0)))[0]
            b=struct.unpack('<f',struct.pack('<I',machine.reg_read(UC_ARM64_REG_S1)))[0]
            value=math.pow(a,b);machine.reg_write(UC_ARM64_REG_S0,struct.unpack('<I',struct.pack('<f',value))[0]);self.modeled.add('libm_powf')
        elif off==0xdafae4:raise AssertionError(('original protected-value tamper abort',self.last))
        else:return
        self.finish_host()
    def call(self,offset,*args):
        for r,v in zip([UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2,UC_ARM64_REG_X3],args):self.u.reg_write(r,v)
        self.u.reg_write(UC_ARM64_REG_SP,self.stack+0x1f000);self.u.reg_write(UC_ARM64_REG_X30,self.stop)
        try:self.u.emu_start(self.base+offset,self.stop,count=3000000)
        except Exception as e:raise AssertionError((hex(offset),self.last,str(e))) from e
        assert self.u.reg_read(UC_ARM64_REG_PC)==self.stop,(hex(offset),'did not return',self.last)
        return self.u.reg_read(UC_ARM64_REG_X0)
    def lookup(self,root,key):
        query=self.heap+0xf000;self.string(query,key.encode());node=self.call(0x2f7f4,root,query);assert node,key;return node+40
    def map(self,value):return self.call(0x9c0ea4,value)

def check(binary,snapshot,ipa):
    m=Machine(binary,snapshot,ipa)
    draw=m.map(m.lookup(m.snapshot['map'],'scout_draw'));data=m.map(m.lookup(draw,'data'))
    value=m.lookup(data,'items');assert m.read(value+8,'<i')==(10,)
    vector=m.read(value,'<Q')[0];start,end,_=m.read(vector,'<QQQ');assert end-start==16
    native_map=m.map(start);obj=m.heap+0xa000
    m.u.mem_write(obj-16,b'G'*16);m.u.mem_write(obj+0x830,b'H'*16)
    m.call(0x2b0a4,obj);m.put(obj+0x68,'<Q',123456789)
    m.call(0x23216c,obj,native_map)
    assert m.read(obj+0x10,'<I')==(96,) and m.read(obj+0x68,'<Q')==(123456789,)
    assert m.call(0x900c,obj+0x18)==35001 and m.call(0xcc74,obj+0x70)==1
    stats=[m.call(0xcc74,obj+0x438+i*0x28) for i in range(10)]
    assert any(stats) and all(0<=n<1000000 for n in stats),stats
    assert bytes(m.u.mem_read(obj-16,16))==b'G'*16 and bytes(m.u.mem_read(obj+0x830,16))==b'H'*16
    overlay=m.map(m.lookup(m.snapshot['map'],'hydration_overlay'))
    def metadata():
        out={}
        for name,offset,stride in [('groups',0x798,4),('slots',0x778,16),('sorties',0x818,16)]:
            begin,end,capacity=m.read(obj+offset,'<QQQ');assert begin<=end<=capacity and (end-begin)%stride==0
            out[name]=bytes(m.u.mem_read(begin,end-begin)).hex() if begin else ''
        begin,end,_=m.read(obj+0x7b0,'<QQQ');assert (end-begin)%16==0
        out['colors']=[m.call(0x900c,m.read(p,'<Q')[0]+0x10) for p in range(begin,end,16)]
        out['dungeon']=m.read(obj+0x2bc,'<Iiii')
        return out
    m.call(0x23216c,obj,overlay);rich=metadata()
    assert rich['groups']==struct.pack('<II',11,12).hex() and rich['colors']==[0],rich
    assert rich['slots']==struct.pack('<IIii',1,0,4,6).hex(),rich
    assert rich['sorties']==struct.pack('<Iiii',7,2,1,600).hex() and rich['dungeon']==(123,4,1,900),rich
    m.call(0x23216c,obj,native_map);cleared=metadata()
    assert cleared!=rich and not cleared['groups'] and not cleared['slots'] and not cleared['colors'],cleared
    m.call(0x23216c,obj,overlay)
    m.call(0x23216c,obj,overlay);assert metadata()==rich
    assert m.call(0x900c,obj+0x18)==35001 and m.call(0xcc74,obj+0x70)==1
    assert m.read(obj+0x10,'<I')==(96,) and m.read(obj+0x68,'<Q')==(123456789,)
    assert bytes(m.u.mem_read(obj-16,16))==b'G'*16 and bytes(m.u.mem_read(obj+0x830,16))==b'H'*16
    level_value=m.lookup(native_map,'level');assert m.read(level_value+8,'<i')==(2,)
    m.put(level_value,'<i',80);m.call(0x23216c,obj,native_map)
    high_stats=[m.call(0xcc74,obj+0x438+i*0x28) for i in range(10)]
    assert high_stats[0]>stats[0] and high_stats[2]>stats[2],high_stats
    m.call(0x23216c,obj,overlay);m.call(0x23216c,obj,overlay)
    assert m.call(0xcc74,obj+0x70)==80 and metadata()==rich
    assert m.read(obj+0x10,'<I')==(96,) and m.read(obj+0x68,'<Q')==(123456789,)
    assert bytes(m.u.mem_read(obj-16,16))==b'G'*16 and bytes(m.u.mem_read(obj+0x830,16))==b'H'*16
    return dict(native_sha256=NATIVE_SHA,original_constructor_executed=True,original_full_hydrator_executed=True,
        duplicate_metadata=rich,missing_metadata_regression_reproduced=True,owned_overlay_repeat_preserved=True,
        level80_master_stats=high_stats,level80_duplicate_preserved=True,
        master_id=35001,native_id=96,level=1,owner=123456789,stats=stats,master_files=list(m.loaded.values()),
        modeled=sorted(m.modeled),hydrator_fields=m.field_reads,physical_device_test=False,account_or_formation_accessed=False)
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('ipa',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
    result=json.dumps(check(a.binary,a.snapshot,a.ipa),indent=2)+'\n'
    if a.out:a.out.write_text(result)
    print(result)
