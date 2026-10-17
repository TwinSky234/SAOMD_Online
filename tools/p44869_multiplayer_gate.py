"""Prepare-only original Photon connect-gate repair for exact P4.48.69.

No installer, network access, credentials, database access, or global mode toggle.
The candidate is NOT playable until a compatible private transport/auth path exists.
"""
from __future__ import annotations
import argparse
import copy
import hashlib
import io
import json
from pathlib import Path
import struct
import zipfile

APK_SHA = 'f20db7fc336b0b5610533c5c1b9531ade374aad183937200a762a81606251b7f'
ELF_SHA = '76c67502ba8fac19d931c11bbfeaa3bbbbf83ead826c5ba6670b2ffe2ec72b44'
BOOT_SHA = 'ec0e6f74ca185ee5c0032e73c05c5fead2e289bfd4ef56a222d8f78937b81966'
LIB = 'lib/arm64-v8a/libcocos2dcpp.so'
BOOT = 'lib/arm64-v8a/libsaomd_boot.js.so'
SITE = 0xc8a338
ORIGINAL = bytes.fromhex('c8180037')  # TBNZ W8,#0,0xc8a650
NOP = bytes.fromhex('1f2003d5')

def digest(data):
    return hashlib.sha256(data).hexdigest()

def offset_at(image, address, length):
    if image[:6] != b'\x7fELF\x02\x01' or len(image)<64:
        raise ValueError('expected ELF64 little endian')
    if struct.unpack_from('<H',image,18)[0] != 183:
        raise ValueError('expected AArch64')
    phoff=struct.unpack_from('<Q',image,32)[0]
    stride,count=struct.unpack_from('<HH',image,54)
    if stride<56 or count>128 or phoff+stride*count>len(image):
        raise ValueError('invalid ELF segment table')
    for i in range(count):
        kind,flags,off,va,_,size,memsz,_=struct.unpack_from('<IIQQQQQQ',image,phoff+i*stride)
        if kind==1 and flags&1 and va<=address and address+length<=va+size:
            if size>memsz or off+size>len(image):raise ValueError('invalid executable segment')
            return off+address-va
    raise ValueError('instruction outside executable file-backed segment')

def decode_tbnz(word, pc):
    if word&0x7f000000!=0x37000000:
        raise ValueError('expected TBNZ')
    imm=(word>>5)&0x3fff
    if imm&0x2000:imm-=0x4000
    bit=((word>>31)<<5)|((word>>19)&31)
    return word&31,bit,pc+4*imm

def patch_native(image):
    if digest(image)!=ELF_SHA:raise ValueError('wrong P4.48.69 native SHA-256')
    guard=offset_at(image,0xc8a330,16)
    if image[guard:guard+16]!=bytes.fromhex('0b67fc9708000012c8180037b50f0594'):
        raise ValueError('connect guard context mismatch')
    at=offset_at(image,SITE,4)
    if decode_tbnz(int.from_bytes(image[at:at+4],'little'),SITE)!=(8,0,0xc8a650):
        raise ValueError('unexpected register/bit/early-return branch target')
    predicate=offset_at(image,0xba3f5c,8)
    if image[predicate:predicate+8]!=bytes.fromhex('e0030032c0035fd6'):
        raise ValueError('offline predicate mismatch')
    changed=image[:at]+NOP+image[at+4:]
    assert changed[:at]==image[:at] and changed[at+4:]==image[at+4:]
    assert changed[predicate:predicate+8]==image[predicate:predicate+8]
    return changed,dict(rva=hex(SITE),file_offset=hex(at),before=ORIGINAL.hex(),
                        after=NOP.hex(),source_sha256=ELF_SHA,candidate_sha256=digest(changed))

def is_signature(name):
    upper=name.upper()
    return upper.startswith('META-INF/') and (upper.endswith(('.SF','.RSA','.DSA','.EC')) or upper=='META-INF/MANIFEST.MF')

def prepare(source: Path, output: Path):
    raw=source.read_bytes()
    if digest(raw)!=APK_SHA:raise ValueError('wrong signed P4.48.69 source APK')
    with zipfile.ZipFile(io.BytesIO(raw)) as z:
        infos=z.infolist()
        if len({i.filename for i in infos})!=len(infos):raise ValueError('duplicate ZIP entries')
        if z.testzip() is not None:raise ValueError('source CRC failure')
        entries={i.filename:z.read(i) for i in infos}
        if digest(entries[BOOT])!=BOOT_SHA:raise ValueError('wrong working boot payload')
        native,evidence=patch_native(entries[LIB])
        result=io.BytesIO()
        with zipfile.ZipFile(result,'w') as out:
            out.comment=z.comment
            for info in infos:
                if not is_signature(info.filename):
                    out.writestr(copy.copy(info),native if info.filename==LIB else entries[info.filename])
    candidate=result.getvalue()
    with zipfile.ZipFile(io.BytesIO(candidate)) as z:
        if z.testzip() is not None:raise ValueError('candidate CRC failure')
        for name,data in entries.items():
            if is_signature(name) or name==LIB:continue
            if z.read(name)!=data:raise ValueError('unrelated payload changed: '+name)
        if digest(z.read(BOOT))!=BOOT_SHA:raise ValueError('working boot changed')
    report=dict(scope='p44869-native-connect-gate-research',release_ready=False,
                installed=False,database_changes=False,server_compatibility_verified=False,
                source_apk_sha256=APK_SHA,unsigned_candidate_sha256=digest(candidate),
                patch=evidence,working_boot_preserved=True,all_other_payloads_preserved=True,
                limitation='Unlocks one native connect guard only; original host/auth remain. Not a working multiplayer build.')
    output.mkdir(parents=True,exist_ok=True)
    destination=output/'P44869-original-connect-gate-RESEARCH-UNSIGNED.apk'
    report_path=output/'connect-gate-candidate.json'
    if destination.exists() or report_path.exists():raise FileExistsError('candidate output already exists')
    with destination.open('xb') as stream:stream.write(candidate)
    with report_path.open('x',encoding='utf-8') as stream:json.dump(report,stream,indent=2)
    return report

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--source-apk',required=True,type=Path)
    p.add_argument('--output',required=True,type=Path)
    a=p.parse_args();print(json.dumps(prepare(a.source_apk,a.output),indent=2))
