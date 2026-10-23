"""Redirect only the original loaded-ack UID read; preserve V80's other behavior."""
import argparse, hashlib, io, json, struct, subprocess, sys
from pathlib import Path

SOURCE = 'bd6ab7ef045e728853af46eb9aff794d1d6fa513c736f4e92229146807ed31a6'
SITE, CAVE, LIMIT = 0xc9f710, 0x21c2b00, 0x21c2cd0
sha = lambda b: hashlib.sha256(b).hexdigest()

def main():
    p = argparse.ArgumentParser(description=__doc__)
    for n in ['source', 'output', 'ndk', 'work', 'deps', 'profile']:
        p.add_argument('--'+n, type=Path, required=True)
    a = p.parse_args(); sys.path.insert(0, str(a.deps.resolve()))
    from elftools.elf.elffile import ELFFile
    raw = a.source.read_bytes()
    assert sha(raw) == SOURCE and not a.output.exists() and not a.work.exists()
    e = ELFFile(io.BytesIO(raw))
    idx, rx = next((i,s) for i,s in enumerate(e.iter_segments()) if s['p_type']=='PT_LOAD' and s['p_flags']==5)
    def off(at):
        return next(s['p_offset']+at-s['p_vaddr'] for s in e.iter_segments() if s['p_type']=='PT_LOAD' and s['p_vaddr']<=at<s['p_vaddr']+s['p_filesz'])
    original = struct.pack('<I', 0x94000000 | (((0xc951a4-SITE)//4)&0x3ffffff))
    assert raw[off(SITE):off(SITE)+4] == original
    # The caller uses x0 only. Preserve the original getter and all callee-saved
    # registers; the helper never stores to game data or touches packet bytes.
    asm = '''.text
.p2align 2
.global st_loaded_uid
st_loaded_uid:
 stp x19,x30,[sp,#-16]!
 bl st_uid
 mov x19,x0
 bl st_context
 ldrb w8,[x0,#0x2d1]
 cmp w8,#1
 b.ne st_done
 adrp x9,st_record
 add x9,x9,:lo12:st_record
 ldr x8,[x9,#8]
 cmp x8,#1
 b.ne st_done
 ldr x8,[x9,#16]
 cbz x8,st_done
 cmp x19,x8
 b.ne st_done
 mov x19,#1
st_done:
 mov x0,x19
 ldp x19,x30,[sp],#16
 ret
'''
    a.work.mkdir(parents=True)
    (a.work/'ack.s').write_text(asm, encoding='utf-8')
    t = a.ndk/'toolchains/llvm/prebuilt/windows-x86_64/bin'
    def run(args): subprocess.run([str(x) for x in args], check=True)
    run([t/'clang.exe','--target=aarch64-linux-android26','-c',a.work/'ack.s','-o',a.work/'ack.o'])
    run([t/'ld.lld.exe','-m','aarch64elf','-Ttext='+hex(CAVE),'--defsym=st_uid=0xc951a4','--defsym=st_context=0xd5c188','--defsym=st_record=0x26764f0','--build-id=none','-e','st_loaded_uid','-o',a.work/'ack.elf',a.work/'ack.o'])
    run([t/'llvm-objcopy.exe','-O','binary','--only-section=.text',a.work/'ack.elf',a.work/'ack.bin'])
    code = (a.work/'ack.bin').read_bytes(); end = CAVE+len(code)
    assert CAVE >= rx['p_filesz'] and end <= LIMIT and not any(raw[CAVE:end])
    for s in e.iter_sections():
        assert not (s['sh_flags']&2 and s['sh_type']!='SHT_NOBITS' and max(CAVE,s['sh_offset'])<min(end,s['sh_offset']+s['sh_size']))
    out = bytearray(raw); out[CAVE:end] = code
    branch = struct.pack('<I',0x94000000|(((CAVE-SITE)//4)&0x3ffffff))
    out[off(SITE):off(SITE)+4] = branch
    ph = e['e_phoff']+idx*e['e_phentsize']; struct.pack_into('<QQ',out,ph+32,end,end)
    allowed = set(range(CAVE,end)) | set(range(off(SITE),off(SITE)+4)) | set(range(ph+32,ph+48))
    assert len(out)==len(raw) and all(x==y or i in allowed for i,(x,y) in enumerate(zip(raw,out)))
    a.output.write_bytes(out)
    report = dict(sourceSha256=SOURCE,patchedSha256=sha(out),site=SITE,entryHex=branch.hex(),wrapperRva=CAVE,wrapperHex=code.hex(),uidRva=0xc951a4,contextRva=0xd5c188,recordRva=0x26764f0,resumeRva=SITE+4,gameDataWritten=False,packetWritten=False,barrierBypassed=False,deviceTested=False)
    a.profile.write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8'); print(json.dumps(report))

if __name__=='__main__': main()
