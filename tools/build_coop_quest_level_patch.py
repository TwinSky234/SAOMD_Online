"""Redirect only the original co-op start's quest-difficulty setter call.

Known private test event 4202021 resolves to catalog difficulty 2. This does
not change Party admission, readiness, room properties, inventory or rewards.
"""
import argparse, hashlib, io, json, struct, subprocess, sys
from pathlib import Path
SOURCE = '0c64a87b3c3ac1db579145ed59e43f41a56b5f16b85e37124f28d6b5bf709676'
SITE = 0xc9b640; CAVE = 0x21c2a00; SETTER = 0xba999c; RECORD = 0x26764f0
sha = lambda b: hashlib.sha256(b).hexdigest()

def bl(a,b):
    d=b-a
    if d%4 or not -(1<<27)<=d<(1<<27): raise ValueError('BL range')
    return struct.pack('<I',0x94000000|((d//4)&0x3ffffff))

def main():
    p=argparse.ArgumentParser()
    for n in ['source','output','ndk','work','deps','profile']:
        p.add_argument('--'+n,type=Path,required=True)
    a=p.parse_args();sys.path.insert(0,str(a.deps.resolve()))
    from elftools.elf.elffile import ELFFile
    raw=a.source.read_bytes();assert sha(raw)==SOURCE
    assert not a.output.exists() and not a.work.exists()
    a.work.mkdir(parents=True)
    e=ELFFile(io.BytesIO(raw));idx,rx=next((i,s) for i,s in enumerate(e.iter_segments()) if s['p_type']=='PT_LOAD' and s['p_flags']==5)
    def off(at):
        return next(s['p_offset']+at-s['p_vaddr'] for s in e.iter_segments() if s['p_type']=='PT_LOAD' and s['p_vaddr']<=at<s['p_vaddr']+s['p_filesz'])
    assert raw[off(SITE):off(SITE)+4]==bl(SITE,SETTER)
    # x19 is the Party object at this exact call; x0 is Context+1c8 and
    # w1 is the cached Party difficulty. Tail-branch preserves the original LR.
    asm='''.text
.p2align 2
.global st_coop_level
st_coop_level:
 adrp x9, st_record
 add x9,x9,:lo12:st_record
 ldr x9,[x9,#16]
 cbz x9, st_original
 ldr w9,[x19,#0x334]
 mov w10,#0x1e25
 movk w10,#0x40,lsl #16
 cmp w9,w10
 b.ne st_original
 cmp w1,#1
 b.ne st_original
 mov w1,#2
st_original:
 b st_setter
'''
    assert 4202021==0x401e25
    (a.work/'level.s').write_text(asm)
    t=a.ndk/'toolchains/llvm/prebuilt/windows-x86_64/bin'
    def run(args):subprocess.run([str(x) for x in args],check=True)
    run([t/'clang.exe','--target=aarch64-linux-android26','-c',a.work/'level.s','-o',a.work/'level.o'])
    run([t/'ld.lld.exe','-m','aarch64elf','-Ttext='+hex(CAVE),'--defsym=st_record='+hex(RECORD),'--defsym=st_setter='+hex(SETTER),'--build-id=none','-e','st_coop_level','-o',a.work/'level.elf',a.work/'level.o'])
    run([t/'llvm-objcopy.exe','-O','binary','--only-section=.text',a.work/'level.elf',a.work/'level.bin'])
    code=(a.work/'level.bin').read_bytes();end=CAVE+len(code)
    assert CAVE>=rx['p_filesz'] and end<=0x21c2cd0 and not any(raw[CAVE:end])
    for s in e.iter_sections():
        assert not(s['sh_flags']&2 and s['sh_type']!='SHT_NOBITS' and max(CAVE,s['sh_offset'])<min(end,s['sh_offset']+s['sh_size']))
    out=bytearray(raw);out[CAVE:end]=code;out[off(SITE):off(SITE)+4]=bl(SITE,CAVE)
    ph=e['e_phoff']+idx*e['e_phentsize'];struct.pack_into('<QQ',out,ph+32,end,end)
    allowed=set(range(CAVE,end))|set(range(off(SITE),off(SITE)+4))|set(range(ph+32,ph+48))
    assert len(out)==len(raw) and all(x==y or i in allowed for i,(x,y) in enumerate(zip(raw,out)))
    a.output.write_bytes(out)
    report={'sourceSha256':SOURCE,'patchedSha256':sha(out),'site':SITE,'wrapperRva':CAVE,'wrapperHex':code.hex(),'patchedHex':bl(SITE,CAVE).hex(),'setterRva':SETTER,'mappingRecordRva':RECORD,'questId':4202021,'fromDifficulty':1,'toDifficulty':2,'sharedSetterUnchanged':True,'entryRulesChanged':False,'deviceTested':False}
    a.profile.write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report))

if __name__=='__main__':main()
