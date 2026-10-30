"""Read-only build609 Shop callback, widget ABI and wallet setter pins."""
import argparse,hashlib,json,struct
from pathlib import Path
import lief,capstone

def verify(path):
 raw=path.read_bytes();assert hashlib.sha256(raw).hexdigest()=='30e8c558f98cb9aa59d932324c10f21e8349ecc051e716edbc0d7820f7dd1d3e'
 p=lief.MachO.parse(str(path)).at(0);base=p.imagebase
 d=capstone.Cs(capstone.CS_ARCH_ARM64,capstone.CS_MODE_ARM)
 def data(at,n):return bytes(p.get_content_from_virtual_address(base+at,n))
 def ins(at,n):return [(i.mnemonic,i.op_str)for i in d.disasm(data(at,n),at)]
 def ptr(at):return struct.unpack('<Q',data(at,8))[0]-base
 def name(at):return data(ptr(at+8),100).split(b'\0')[0].decode()
 assert ptr(0x1229748+0x510)==0x61377c
 assert name(0x10f7b08)=='N8l_client12CustomButtonE'
 assert name(0x12a6168)=='N7cocos2d4NodeE'
 assert ins(0x946380,8)==[('add','x0, x0, #0x3c8'),('b','#0x41b50')]
 assert ins(0x407734,20)==[('str','w1, [x0, #0x620]'),('adrp','x8, #0x137e000'),('nop',''),('ldr','x0, [x8, #0x160]'),('b','#0xd3f8')]
 # Original callback takes pointer-to-touch-enum as std::function's invoke arg2;
 # value2 is the same touch-end used by the installed native Widget callback.
 assert ins(0x6181f4,12)==[('ldr','w8, [x2]'),('cmp','w8, #2'),('b.ne','#0x618258')]
 assert ('bl','#0x946380')in ins(0x6138b0,32)
 assert ('bl','#0x6148e8')in ins(0x613a70,40)
 for at,text in [(0xfb149b,b'announce_base'),(0xfb14a9,b'mission_base'),(0xfb14cd,b'diamond_shop_base'),(0xf997f8,b'banner_base_town')]:assert data(at,len(text)+1)==text+b'\0'
 assert ins(0x613b70,24)==[('cmp','w21, #1'),('b.eq','#0x613d74'),('cmp','w21, #2'),('b.eq','#0x613c5c'),('cmp','w21, #3'),('b.ne','#0x61451c')]
 return dict(native_sha256=hashlib.sha256(raw).hexdigest(),widget_init='0x61377c',town_layouts=[1,3],quest_layout_untouched=2,original_widget_touch_assignment='0x946380',original_wallet_setter='0x407734',wallet_field_only='0x620',original_mission_setup_retained=True,account_and_formation_accessed=False,physical_ui_test=False)

if __name__=='__main__':
 a=argparse.ArgumentParser();a.add_argument('binary',type=Path);a.add_argument('--out',type=Path,required=True);o=a.parse_args();r=verify(o.binary);o.out.write_text(json.dumps(r,indent=2)+'\n');print('PASS: original Shop widget/touch ABI, native wallet event and Town-only layouts pinned; no save or device access.')
