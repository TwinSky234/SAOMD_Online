"""Execute the compiled ARM64 mode gate/JNI setter in isolated CPU memory."""
import argparse
import hashlib
import json
from pathlib import Path
from elftools.elf.elffile import ELFFile
from unicorn import Uc,UC_ARCH_ARM64,UC_MODE_ARM,UC_HOOK_CODE
import struct
from unicorn.arm64_const import UC_ARM64_REG_X0,UC_ARM64_REG_X1,UC_ARM64_REG_X2,UC_ARM64_REG_X20,UC_ARM64_REG_X21,UC_ARM64_REG_X29,UC_ARM64_REG_LR,UC_ARM64_REG_PC,UC_ARM64_REG_SP


def verify(path):
    with path.open('rb') as f:
        elf=ELFFile(f)
        if elf['e_machine']!='EM_AARCH64':raise ValueError('ARM64 required')
        segments=[s for s in elf.iter_segments() if s['p_type']=='PT_LOAD']
        end=max(s['p_vaddr']+s['p_memsz'] for s in segments)
        u=Uc(UC_ARCH_ARM64,UC_MODE_ARM);u.mem_map(0,(end+4095)&~4095)
        for segment in segments:u.mem_write(segment['p_vaddr'],segment.data())
        symbols={s.name:s['st_value'] for s in elf.get_section_by_name('.dynsym').iter_symbols() if s['st_value']}
        imports={s.name for s in elf.get_section_by_name('.dynsym').iter_symbols() if s.name and s['st_shndx']=='SHN_UNDEF'}
        if imports-{'__cxa_finalize','__cxa_atexit','__android_log_write','__android_log_print','clock_gettime','memcpy'}:
            raise ValueError('unexpected native imports')
    sentinel=0x10000000;u.mem_map(sentinel,8192)
    env,table,text=sentinel+0x800,sentinel+0x900,sentinel+0xf00
    root=b'/isolated/download'
    u.mem_write(env,struct.pack('<Q',table));u.mem_write(text,root+b'\0')
    u.mem_write(sentinel+0x700,struct.pack('<Q',sentinel+0x1600))
    u.mem_write(sentinel+0x1600+0xe8,struct.pack('<Q',sentinel+0x160))
    for index,offset in [(168,0x120),(169,0x130),(170,0x140)]:
        u.mem_write(table+index*8,struct.pack('<Q',sentinel+offset))
    searches=[];manifest_requests=[]
    def cpp_string(address):
        raw=bytes(u.mem_read(address,24));first=raw[0]
        if first&1:
            _,size,pointer=struct.unpack('<QQQ',raw);return bytes(u.mem_read(pointer,size)).decode()
        return raw[1:1+(first>>1)].decode()
    def boundary(uc,at,size,user):
        if at not in [sentinel+x for x in (0x100,0x110,0x120,0x130,0x140,0x160,0x170,0x180,0x1b0,0x1c0,0x1d0)]:return
        if at==sentinel+0x100:value=sentinel+0x700
        elif at==sentinel+0x110:
            obj=uc.reg_read(UC_ARM64_REG_X1);cap,n,p=struct.unpack('<QQQ',bytes(uc.mem_read(obj,24)))
            assert cap&1 and bytes(uc.mem_read(p,n))==root
            assert uc.reg_read(UC_ARM64_REG_X2)==1
            searches.append(root.decode());value=0
        elif at==sentinel+0x120:value=len(root)
        elif at==sentinel+0x130:value=text
        elif at==sentinel+0x160:value=int(cpp_string(uc.reg_read(UC_ARM64_REG_X1))!='project.manifest')
        elif at==sentinel+0x180:value=sentinel+0x780
        elif at==sentinel+0x1b0:value=sentinel+0x780
        elif at==sentinel+0x1c0:value=1
        elif at==sentinel+0x1d0:
            manifest_requests.append(cpp_string(uc.reg_read(UC_ARM64_REG_X1)));value=0
        else:value=0
        uc.reg_write(UC_ARM64_REG_X0,value);uc.reg_write(UC_ARM64_REG_PC,uc.reg_read(UC_ARM64_REG_LR))
    u.hook_add(UC_HOOK_CODE,boundary)
    # The only external helper used by the root setter is memcpy.
    with path.open('rb') as f:
        elf=ELFFile(f)
        for section in elf.iter_sections():
            if section['sh_type']!='SHT_RELA':continue
            names=elf.get_section(section['sh_link'])
            for row in section.iter_relocations():
                if row['r_info_type']==1027: # R_AARCH64_RELATIVE at base zero
                    u.mem_write(row['r_offset'],struct.pack('<Q',row['r_addend']))
                if row['r_info_sym'] and names.get_symbol(row['r_info_sym']).name in ('memcpy','__android_log_print'):
                    # Root is ASCII and fixed-length for this fixture; use native
                    # libc boundaries only, not a replacement game implementation.
                    target=0x150 if names.get_symbol(row['r_info_sym']).name=='memcpy' else 0x170
                    u.mem_write(row['r_offset'],struct.pack('<Q',sentinel+target))
    def copy(uc,at,size,user):
        if at!=sentinel+0x150:return
        dest=uc.reg_read(UC_ARM64_REG_X0);src=uc.reg_read(UC_ARM64_REG_X1);n=uc.reg_read(UC_ARM64_REG_X2)
        uc.mem_write(dest,bytes(uc.mem_read(src,n)));uc.reg_write(UC_ARM64_REG_PC,uc.reg_read(UC_ARM64_REG_LR))
    u.hook_add(UC_HOOK_CODE,copy)
    def call(name,value=0,x0=0,x1=0):
        u.reg_write(UC_ARM64_REG_X0,x0);u.reg_write(UC_ARM64_REG_X1,x1);u.reg_write(UC_ARM64_REG_X2,value)
        u.reg_write(UC_ARM64_REG_LR,sentinel);u.reg_write(UC_ARM64_REG_SP,sentinel+4096)
        u.emu_start(symbols[name],sentinel,count=500)
        if u.reg_read(UC_ARM64_REG_PC)!=sentinel:raise ValueError('native mode gate did not return')
        return u.reg_read(UC_ARM64_REG_X0)
    setter='Java_org_cocos2dx_lib_SaomdOriginalFirstLogin_nativePublishEligibility'
    original=sentinel+0x1900
    u.mem_write(original,b'https://assets-defrag-gl.gree.net/assets/\0')
    assert call('sl_asset_base',x0=original)==original
    assert call('sl_request_tutorial',x0=1)==0
    assert call('sl_request_tutorial',x0=2)==0
    assert call('sl_tutorial_resource_root')==0
    assert call('sl_secondary_party_vector')==0
    cases=[dict(case='default-existing-profile',mode=call('sl_tutorial_mode'))]
    call(setter,1);cases.append(dict(case='identity-without-resource-root',mode=call('sl_tutorial_mode')))
    assert call('sl_secondary_party_vector')==0
    assert call('sl_asset_base',x0=original)==original
    assert call('sl_configure_asset_paths',x0=sentinel+0x100,x1=sentinel+0x110)==1
    call('Java_org_cocos2dx_lib_SaomdOriginalFirstLogin_nativePublishResourceRoot',1,x0=env)
    for value in [1,0,2]:
        call(setter,value);cases.append(dict(published=value,mode=call('sl_tutorial_mode')))
        selected=call('sl_asset_base',x0=original)
        if value==1:
            assert bytes(u.mem_read(selected,128)).split(b'\0')[0]==b'https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-original-assets/assets/'
        else:assert selected==original
    if [x['mode'] for x in cases]!=[1,1,0,1,1] or searches!=[root.decode()]:raise ValueError('native gate behavior mismatch')
    assert call('sl_create_name')==0
    assert call('sl_configure_name_factory',x0=sentinel+0x180)==1
    assert call('sl_create_name')==sentinel+0x780 and len(searches)==1
    call(setter,1)
    assert call('sl_create_name')==sentinel+0x780 and len(searches)==2
    assert bytes(u.mem_read(call('sl_secondary_party_vector'),24))==bytes(24)
    assert call('sl_secondary_party_vector',x0=original)==original
    assert call('sl_configure_asset_diagnostics',sentinel+0x1d0,x0=sentinel+0x1b0,x1=sentinel+0x1c0)==1
    assert call('sl_lookup_master',x0=original,x1=original)==sentinel+0x780
    assert call('sl_manifest_loaded',x0=original)==1
    filename=sentinel+0x1e00;u.mem_write(filename,b'\x20project.manifest\0'+bytes(7))
    call(setter,0);call('sl_load_manifest',x0=original,x1=filename)
    call(setter,1);call('sl_load_manifest',x0=original,x1=filename)
    assert manifest_requests==['project.manifest',root.decode()+'/project.manifest']
    # Execute the URL-callsite thunk with the real compiled selector. The game
    # used MOV, so the thunk must preserve LR/SP while returning x0 and x20.
    thunk=sentinel+0x1a00
    words=[0xa9bf7bfd,0xaa1403e0,0x580000d0,0xd63f0200,
           0xaa0003f4,0xa8c17bfd,0xd65f03c0,0xd503201f]
    u.mem_write(thunk,struct.pack('<8IQ',*words,symbols['sl_asset_base']))
    for eligible in [0,1]:
        call(setter,eligible)
        u.reg_write(UC_ARM64_REG_X20,original);u.reg_write(UC_ARM64_REG_X29,0x1234)
        u.reg_write(UC_ARM64_REG_LR,sentinel);u.reg_write(UC_ARM64_REG_SP,sentinel+4096)
        u.emu_start(thunk,sentinel,count=500)
        assert u.reg_read(UC_ARM64_REG_PC)==sentinel
        assert u.reg_read(UC_ARM64_REG_SP)==sentinel+4096 and u.reg_read(UC_ARM64_REG_X29)==0x1234
        assert u.reg_read(UC_ARM64_REG_X0)==u.reg_read(UC_ARM64_REG_X20)
        assert (u.reg_read(UC_ARM64_REG_X0)==original)==(eligible==0)
    # Null secondary list is represented by an empty vector only in the fresh
    # profile. Existing pointers and the original copy destination are retained.
    party_thunk=sentinel+0x1b80
    words=[0xa9bf7be0,0xaa1503e0,0x580000d0,0xd63f0200,
           0xa9400801,0xa8c17be0,0xd65f03c0,0xd503201f]
    u.mem_write(party_thunk,struct.pack('<8IQ',*words,symbols['sl_secondary_party_vector']))
    vector=sentinel+0x1f00;u.mem_write(vector,struct.pack('<QQQ',12,34,56));call(setter,1)
    for source,expected in [(0,(0,0)),(vector,(12,34))]:
        u.reg_write(UC_ARM64_REG_X0,original);u.reg_write(UC_ARM64_REG_X21,source)
        u.reg_write(UC_ARM64_REG_LR,sentinel);u.reg_write(UC_ARM64_REG_SP,sentinel+4096)
        u.emu_start(party_thunk,sentinel,count=500)
        assert u.reg_read(UC_ARM64_REG_PC)==sentinel and u.reg_read(UC_ARM64_REG_SP)==sentinel+4096
        assert u.reg_read(UC_ARM64_REG_X0)==original and u.reg_read(UC_ARM64_REG_X21)==source
        assert (u.reg_read(UC_ARM64_REG_X1),u.reg_read(UC_ARM64_REG_X2))==expected
    call(setter,0);assert call('sl_secondary_party_vector')==0
    return dict(scope='isolated-compiled-first-login-mode',sha256=hashlib.sha256(path.read_bytes()).hexdigest(),
                cases=cases,asset_url_selection_and_thunk_verified=True,
                private_manifest_fallback_verified=True,fresh_empty_secondary_party_thunk_verified=True,
                game_state_accessed=False,account_state_changed=False)


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('library',type=Path);p.add_argument('--output',type=Path,required=True)
    a=p.parse_args();r=verify(a.library);a.output.write_text(json.dumps(r,indent=2)+'\n',encoding='utf-8');print(json.dumps(r,indent=2))
