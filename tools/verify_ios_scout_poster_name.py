"""Run the original TopLotteryUI filename formatter, without a phone/save.

Only fmt string expansion is modeled. Original ID classification, filename
selection, return ownership and the TopLotteryUI call-site bytes are preserved.
"""
import argparse,json,struct
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import UC_ARM64_REG_X0,UC_ARM64_REG_X2,UC_ARM64_REG_X3,UC_ARM64_REG_X8
from verify_ios_character_hydration import Machine,NATIVE_SHA

def check(binary,snapshot):
 m=Machine(binary,snapshot,None)
 m.put(m.base+0x1090768,'<Q',m.heap+0x9000);m.put(m.heap+0x9000,'<Q',0x17263548abcdef00)
 def cstr(address):
  value=bytearray()
  while len(value)<256:
   c=m.u.mem_read(address+len(value),1)[0]
   if not c:return bytes(value)
   value.append(c)
  raise AssertionError('Unbounded format string')
 def hook(u,address,size,_):
  off=address-m.base
  if off==0xb8e8c:
   fmt=cstr(u.reg_read(UC_ARM64_REG_X0));number=m.read(u.reg_read(UC_ARM64_REG_X3),'<I')[0]
   assert fmt in [b'{0:03d}',b'images/lottery/image_lottery_tutorial_{0}_s']
   value=(f'{number:03d}' if fmt==b'{0:03d}' else f'images/lottery/image_lottery_tutorial_{number}_s').encode()
   m.string(u.reg_read(UC_ARM64_REG_X8),value);m.modeled.add('fmt_integer_string_expansion')
  elif off==0xf1f8:
   assert cstr(u.reg_read(UC_ARM64_REG_X0))==b'{0}.png'
   m.string(u.reg_read(UC_ARM64_REG_X8),m.string_bytes(u.reg_read(UC_ARM64_REG_X2))+b'.png');m.modeled.add('fmt_png_suffix_expansion')
  else:return
  m.finish_host()
 m.u.hook_add(UC_HOOK_CODE,hook)
 site=0x20cfa4;word=struct.unpack_from('<I',m.raw,site)[0]
 immediate=word&0x3ffffff
 if immediate&0x2000000:immediate-=0x4000000
 assert word&0xfc000000==0x94000000 and site+immediate*4==0x1fc264
 cases=[]
 for client in [4005,5001,555001,555002,555003,555105]:
  output=m.heap+0xf000;m.u.reg_write(UC_ARM64_REG_X8,output);m.call(0x1fc264,client,0)
  expected=f'images/lottery/image_lottery_tutorial_{client}_s.png'
  assert m.string_bytes(output).decode()==expected
  cases.append(dict(client_id=client,original_poster_name=expected))
 return dict(native_sha256=NATIVE_SHA,original_formatter='0x1fc264',original_top_lottery_call_site=hex(site),
  cases=cases,modeled=sorted(m.modeled),physical_device_test=False,account_or_formation_accessed=False)

if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
 result=json.dumps(check(a.binary,a.snapshot),indent=2)+'\n'
 if a.out:a.out.write_text(result)
 print(result)
