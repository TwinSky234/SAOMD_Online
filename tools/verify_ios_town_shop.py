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
 # The initial shop actually invokes the StoreKit restore vtable before
 # reaching either ticket query. Pin the closure types and the native result ABI.
 assert ptr(0x11efce8+0xb0)==0x4eaba4
 assert ptr(0x11ec0f0+0x30)==0x4dd794 and ptr(0x11ec270+0x30)==0x4ddc4c
 assert ins(0x4dae58,40)==[
     ('adrp','x8, #0x11ec000'),('add','x8, x8, #0xf0'),('stp','x8, x19, [sp, #0x40]'),
     ('add','x8, sp, #0x40'),('str','x8, [sp, #0x58]'),
     ('adrp','x8, #0x11ec000'),('add','x8, x8, #0x270'),('stp','x8, x19, [sp, #0x20]'),
     ('add','x20, sp, #0x20'),('str','x20, [sp, #0x38]')]
 assert ins(0x4dae84,16)==[('ldr','x8, [x8, #0xb0]'),('add','x1, sp, #0x40'),('add','x2, sp, #0x20'),('blr','x8')]
 assert ins(0x4db110,32)==[
     ('bl','#0x89150'),('ldr','x21, [x20, #0x20]'),('cbz','x21, #0x4db428'),
     ('ldrb','w8, [x21, #8]'),('cbz','w8, #0x4db17c'),('add','x8, sp, #0x40'),
     ('mov','x1, x20'),('bl','#0x4db7d0')]
 # The builder receives the event in x1 and its result in x8. The
 # spinner call clobbers x0 before the builder and the original never sets it.
 assert ins(0x4db7f0,20)[-2:]==[('ldr','x8, [x1, #0x20]'),('cbz','x8, #0x4db9fc')]
 assert ins(0x4db148,40)==[
     ('mov','x1, x8'),('bl','#0x4de004'),('add','x0, x19, #0x718'),
     ('add','x8, sp, #0x40'),('cmp','x0, x8'),('b.eq','#0x4db168'),
     ('ldp','x1, x2, [sp, #0x40]'),('bl','#0x43c4fc'),('mov','x0, x19'),('bl','#0x4dbb94')]
 assert ins(0x4dbbd0,4)==[('ldr','x0, [x0, #0x710]')]
 assert ins(0x4dc870,8)==[('mov','x1, x26'),('bl','#0xa29da8')]
 assert ins(0xa2a254,28)==[
     ('tbnz','x1, #0x3f, #0xa2a274'),('ldr','x9, [x0, #0x790]'),
     ('ldr','x8, [x0, #0x788]'),('sub','x9, x9, x8'),('cmp','x1, x9, asr #3'),
     ('b.ge','#0xa2a274'),('ldr','x0, [x8, x1, lsl #3]')]
 # The same FileUtils the renderer uses resolves relative Shop images through
 # the installed archive/bundle resolver before deciding whether a row exists.
 assert ptr(0x12c0928+0xe8)==0xa07084 and ptr(0x12c0928+0x38)==0xa05e24
 assert ins(0xa070cc,24)==[
     ('ldr','x8, [x20]'),('ldr','x9, [x8, #0x38]'),('add','x8, sp, #8'),
     ('mov','x0, x20'),('mov','x1, x19'),('blr','x9')]
 # The row takes a substring of the product's artwork path. A basename
 # alone uses the length as the start index, so all such rows are skipped.
 assert ins(0x10f5b0,12)==[('add','x1, x0, #0x58'),('mov','x0, x8'),('b','#0xdaf088')]
 assert ins(0x4dbde0,28)==[
     ('cmn','x19, #1'),('b.eq','#0x4dbdf4'),('mov','w20, #0'),
     ('add','x2, x19, #1'),('b','#0x4dbe1c'),('add','x8, sp, #0x98'),('mov','x0, x23')]
 assert ins(0x4dbe14,28)==[
     ('mov','w20, #1'),('ldr','x2, [sp, #0xa0]'),('sub','x0, x29, #0xc0'),
     ('add','x1, sp, #0x50'),('add','x4, sp, #0x50'),('mov','x3, #-1'),('bl','#0xdaf094')]
 fmt=b'images/diamond_shop/list_ver_1_16/{}\0'
 assert data(0xfacd4e,len(fmt))==fmt
 return dict(native_sha256=hashlib.sha256(raw).hexdigest(),widget_init='0x61377c',town_layouts=[1,3],quest_layout_untouched=2,original_widget_touch_assignment='0x946380',original_wallet_setter='0x407734',wallet_field_only='0x620',storekit_restore_gate='0x4eaba4',native_list_completion='0x4db0dc',native_product_assignment='0x43c4fc',native_list_renderer='0x4dbb94',native_list_item='0xa2a254',original_mission_setup_retained=True,account_and_formation_accessed=False,physical_ui_test=False)

if __name__=='__main__':
 a=argparse.ArgumentParser();a.add_argument('binary',type=Path);a.add_argument('--out',type=Path,required=True);o=a.parse_args();r=verify(o.binary);o.out.write_text(json.dumps(r,indent=2)+'\n');print('PASS: original Shop widget/touch ABI, native wallet event and Town-only layouts pinned; no save or device access.')
