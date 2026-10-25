"""Read-only original Photon/listener vtables for the iOS port.

RTTI identifies classes, not the semantic name of each virtual method. Keep all
bindings disabled until callback semantics, object fields and thread are proved.
"""
import argparse,hashlib,json,re,struct
from pathlib import Path
import lief

TARGETS=['N8l_client12NetworkLogicE','N8l_client11TownNetworkE','N8l_client12PartyNetworkE',
 'N9ExitGames13LoadBalancing6ClientE','N9ExitGames13LoadBalancing8ListenerE','N9ExitGames6Photon10PhotonPeerE']
def recover(path):
    raw=path.read_bytes();digest=hashlib.sha256(raw).hexdigest()
    assert digest=='30e8c558f98cb9aa59d932324c10f21e8349ecc051e716edbc0d7820f7dd1d3e'
    m=lief.MachO.parse(str(path)).at(0);base=m.imagebase
    segments=[s for s in m.segments if s.file_size]
    text=next(s for s in m.sections if s.name=='__text')
    def va(o):
        s=next(s for s in segments if s.file_offset<=o<s.file_offset+s.file_size);return s.virtual_address+o-s.file_offset
    def off(a):
        s=next(s for s in segments if s.virtual_address<=a<s.virtual_address+s.file_size);return s.file_offset+a-s.virtual_address
    words={};refs={}
    for s in segments:
        if s.name not in ['__DATA','__DATA_CONST']:continue
        for o in range(s.file_offset,s.file_offset+s.file_size-7,8):
            a=va(o);v=struct.unpack_from('<Q',raw,o)[0];words[a]=v;refs.setdefault(v,[]).append(a)
    results=[]
    for name in TARGETS:
        at=raw.find(name.encode()+b'\0');assert at>=0,name
        typeinfos=[p-8 for p in refs.get(va(at),[])]
        tables=[]
        for info in typeinfos:
            for p in refs.get(info,[]):
                adjustment=words.get(p-8,0xffffffffffffffff)
                signed=adjustment if adjustment<1<<63 else adjustment-(1<<64)
                if signed>0 or signed < -0x10000:continue
                address=p+8;functions=[]
                while text.virtual_address<=words.get(address+len(functions)*8,0)<text.virtual_address+text.size:
                    value=words[address+len(functions)*8];index=len(functions);o=off(value)
                    functions.append(dict(slot=index,rva=hex(value-base),prefix16=raw[o:o+16].hex(),semantic_name_verified=False))
                    assert len(functions)<=256
                if functions:tables.append(dict(vtable=hex(address-base),offset_to_top=signed,functions=functions))
        # Pure abstract Listener may use imported pure-virtual stubs instead of
        # in-image executable entries. Do not fabricate missing callback slots.
        results.append(dict(rtti=name,tables=tables))
    return dict(native_build=609,native_sha256=digest,enabled=False,physical_device_validated=False,
      limitation='RTTI/function identities only; not verified connection/callback behavior',classes=results)
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('--out',type=Path,required=True);a=p.parse_args()
    r=recover(a.binary);a.out.write_text(json.dumps(r,indent=2)+'\n')
    print(json.dumps([dict(rtti=c['rtti'],tables=[len(t['functions']) for t in c['tables']]) for c in r['classes']]))
