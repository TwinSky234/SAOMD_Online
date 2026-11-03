"""Execute build609 legacy SSBP registration and guide-player binding.

The pinned original touch_guide is version2, requiring abfd20 rather than the
modern abf71c loader. Parsing, animation lookup, resource map insertion/reuse
and player+4a8 binding execute original instructions. CCZ file IO and the GL
texture/Ref services are host boundaries. This does not verify rendered UI.
"""
import argparse,json,zipfile,hashlib
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine,NATIVE_SHA


def check(binary,snapshot,ipa):
 m=Machine(binary,snapshot,None)
 with zipfile.ZipFile(ipa) as z:data=z.read('Payload/QAGL.app/en/ss/others/common/touch_guide_s/touch_guide.ssbp')
 assert hashlib.sha256(data).hexdigest()=='541ce9624b1afe460ff719efc9058ee3d24778c92ff19c3220832d9a77170bfa'
 from ccz import decode
 data=decode(data)
 manager,key,raw,directory,out,texture=[m.heap+x for x in [0xa000,0xb000,0xc000,0xd000,0xe000,0xf000]]
 assert data[:8]==bytes.fromhex('5353504202000000')
 raw=m.allocate(len(data))
 before_api=bytes(m.u.mem_read(m.api,0x1000));inflates=[]
 m.string(key,b'touch_guide');m.u.mem_write(raw,data);m.string(directory,b'/private/test/assets/');filename=key+0x200;m.string(filename,b'/private/test/assets/touch_guide.ssbp');files,table=m.heap+0x8000,m.heap+0x8800;m.put(files,'<Q',table);m.put(table+0x38,'<Q',m.base+0xd3f8)
 def host(u,a,s,_):
  off=a-m.base;x0=u.reg_read(UC_ARM64_REG_X0)
  if off==0x933510:
   def cstr(p):
    v=bytearray()
    while u.mem_read(p+len(v),1)[0]:v.extend(u.mem_read(p+len(v),1))
    return bytes(v)
   assert cstr(x0)==b'%s/%s'
   a,b=m.read(u.reg_read(UC_ARM64_REG_SP),'<QQ');m.string(u.reg_read(UC_ARM64_REG_X8),cstr(a)+b'/'+cstr(b));m.modeled.add('libc_format_pack_animation_name')
  elif off==0xb9d074:
   u.reg_write(UC_ARM64_REG_X0,files);m.modeled.add('FileUtils_singleton')
  elif off==0xd3f8:
   assert x0==files and u.reg_read(UC_ARM64_REG_X1)==filename
   m.string(u.reg_read(UC_ARM64_REG_X8),m.string_bytes(filename));m.modeled.add('absolute_path_resolution')
  elif off==0xabe5a8:
   assert m.string_bytes(x0)==m.string_bytes(filename)
   inflates.append(True);m.put(u.reg_read(UC_ARM64_REG_X1),'<Q',len(data));u.reg_write(UC_ARM64_REG_X0,raw);m.modeled.add('pinned_CCZ_file_inflate_boundary')
  elif off==0xac262c:m.modeled.add('renderer_player_reset_boundary')
  elif off==0xdaf838:
   u.mem_write(x0,bytes([u.reg_read(UC_ARM64_REG_X1)&255])*u.reg_read(UC_ARM64_REG_X2));m.modeled.add('memset')
  elif off==0xabecc0:
   assert m.string_bytes(u.reg_read(UC_ARM64_REG_X1))==m.string_bytes(directory);u.reg_write(UC_ARM64_REG_X0,texture);m.modeled.add('renderer_texture_cache_boundary')
  elif off in [0xb6a9d8,0xb6a9a4]:m.modeled.add('Cocos_reference_ownership')
  elif off==0xb6a980:m.put(x0+8,'<I',1);m.modeled.add('Cocos_Ref_base_constructor')
  elif off==0xdaf01c:
   p=u.reg_read(UC_ARM64_REG_X1);text=bytearray()
   while m.u.mem_read(p+len(text),1)[0]:text.extend(m.u.mem_read(p+len(text),1))
   m.string(x0,bytes(text));m.modeled.add('libcxx_char_pointer_assignment')
  else:return
  m.finish_host()
 m.u.hook_add(UC_HOOK_CODE,host);m.call(0xabe8f8,manager);m.u.reg_write(UC_ARM64_REG_X8,out)
 assert m.call(0xabeba0,manager,key)==0
 m.u.reg_write(UC_ARM64_REG_X8,out);m.call(0xabfd20,manager,key,filename,directory)
 assert m.string_bytes(out)==b'touch_guide'
 resource=m.call(0xabeba0,manager,key);assert resource
 animations=m.read(resource+0x30,'<Q')[0];tap=key+0x100;m.string(tap,b'tap');node=m.call(0xacbc08,animations,tap)
 assert node!=animations+8 and m.read(node+0x38,'<Q')[0]
 player=m.heap+0x9000;m.put(player+0x4a0,'<Q',manager);m.call(0xac3264,player,key,0);assert m.read(player+0x4a8,'<Q')[0]==resource

 assert len(inflates)==1
 m.u.reg_write(UC_ARM64_REG_X8,out);m.call(0xabfd20,manager,key,filename,directory)
 assert len(inflates)==1 and m.call(0xabeba0,manager,key)==resource
 assert bytes(m.u.mem_read(m.api,0x1000))==before_api
 return dict(native_sha256=NATIVE_SHA,ssbp_bytes=len(data),ssbp_version=2,legacy_loader='0xabfd20',
  original_resource_lookup=True,tap_animation_found=True,player_data_binding=True,duplicate_load_reused=True,
  native_account_memory_unchanged=True,physical_device_test=False,modeled=sorted(m.modeled))

if __name__=='__main__':
 p=argparse.ArgumentParser(description=__doc__)
 p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--ipa',type=Path,required=True);p.add_argument('--out',type=Path)
 a=p.parse_args();text=json.dumps(check(a.binary,a.snapshot,a.ipa),indent=2)+'\n'
 if a.out:a.out.write_text(text)
 print(text)
