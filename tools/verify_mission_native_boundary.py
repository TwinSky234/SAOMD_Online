"""Read-only pinned Mission list/callback ABI evidence; never creates records."""
import argparse, hashlib, json, struct
from pathlib import Path
from capstone import Cs, CS_ARCH_ARM64, CS_MODE_LITTLE_ENDIAN
from elftools.elf.elffile import ELFFile

def verify(path):
 raw=path.read_bytes()
 assert hashlib.sha256(raw).hexdigest()=='16a644657ea2f563145cc84427fdef892720b61f034413e02d61ed23e03de3c6'
 with path.open('rb') as f:
  e=ELFFile(f);segments=[dict(s.header) for s in e.iter_segments() if s['p_type']=='PT_LOAD']
  relocations={r['r_offset']:r['r_addend'] for r in e.get_section_by_name('.rela.dyn').iter_relocations() if r['r_info_type']==1027}
 def read(a,n):
  s=next(s for s in segments if s['p_vaddr']<=a and a+n<=s['p_vaddr']+s['p_filesz'])
  at=s['p_offset']+a-s['p_vaddr'];return raw[at:at+n]
 def pointer(a):return relocations.get(a,struct.unpack('<Q',read(a,8))[0])
 def callback(vptr,method,invoke):
  name=read(pointer(pointer(vptr-8)+8),512).split(b'\0')[0].decode('ascii')
  assert method in name and pointer(vptr+0x30)==invoke
  return {'vptr':hex(vptr),'method':method,'invoke':hex(invoke)}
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
 callbacks=[callback(0x21e8e48,'GameApi13fetchTownData',0xe39864),
            callback(0x21e70b8,'GameApi12fetchMission',0xe2308c),
            callback(0x220b360,'RealDriver13fetchTownData',0x1357660),
            callback(0x2207ec8,'RealDriver12fetchMission',0x132f26c),
            callback(0x2207e18,'RealDriver20receiveMissionReward',0x132e054)]
 instruction(0x132f318,'mov','w0, #0x48')
 instruction(0x132f320,'bl','#0x96eb50')
 instruction(0x132f364,'bl','#0xc629bc')
 instruction(0x132f41c,'mov','w0, #0x48')
 instruction(0x132f444,'strb','w27, [x23, #0x30]')
 instruction(0x132f468,'bl','#0xc629bc')
 instruction(0xc62a14,'bl','#0xc62c98')
 instruction(0xc62cc4,'str','w1, [x19]')
 instruction(0xc62cd4,'bl','#0xc62f0c')
 instruction(0xc62d18,'bl','#0xba0774')
 instruction(0xe230b4,'ldrb','w8, [x5]')
 instruction(0xe230cc,'ldr','x19, [x0, #8]')
 instruction(0xe230d4,'bl','#0xdd7600')
 instruction(0xe230d8,'add','x0, x19, #0x390')
 instruction(0xe230e8,'bl','#0xe234bc')
 instruction(0xe230ec,'add','x0, x19, #0x3a8')
 instruction(0xe230fc,'bl','#0xe234bc')
 return {'scope':'read-only-mission-native-boundary','build':555,
  'normalGetter':'0xdf0780 -> API+0x390','dailyGetter':'0xdf0788 -> API+0x3a8',
  'townDataSuccessConsumer':'0xe39864','listCleanup':'0xdd7600','pointerVectorCopy':'0xe234bc',
  'fetchMissionSuccessConsumer':'0xe2308c',
  'verifiedCallbacks':callbacks,
  'recordConstruction':{'allocationBytes':72,'allocator':'0x96eb50','decoder':'0xc629bc','masterIdSetter':'0xc62c98','dailyFlagOffset':'0x30','normalMasterLookup':'0xba0774','dailyMasterLookup':'0xc62f0c'},
  'missionRecordKnownFields':{'id':'0','status':'4','ownedString':'0x10 (heap pointer 0x20)'},
  'offlineDriverRetStubs':['0x12c8500','0x12c8504','0x12c8508','0x12c850c','0x12c8510','0x12c8514','0x12c8518'],
  'recordConstructionInstructionsVerified':True,'claimSchemaVerified':False,'deviceWrites':0,'databaseWrites':0,
  'limits':['Record construction is statically verified; live ownership and UI delivery remain untested.','Empty stubs must not be represented as restored Mission claim behavior.']}

if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--engine',required=True,type=Path);p.add_argument('--output',required=True,type=Path);a=p.parse_args()
 v=verify(a.engine);a.output.write_text(json.dumps(v,indent=2)+'\n');print(json.dumps(v))
