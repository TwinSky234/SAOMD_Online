"""Pinned build-only ARM64 connection-ID bridge; no device or account writes."""
import argparse,hashlib,io,json,struct,subprocess
from pathlib import Path
SOURCE_SHA='76c67502ba8fac19d931c11bbfeaa3bbbbf83ead826c5ba6670b2ffe2ec72b44'
MAGIC=b'SAOMD-TOWN-ID-V1\0'
SITES=[(0xc8a358,8,bytes.fromhex('a84240f9')),(0xc8a3b4,0,bytes.fromhex('a04240f9'))]
def sha(b):return hashlib.sha256(b).hexdigest()
def branch(source,target):
 delta=target-source
 if delta%4 or not -(1<<27)<=delta<(1<<27):raise ValueError('Branch out of range')
 return struct.pack('<I',0x14000000|((delta//4)&0x3ffffff))
def assembly():
 out=['.text','.p2align 2']
 for index,(_,reg,_) in enumerate(SITES):
  out+=['.org '+str(index*128),f'.global st_uid_read_x{reg}',f'st_uid_read_x{reg}:',
   f'ldr x{reg}, [x21, #0x80]','stp x9, x10, [sp, #-32]!',
   'mrs x9, nzcv','str x9, [sp, #16]',
   'adrp x9, st_uid_record','add x9, x9, :lo12:st_uid_record',
   'ldr x10, [x9]',f'cbz x10, st_done_{reg}',
   'ldr x9, [x19]','cmp x9, x10',f'b.ne st_done_{reg}',
   'adrp x9, st_uid_record','add x9, x9, :lo12:st_uid_record',
   'ldr x10, [x9, #8]',f'cmp x{reg}, x10',f'b.ne st_done_{reg}',
   'ldr x10, [x9, #16]',f'cbz x10, st_done_{reg}',f'mov x{reg}, x10',
   f'st_done_{reg}:','ldr x9, [sp, #16]','msr nzcv, x9',
   'ldp x9, x10, [sp], #32',f'b st_return_x{reg}']
 return '\n'.join(out)+'\n'
def build(source,output,ndk,work):
 from elftools.elf.elffile import ELFFile
 raw=source.read_bytes()
 if sha(raw)!=SOURCE_SHA:raise ValueError('Wrong native source')
 if output.exists() or work.exists():raise ValueError('Never overwrite native candidates')
 work.mkdir(parents=True)
 before=ELFFile(io.BytesIO(raw))
 def offset(elf,a):
  return next(s['p_offset']+a-s['p_vaddr'] for s in elf.iter_segments()
   if s['p_type']=='PT_LOAD' and s['p_vaddr']<=a<s['p_vaddr']+s['p_filesz'])
 for a,reg,data in SITES:
  if raw[offset(before,a):offset(before,a)+4]!=data:raise ValueError('Native ID opcode mismatch')
 headers=list(before.iter_segments())
 rx=[(i,h) for i,h in enumerate(headers) if h['p_type']=='PT_LOAD' and h['p_flags']==5]
 rw=[(i,h) for i,h in enumerate(headers) if h['p_type']=='PT_LOAD' and h['p_flags']==6]
 if len(rx)!=1 or len(rw)!=1:raise ValueError('Unexpected native LOAD layout')
 rxindex,rx=rx[0];rwindex,rw=rw[0]
 code_offset=(rx['p_offset']+rx['p_filesz']+15)&~15
 code_rva=rx['p_vaddr']+code_offset-rx['p_offset']
 data_rva=code_rva+256
 record=(rw['p_vaddr']+rw['p_memsz']+15)&~15
 gap_end=code_offset+256+len(MAGIC)
 if gap_end>rw['p_offset'] or any(raw[rx['p_offset']+rx['p_filesz']:gap_end]):
  raise ValueError('Native RX padding is not safely empty')
 for section in before.iter_sections():
  if section['sh_flags']&2 and section['sh_type']!='SHT_NOBITS' and section['sh_size']:
   if max(code_offset,section['sh_offset'])<min(gap_end,section['sh_offset']+section['sh_size']):
    raise ValueError('Bridge overlaps an original allocated section')
 if (record&~4095)!=((record+23)&~4095):raise ValueError('Mapping crosses native page')
 bindir=ndk/'toolchains/llvm/prebuilt/windows-x86_64/bin'
 (work/'identity.s').write_text(assembly())
 subprocess.run([str(bindir/'clang.exe'),'--target=aarch64-linux-android26','-c',str(work/'identity.s'),'-o',str(work/'identity.o')],check=True)
 subprocess.run([str(bindir/'ld.lld.exe'),'-m','aarch64elf','-Ttext='+hex(code_rva),
  '--defsym=st_uid_record='+hex(record),
  *['--defsym=st_return_x'+str(reg)+'='+hex(a+4) for a,reg,_ in SITES],
 '--build-id=none','-e','st_uid_read_x8','-o',str(work/'identity.elf'),str(work/'identity.o')],check=True)
 subprocess.run([str(bindir/'llvm-objcopy.exe'),'-O','binary','--only-section=.text',str(work/'identity.elf'),str(work/'identity.bin')],check=True)
 compiled=(work/'identity.bin').read_bytes()
 if not 128<len(compiled)<=256:raise ValueError('Unexpected bridge size')
 replacements={a:branch(a,code_rva+i*128) for i,(a,reg,_) in enumerate(SITES)}
 patched=bytearray(raw)
 patched[code_offset:code_offset+len(compiled)]=compiled
 patched[code_offset+256:gap_end]=MAGIC
 # Keep the original program-header location, count, ordering and all other
 # fields. Extend the RX padding coverage and RW zero-fill by just 24 bytes.
 rxph=before['e_phoff']+rxindex*before['e_phentsize']
 rwph=before['e_phoff']+rwindex*before['e_phentsize']
 rxsize=gap_end-rx['p_offset']
 struct.pack_into('<QQ',patched,rxph+32,rxsize,rxsize)
 struct.pack_into('<Q',patched,rwph+40,record+24-rw['p_vaddr'])
 for a,b in replacements.items():patched[offset(before,a):offset(before,a)+4]=b
 allowed=set(range(rxph+32,rxph+48))|set(range(rwph+40,rwph+48))|set(range(code_offset,gap_end))
 for a,b in replacements.items():allowed.update(range(offset(before,a),offset(before,a)+4))
 if any(i not in allowed for i,(a,b) in enumerate(zip(raw,patched)) if a!=b):
  raise ValueError('Unexpected source prefix mutation')
 patched=bytes(patched);after=ELFFile(io.BytesIO(patched))
 if after['e_phoff']!=before['e_phoff'] or after['e_phnum']!=before['e_phnum']:
  raise ValueError('Original loader table moved')
 for index,(old,new) in enumerate(zip(headers,after.iter_segments())):
  permitted={'p_filesz','p_memsz'} if index==rxindex else {'p_memsz'} if index==rwindex else set()
  if any(old[k]!=new[k] for k in old.header if k not in permitted):raise ValueError('Original program header changed')
 if record<rw['p_vaddr']+rw['p_memsz']:raise ValueError('Mapping overlaps original BSS')
 preserved=0
 for section in before.iter_sections():
  if not section['sh_flags']&2 or section['sh_type']=='SHT_NOBITS':continue
  target=after.get_section_by_name(section.name)
  if target is None or target['sh_addr']!=section['sh_addr']:raise ValueError('Original section moved: '+section.name)
  expected=bytearray(section.data())
  for a,b in replacements.items():
   if section['sh_addr']<=a<section['sh_addr']+section['sh_size']:
    expected[a-section['sh_addr']:a-section['sh_addr']+4]=b
  if target.data()!=expected:raise ValueError('Unexpected original section mutation: '+section.name)
  preserved+=1
 if any(s['p_flags']&3==3 for s in after.iter_segments() if s['p_type']=='PT_LOAD'):
  raise ValueError('Writable executable load segment')
 for a,b in replacements.items():
  if patched[offset(after,a):offset(after,a)+4]!=b:raise ValueError('Patch readback failed')
 if patched[offset(after,code_rva):offset(after,code_rva)+len(compiled)]!=compiled:raise ValueError('Code segment readback failed')
 if patched[offset(after,data_rva):offset(after,data_rva)+len(MAGIC)]!=MAGIC:raise ValueError('Record magic mismatch')
 output.write_bytes(patched)
 report={'version':1,'sourceSha256':SOURCE_SHA,'patchedSha256':sha(patched),
  'codeRva':code_rva,'codeHex':compiled.hex(),'dataRva':data_rva,'recordRva':record,
  'townVtableRva':0x2278c58,'originalAllocatedSectionsPreservedExceptPinnedIdLoads':preserved,
  'patches':[{'siteRva':a,'originalHex':old.hex(),'patchedHex':replacements[a].hex(),
    'stubRva':code_rva+i*128,'resultRegister':reg} for i,(a,reg,old) in enumerate(SITES)],
  'globalGameApiModified':False,'newImports':False,
  'originalLoaderTableLocationCountAndOrderPreserved':True,
  'originalBytesPreservedExceptLoadSizesTwoIdLoadsAndEmptyPadding':True}
 output.with_suffix('.json').write_text(json.dumps(report,indent=2)+'\n')
 return report
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--source',type=Path,required=True);p.add_argument('--output',type=Path,required=True)
 p.add_argument('--ndk',type=Path,required=True);p.add_argument('--work',type=Path,required=True);p.add_argument('--deps',type=Path,required=True);a=p.parse_args()
 import sys;sys.path.insert(0,str(a.deps.resolve()))
 r=build(a.source,a.output,a.ndk,a.work);print(json.dumps({k:v for k,v in r.items() if k!='codeHex'},indent=2))
