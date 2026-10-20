"""Build-only patch of two Party slot UID read calls; leave Photon getter untouched."""
import argparse,hashlib,io,json,struct,subprocess,sys
from pathlib import Path
SOURCE='dfb3bf429bceca1094c9b77889640bd125047bbfa46baff78d8a937266687471'
CAVE=0x21c2910;RECORD=0x26764f0;GETTER=0x16ec128;TOWN=0x2278c58;SITES=[0xc9a274,0xc9bfa0]
def sha(b):return hashlib.sha256(b).hexdigest()
def bl(a,b):
 d=b-a
 if d%4 or not -(1<<27)<=d<(1<<27):raise ValueError('BL range')
 return struct.pack('<I',0x94000000|((d//4)&0x3ffffff))
def main():
 p=argparse.ArgumentParser();p.add_argument('--source',type=Path,required=True);p.add_argument('--output',type=Path,required=True);p.add_argument('--ndk',type=Path,required=True);p.add_argument('--work',type=Path,required=True);p.add_argument('--deps',type=Path,required=True);a=p.parse_args();sys.path.insert(0,str(a.deps.resolve()))
 from elftools.elf.elffile import ELFFile
 raw=a.source.read_bytes()
 if sha(raw)!=SOURCE:raise ValueError('Pinned V56 Shop/native baseline required')
 if a.output.exists()or a.work.exists():raise ValueError('Never overwrite candidates')
 a.work.mkdir(parents=True);e=ELFFile(io.BytesIO(raw));rx=next((i,s)for i,s in enumerate(e.iter_segments())if s['p_type']=='PT_LOAD'and s['p_flags']==5);idx,seg=rx
 def off(x):return next(s['p_offset']+x-s['p_vaddr']for s in e.iter_segments()if s['p_type']=='PT_LOAD'and s['p_vaddr']<=x<s['p_vaddr']+s['p_filesz'])
 for site in SITES:
  if raw[off(site):off(site)+4]!=bl(site,0x9832b0):raise ValueError('Original slot getter call mismatch')
 asm='''.text
.p2align 2
.global st_party_uid_read
st_party_uid_read:
 stp x29,x30,[sp,#-16]!
 mov x29,sp
 bl st_original_getter
 cbz x0, st_done
 adrp x9, st_record
 add x9,x9,:lo12:st_record
 ldr x10,[x9]
 adrp x11,st_town_vtable
 add x11,x11,:lo12:st_town_vtable
 cmp x10,x11
 b.ne st_done
 ldr x10,[x9,#16]
 cbz x10,st_done
 ldr x11,[x0]
 cmp x10,x11
 b.ne st_done
 ldr x10,[x9,#8]
 cbz x10,st_done
 add x0,x9,#8
st_done:
 ldp x29,x30,[sp],#16
 ret
'''
 (a.work/'party_uid.s').write_text(asm);tools=a.ndk/'toolchains/llvm/prebuilt/windows-x86_64/bin'
 def run(args):subprocess.run([str(x)for x in args],check=True)
 run([tools/'clang.exe','--target=aarch64-linux-android26','-c',a.work/'party_uid.s','-o',a.work/'party_uid.o'])
 run([tools/'ld.lld.exe','-m','aarch64elf','-Ttext='+hex(CAVE),'--defsym=st_original_getter='+hex(GETTER),'--defsym=st_record='+hex(RECORD),'--defsym=st_town_vtable='+hex(TOWN),'--build-id=none','-e','st_party_uid_read','-o',a.work/'party_uid.elf',a.work/'party_uid.o'])
 run([tools/'llvm-objcopy.exe','-O','binary','--only-section=.text',a.work/'party_uid.elf',a.work/'party_uid.bin'])
 code=(a.work/'party_uid.bin').read_bytes();start=CAVE;end=start+len(code)
 if len(code)>256 or start<seg['p_filesz']or end>0x21c2cd0 or any(raw[start:end]):raise ValueError('Not empty RX padding')
 for section in e.iter_sections():
  if section['sh_flags']&2 and section['sh_type']!='SHT_NOBITS'and max(start,section['sh_offset'])<min(end,section['sh_offset']+section['sh_size']):raise ValueError('Allocated section overlap')
 out=bytearray(raw);out[start:end]=code
 ph=e['e_phoff']+idx*e['e_phentsize'];struct.pack_into('<QQ',out,ph+32,end,end)
 for site in SITES:out[off(site):off(site)+4]=bl(site,CAVE)
 allowed=set(range(start,end))|set(range(ph+32,ph+48))
 for site in SITES:allowed.update(range(off(site),off(site)+4))
 if any(i not in allowed for i,(x,y)in enumerate(zip(raw,out))if x!=y):raise ValueError('Unexpected mutation')
 if raw[off(GETTER):off(GETTER)+48]!=out[off(GETTER):off(GETTER)+48]:raise ValueError('Getter changed')
 a.output.write_bytes(out)
 report={'version':1,'sourceSha256':SOURCE,'patchedSha256':sha(out),'wrapperRva':CAVE,'wrapperHex':code.hex(),'recordRva':RECORD,'getterRva':GETTER,'townVtableRva':TOWN,'sites':[{'rva':x,'originalHex':bl(x,0x9832b0).hex(),'patchedHex':bl(x,CAVE).hex()}for x in SITES],'sharedGetterUnchanged':True,'moduleFileSizeUnchanged':True,'originalLoaderTablePreserved':True,'bssUnchanged':True,'runtimeMemoryWrites':False}
 a.output.with_suffix('.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2))
if __name__=='__main__':main()
