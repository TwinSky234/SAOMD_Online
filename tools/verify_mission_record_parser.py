"""Execute the pinned original Mission decoder with isolated field-reader fixtures.

No device/database access. The original master-backed ID setter is intercepted:
this proves response field decoding, not master lookup, UI delivery or rewards.
"""
import argparse, hashlib, io, json, struct
from pathlib import Path
from elftools.elf.elffile import ELFFile
from unicorn import Uc, UC_ARCH_ARM64, UC_MODE_ARM, UC_HOOK_CODE
from unicorn.arm64_const import UC_ARM64_REG_X0, UC_ARM64_REG_X1, UC_ARM64_REG_X2, UC_ARM64_REG_LR, UC_ARM64_REG_PC, UC_ARM64_REG_SP

SHA='16a644657ea2f563145cc84427fdef892720b61f034413e02d61ed23e03de3c6'

def verify(path):
 raw=path.read_bytes()
 assert hashlib.sha256(raw).hexdigest()==SHA
 elf=ELFFile(io.BytesIO(raw))
 segments=[s for s in elf.iter_segments() if s['p_type']=='PT_LOAD']
 cpu=Uc(UC_ARCH_ARM64,UC_MODE_ARM)
 cpu.mem_map(0,(max(s['p_vaddr']+s['p_memsz'] for s in segments)+4095)&~4095)
 for s in segments:cpu.mem_write(s['p_vaddr'],s.data())
 scratch=0x70000000;cpu.mem_map(scratch,0x20000)
 obj=scratch+0x1000;stop=scratch+0x2000;stack=scratch+0x18000
 cpu.mem_write(0x2488dc8,struct.pack('<Q',scratch+0x3000))
 cpu.mem_write(scratch+0x3000,struct.pack('<Q',0x12345678))
 calls=[];values={};ids=[]
 def cxx_string(at):
  data=bytes(cpu.mem_read(at,24))
  assert not data[0]&1,'all original decoder keys should use short strings'
  return data[1:1+(data[0]>>1)].decode('ascii')
 def hook(u,at,size,_):
  if at in (0xfcff70,0xfcff30,0xfd0194):
   key=cxx_string(u.reg_read(UC_ARM64_REG_X1))
   fallback=u.reg_read(UC_ARM64_REG_X2)&0xffffffff
   calls.append({'key':key,'fallback':fallback})
   u.reg_write(UC_ARM64_REG_X0,values.get(key,fallback)&0xffffffff)
  elif at==0xc62c98:
   target=u.reg_read(UC_ARM64_REG_X0);value=u.reg_read(UC_ARM64_REG_X1)&0xffffffff
   assert target==obj;ids.append(value);u.mem_write(target,struct.pack('<I',value))
  elif at==0x97c200:raise AssertionError('original decoder stack canary failed')
  elif at in (0x97bf60,0x97f660):raise AssertionError('unexpected cleanup/exception')
  else:return
  u.reg_write(UC_ARM64_REG_PC,u.reg_read(UC_ARM64_REG_LR))
 cpu.hook_add(UC_HOOK_CODE,hook)
 fields={'id':0,'status':4,'progress':8,'expire_date':0x3c,
         'target_value':0x38,'current_value':0x34,'is_guild':0x40}
 cases=[]
 for daily in (False,True):
  for supplied in (False,True):
   initial=bytearray(0x48);initial[0x30]=int(daily)
   struct.pack_into('<I',initial,0x3c,0xffffffff)
   cpu.mem_write(obj,bytes(initial));calls.clear();ids.clear()
   # Distinct sentinels establish each decoded field's destination.
   values={k:(1 if k=='is_guild' else 101+i) for i,k in enumerate(fields)} if supplied else {}
   cpu.reg_write(UC_ARM64_REG_X0,obj);cpu.reg_write(UC_ARM64_REG_X1,scratch+0x4000)
   cpu.reg_write(UC_ARM64_REG_SP,stack);cpu.reg_write(UC_ARM64_REG_LR,stop)
   cpu.emu_start(0xc629bc,stop,count=2000)
   assert cpu.reg_read(UC_ARM64_REG_PC)==stop
   actual=bytes(cpu.mem_read(obj,0x48))
   keys=[c['key'] for c in calls]
   if set(keys)!=set(fields):
    raise AssertionError({'observed_original_keys':keys,'expected_keys':list(fields)})
   for key,offset in fields.items():
    default=0xffffffff if key=='expire_date' else 0
    value=actual[offset] if key=='is_guild' else struct.unpack_from('<I',actual,offset)[0]
    assert value==values.get(key,default),(key,value)
   assert actual[0x30]==daily
   # Decoder leaves all master-owned string/reward/category fields to ID setter.
   assert actual[0x10:0x30]==initial[0x10:0x30]
   cases.append({'daily':daily,'supplied_fields':supplied,'passed':True})
 return {'scope':'original-mission-decoder-cpu-fixture','engineSha256':SHA,
         'decoder':'0xc629bc','allocationBytes':0x48,'fieldOffsets':fields,'cases':cases,
         'masterIdSetter':'0xc62c98','masterIdSetterExecuted':False,
         'limits':['Field readers and master ID setter are fixture boundaries.',
                   'No UI list, database claim, reward grant or daily reset is implemented by this audit.'],
         'deviceWrites':0,'databaseWrites':0}

if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--engine',type=Path,required=True);p.add_argument('--output',type=Path,required=True)
 a=p.parse_args();result=verify(a.engine);a.output.write_text(json.dumps(result,indent=2)+'\n');print(json.dumps(result))
