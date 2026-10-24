"""Read-only pinned Mission list/callback ABI evidence; never creates records."""
import argparse, hashlib, json
from pathlib import Path
from capstone import Cs, CS_ARCH_ARM64, CS_MODE_LITTLE_ENDIAN
from elftools.elf.elffile import ELFFile

def verify(path):
 raw=path.read_bytes()
 assert hashlib.sha256(raw).hexdigest()=='16a644657ea2f563145cc84427fdef892720b61f034413e02d61ed23e03de3c6'
 with path.open('rb') as f:
  e=ELFFile(f);segments=[dict(s.header) for s in e.iter_segments() if s['p_type']=='PT_LOAD']
 def instruction(a,m,o=''):
  s=next(s for s in segments if s['p_vaddr']<=a and a+4<=s['p_vaddr']+s['p_filesz'])
  at=s['p_offset']+a-s['p_vaddr'];v=next(Cs(CS_ARCH_ARM64,CS_MODE_LITTLE_ENDIAN).disasm(raw[at:at+4],a))
  assert (v.mnemonic,v.op_str)==(m,o),(hex(a),v.mnemonic,v.op_str)
 for a,off in [(0xdf0780,'0x390'),(0xdf0788,'0x3a8')]:
  instruction(a,'add',f'x0, x0, #{off}');instruction(a+4,'ret')
 instruction(0xe3989c,'ldr','x20, [x0, #8]')
 instruction(0xe398a4,'bl','#0xdd7600')
 instruction(0xe398a8,'add','x0, x20, #0x390')
 instruction(0xe398b4,'ldp','x1, x2, [x19]')
 instruction(0xe398b8,'bl','#0xe234bc')
 instruction(0xe398bc,'add','x0, x20, #0x3a8')
 instruction(0xe398cc,'ldp','x1, x2, [x19, #0x18]')
 instruction(0xe398d0,'bl','#0xe234bc')
 instruction(0xdd762c,'ldrb','w8, [x20, #0x10]')
 instruction(0xdd7634,'ldr','x0, [x20, #0x20]')
 instruction(0xdd7638,'bl','#0x97bf60')
 for a in range(0x12c8500,0x12c851c,4):instruction(a,'ret')
 return {'scope':'read-only-mission-native-boundary','build':555,
  'normalGetter':'0xdf0780 -> API+0x390','dailyGetter':'0xdf0788 -> API+0x3a8',
  'successConsumer':'0xe39864','listCleanup':'0xdd7600','pointerVectorCopy':'0xe234bc',
  'missionRecordKnownFields':{'id':'0','status':'4','ownedString':'0x10 (heap pointer 0x20)'},
  'offlineDriverRetStubs':['0x12c8500','0x12c8504','0x12c8508','0x12c850c','0x12c8510','0x12c8514','0x12c8518'],
  'recordConstructorVerified':False,'claimSchemaVerified':False,'deviceWrites':0,'databaseWrites':0,
  'limits':['Known prefix fields do not establish record size or construction ABI.','Empty stubs must not be represented as restored Mission claim behavior.']}

if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--engine',required=True,type=Path);p.add_argument('--output',required=True,type=Path);a=p.parse_args()
 v=verify(a.engine);a.output.write_text(json.dumps(v,indent=2)+'\n');print(json.dumps(v))
