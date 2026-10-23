"""Use original GameApi quest-level lookup at the single private co-op setter call."""
import argparse,hashlib,json,struct,subprocess
from pathlib import Path
SOURCE='fdd3d57df6d6a0d09b30a3b35becb86f53a005c9a459205889aa6999acac89a0'
CAVE=0x21c2a00;END=0x21c2a80;SITE=0xc9b640
ASM='''.text
.p2align 2
.global st_catalog_level
st_catalog_level:
 stp x0,x1,[sp,#-32]!
 str x30,[sp,#16]
 adrp x9, st_record
 add x9,x9,:lo12:st_record
 ldr x9,[x9,#16]
 cbz x9, st_original
 bl st_api
 ldr w1,[x19,#0x334]
 ldrb w2,[sp,#8]
 bl st_lookup
 cbz x0, st_original
 ldr w9,[x0]
 ldr w10,[x19,#0x334]
 cmp w9,w10
 b.ne st_original
 ldrb w1,[x0,#4]
 cbz w1, st_original
 ldr x0,[sp]
 ldr x30,[sp,#16]
 add sp,sp,#32
 b st_setter
st_original:
 ldp x0,x1,[sp]
 ldr x30,[sp,#16]
 add sp,sp,#32
 b st_setter
'''
def main():
 p=argparse.ArgumentParser(description=__doc__)
 for n in ['source','output','ndk','work','old-profile','profile']:p.add_argument('--'+n,type=Path,required=True)
 a=p.parse_args();raw=a.source.read_bytes();assert hashlib.sha256(raw).hexdigest()==SOURCE
 old=json.loads(a.old_profile.read_text(encoding='utf-8'));old_code=bytes.fromhex(old['wrapperHex']);assert raw[CAVE:CAVE+len(old_code)]==old_code and not any(raw[CAVE+len(old_code):END])
 a.work.mkdir(parents=True,exist_ok=False);(a.work/'catalog.s').write_text(ASM,encoding='utf-8')
 t=a.ndk/'toolchains/llvm/prebuilt/windows-x86_64/bin'
 def run(xs):subprocess.run([str(x) for x in xs],check=True)
 run([t/'clang.exe','--target=aarch64-linux-android26','-c',a.work/'catalog.s','-o',a.work/'catalog.o'])
 run([t/'ld.lld.exe','-m','aarch64elf','-Ttext='+hex(CAVE),'--defsym=st_record=0x26764f0','--defsym=st_api=0xdce210','--defsym=st_lookup=0xdd3c48','--defsym=st_setter=0xba999c','--build-id=none','-e','st_catalog_level','-o',a.work/'catalog.elf',a.work/'catalog.o'])
 run([t/'llvm-objcopy.exe','-O','binary','--only-section=.text',a.work/'catalog.elf',a.work/'catalog.bin'])
 code=(a.work/'catalog.bin').read_bytes();assert len(code)<=END-CAVE
 out=bytearray(raw);out[CAVE:END]=code+bytes(END-CAVE-len(code));assert len(out)==len(raw)
 assert all(x==y or CAVE<=i<END for i,(x,y) in enumerate(zip(raw,out)))
 a.output.write_bytes(out);profile={'sourceSha256':SOURCE,'patchedSha256':hashlib.sha256(out).hexdigest(),'site':SITE,'wrapperRva':CAVE,'wrapperHex':code.hex(),'setterRva':0xba999c,'apiRva':0xdce210,'lookupRva':0xdd3c48,'mappingRecordRva':0x26764f0,'entryRulesChanged':False,'deviceTested':False}
 a.profile.write_text(json.dumps(profile,indent=2),encoding='utf-8');print(json.dumps(profile))
if __name__=='__main__':main()
