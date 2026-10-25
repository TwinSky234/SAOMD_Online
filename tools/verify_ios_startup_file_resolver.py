"""Execute original FileUtils absolute-path handling, without real file/save I/O."""
import argparse,json
from pathlib import Path
from verify_ios_character_hydration import Machine,NATIVE_SHA
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2,UC_ARM64_REG_X3,UC_ARM64_REG_X8

def check(binary,snapshot):
    m=Machine(binary,snapshot,None)
    assert m.rva_read(0x12c0928+7*8,'<Q')[0]==m.base+0xa05e24
    assert m.rva_read(0x12c0928+31*8,'<Q')[0]==m.base+0xa0711c
    files=m.heap+0xa000;table=m.heap+0xa200;name=m.heap+0xa600;out=m.heap+0xa800
    m.put(files,'<Q',table);m.put(table+31*8,'<Q',m.base+0xa0711c)
    before=bytes(m.u.mem_read(files,0x110));cases=[]
    for text in ['/x','/private/Library/Application Support/startup-cache/'+'a'*64]:
        m.string(name,text.encode());input_before=bytes(m.u.mem_read(name,24))
        m.u.reg_write(UC_ARM64_REG_X8,out);m.call(0xa05e24,files,name)
        assert m.string_bytes(out)==text.encode() and bytes(m.u.mem_read(name,24))==input_before
        if len(text)>22:assert m.read(name,'<Q')!=m.read(out,'<Q'),'Output must own an independent string'
        assert bytes(m.u.mem_read(files,0x110))==before
        cases.append(dict(bytes=len(text),result_equals_input=True,filename_input_unchanged=True,search_paths_and_cache_unchanged=True))
    # The original relative-file helper must see the real logical directory,
    # not a SHA-only blob name, for a plist's sibling PNG to remain reachable.
    def strings(u,address,size,_):
        off=address-m.base;x0,x1,x2,x3=[u.reg_read(r) for r in [UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2,UC_ARM64_REG_X3]]
        if off==0xdaeecc:
            at=m.string_bytes(x0).rfind(bytes([x1]));u.reg_write(UC_ARM64_REG_X0,at&((1<<64)-1));m.modeled.add('libcxx_string_rfind')
        elif off==0xdaf094:m.string(x0,m.string_bytes(x1)[x2:x2+x3]);m.modeled.add('libcxx_substring_constructor')
        elif off==0xdaeff8:
            text=m.string_bytes(x0)+bytes(u.mem_read(x1,x2))
            if u.mem_read(x0+23,1)[0]&128:m.frees.add(m.read(x0,'<Q')[0])
            m.string(x0,text);u.reg_write(UC_ARM64_REG_X0,x0);m.modeled.add('libcxx_string_append')
        else:return
        m.finish_host()
    m.u.hook_add(UC_HOOK_CODE,strings)
    m.put(table+41*8,'<Q',m.base+0xa05b78) # Original filename-lookup helper, empty fixture map.
    relative=m.heap+0xac00;m.string(name,b'name_input_s.png')
    parent=b'/private/cache/original-ui-v1/ui/name_input/name_input_s.plist';m.string(relative,parent)
    before=bytes(m.u.mem_read(files,0x110));m.u.reg_write(UC_ARM64_REG_X8,out)
    m.call(0xa063d4,files,name,relative)
    expected=b'/private/cache/original-ui-v1/ui/name_input/name_input_s.png'
    assert m.string_bytes(out)==expected and bytes(m.u.mem_read(files,0x110))==before
    return dict(native_sha256=NATIVE_SHA,original_fullPathForFilename='0xa05e24',original_isAbsolutePath='0xa0711c',
        vtable='0x12c0928',full_path_slot=7,cases=cases,original_relative_file_helper='0xa063d4',
        original_relative_texture_resolution_verified=True,modeled=sorted(m.modeled),
        physical_device_test=False,network_attempted=False,real_files_or_accounts_accessed=False)
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('binary',type=Path);p.add_argument('snapshot',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
    text=json.dumps(check(a.binary,a.snapshot),indent=2)+'\n'
    if a.out:a.out.write_text(text)
    print(text)
