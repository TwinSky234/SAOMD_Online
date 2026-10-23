"""Delay the original co-op battle party UI until a local actor exists.

No actor, identity, control or combat data is invented. The next original actor
registration can call the unchanged UI body again after local initialization.
"""
import argparse,hashlib,io,json,struct,subprocess,sys
from pathlib import Path
SOURCE='bc6b99a8deb457ae56bd271c0752291650ffd40eb504b0673507a6f554b40003'
SITE=0x125475c;CAVE=0x21c2a80
sha=lambda b:hashlib.sha256(b).hexdigest()
p=argparse.ArgumentParser()
for n in ['source','output','ndk','work','deps','profile']:p.add_argument('--'+n,type=Path,required=True)
a=p.parse_args();sys.path.insert(0,str(a.deps.resolve()))
from elftools.elf.elffile import ELFFile
raw=a.source.read_bytes();assert sha(raw)==SOURCE and not a.output.exists() and not a.work.exists()
a.work.mkdir(parents=True);e=ELFFile(io.BytesIO(raw));idx,rx=next((i,s)for i,s in enumerate(e.iter_segments())if s['p_type']=='PT_LOAD'and s['p_flags']==5)
def off(at):return next(s['p_offset']+at-s['p_vaddr']for s in e.iter_segments()if s['p_type']=='PT_LOAD'and s['p_vaddr']<=at<s['p_vaddr']+s['p_filesz'])
assert raw[off(SITE):off(SITE)+4]==bytes.fromhex('eb2bb86d')
asm='''.text
.p2align 2
.global st_battle_ui
st_battle_ui:
 stp x0,x1,[sp,#-32]!
 str x30,[sp,#16]
 bl st_context
 ldrb w9,[x0,#0x2d1]
 cbz w9, st_continue
 adrp x9, st_record
 add x9,x9,:lo12:st_record
 ldr x9,[x9,#16]
 cbz x9, st_continue
 bl st_engine
 bl st_local_actor
 cbnz x0, st_continue
 ldr x30,[sp,#16]
 ldp x0,x1,[sp],#32
 ret
st_continue:
 ldr x30,[sp,#16]
 ldp x0,x1,[sp],#32
 stp d11,d10,[sp,#-128]!
 b st_body
'''
(a.work/'ui.s').write_text(asm);t=a.ndk/'toolchains/llvm/prebuilt/windows-x86_64/bin'
def run(args):subprocess.run([str(x)for x in args],check=True)
run([t/'clang.exe','--target=aarch64-linux-android26','-c',a.work/'ui.s','-o',a.work/'ui.o'])
run([t/'ld.lld.exe','-m','aarch64elf','-Ttext='+hex(CAVE),'--defsym=st_context=0xd5c188','--defsym=st_record=0x26764f0','--defsym=st_engine=0xb7e6a0','--defsym=st_local_actor=0xb8517c','--defsym=st_body='+hex(SITE+4),'--build-id=none','-e','st_battle_ui','-o',a.work/'ui.elf',a.work/'ui.o'])
run([t/'llvm-objcopy.exe','-O','binary','--only-section=.text',a.work/'ui.elf',a.work/'ui.bin'])
code=(a.work/'ui.bin').read_bytes();end=CAVE+len(code)
assert CAVE>=rx['p_filesz']and end<=0x21c2cd0 and not any(raw[CAVE:end])
for s in e.iter_sections():assert not(s['sh_flags']&2 and s['sh_type']!='SHT_NOBITS'and max(CAVE,s['sh_offset'])<min(end,s['sh_offset']+s['sh_size']))
out=bytearray(raw);out[CAVE:end]=code;branch=struct.pack('<I',0x14000000|(((CAVE-SITE)//4)&0x3ffffff));out[off(SITE):off(SITE)+4]=branch
ph=e['e_phoff']+idx*e['e_phentsize'];struct.pack_into('<QQ',out,ph+32,end,end)
allowed=set(range(CAVE,end))|set(range(off(SITE),off(SITE)+4))|set(range(ph+32,ph+48))
assert len(raw)==len(out)and all(x==y or i in allowed for i,(x,y)in enumerate(zip(raw,out)))
a.output.write_bytes(out)
report={'sourceSha256':SOURCE,'patchedSha256':sha(out),'site':SITE,'entryHex':branch.hex(),'wrapperRva':CAVE,'wrapperHex':code.hex(),'contextRva':0xd5c188,'engineRva':0xb7e6a0,'localActorRva':0xb8517c,'recordRva':0x26764f0,'resumeRva':SITE+4,'deviceTested':False,'actorOrInventoryWritten':False}
a.profile.write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report))
