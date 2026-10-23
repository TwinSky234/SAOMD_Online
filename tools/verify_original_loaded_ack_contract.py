"""Check the original build510 and build555 loaded-ack handler instructions.

Static evidence only. Does not prove delivery, ready-list contents or gameplay.
"""
import argparse, hashlib, json, sys
from pathlib import Path

def inspect(path, digest, mode, expected):
    from capstone import Cs, CS_ARCH_ARM, CS_ARCH_ARM64, CS_MODE_THUMB, CS_MODE_LITTLE_ENDIAN
    from elftools.elf.elffile import ELFFile
    raw=path.read_bytes()
    assert hashlib.sha256(raw).hexdigest()==digest
    with path.open('rb') as f:
        e=ELFFile(f)
        loads=[s for s in e.iter_segments() if s['p_type']=='PT_LOAD']
    md=Cs(CS_ARCH_ARM if mode=='thumb' else CS_ARCH_ARM64,
          CS_MODE_THUMB if mode=='thumb' else CS_MODE_LITTLE_ENDIAN)
    rows=[]
    for va,text in expected:
        s=next(s for s in loads if s['p_vaddr']<=va<s['p_vaddr']+s['p_filesz'])
        off=s['p_offset']+va-s['p_vaddr']
        i=next(md.disasm(raw[off:off+4],va))
        actual=i.mnemonic+' '+i.op_str
        assert actual==text,(hex(va),actual,text)
        rows.append({'rva':hex(va),'instruction':actual,'bytes':i.bytes.hex()})
    return {'sha256':digest,'mode':mode,'instructions':rows}

def main():
    p=argparse.ArgumentParser(description=__doc__)
    for name in ['original','build555','deps','output']:
        p.add_argument('--'+name,type=Path,required=True)
    a=p.parse_args();sys.path.insert(0,str(a.deps.resolve()))
    original=inspect(a.original,'dbbda2fdaf401fdf722347f2b6293ccfc7fd68604197b458c7c62bc3778c2b96','thumb',[
        (0x699594,'cmp r0, #0x43'),(0x69959a,'bl #0x692ec4'),
        (0x6995a2,'bl #0x709c34'),(0x6995a6,'add.w r0, r0, #0x324'),
        (0x6995b0,'bl #0x5e70c8'),(0x6995b4,'movs r1, #1'),(0x6995b6,'strb r1, [r0]')])
    current=inspect(a.build555,'76c67502ba8fac19d931c11bbfeaa3bbbbf83ead826c5ba6670b2ffe2ec72b44','arm64',[
        (0xc9f704,'cmp w8, #0x43'),(0xc9f710,'bl #0xc951a4'),
        (0xc9f718,'bl #0xd5c188'),(0xc9f720,'add x0, x0, #0x550'),
        (0xc9f728,'bl #0xb8ad6c'),(0xc9f72c,'mov w8, #1'),(0xc9f730,'strb w8, [x0]')])
    report={'scope':'static-loaded-ack-contract','messageType':0x43,
        'original':original,'build555':current,
        'meaning':'Both handlers read the packet UID, index a context map by that UID and set its byte to 1.',
        'runtimeDeliveryVerified':False,'barrierBypassed':False}
    with a.output.open('x',encoding='utf-8') as out:json.dump(report,out,indent=2);out.write('\n')
    print(json.dumps({'originalInstructions':7,'build555Instructions':7,'runtimeDeliveryVerified':False}))

if __name__=='__main__':main()
