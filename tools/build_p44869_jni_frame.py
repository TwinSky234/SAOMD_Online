"""Build staged native-load/JNI experiments. Never installs; exact P4.48.69 only."""
import argparse,copy,hashlib,io,json,zipfile
from pathlib import Path
from p44869_multiplayer_gate import APK_SHA,ELF_SHA,BOOT_SHA,LIB,BOOT,is_signature

GADGET='lib/arm64-v8a/libsaomd_gadget.so'
TICK='lib/arm64-v8a/libsaomd_party_tick.so'
def sha(b):return hashlib.sha256(b).hexdigest()
def gadget_dependency(raw,output):
    import lief
    from elftools.elf.elffile import ELFFile
    before=ELFFile(io.BytesIO(raw))
    executable={s.name:(s['sh_addr'],s.data()) for s in before.iter_sections() if s['sh_flags']&4}
    image=lief.ELF.parse(list(raw))
    if 'libsaomd_party_tick.so' in image.libraries:raise ValueError('Dependency already present')
    image.add_library('libsaomd_party_tick.so');image.write(str(output))
    patched=output.read_bytes();after=ELFFile(io.BytesIO(patched))
    for name,(address,data) in executable.items():
        s=after.get_section_by_name(name)
        if not s or s['sh_addr']!=address or s.data()!=data:
            raise ValueError('Gadget executable section changed: '+name)
    old_symbols={s.name:s['st_value'] for s in before.get_section_by_name('.dynsym').iter_symbols() if s['st_value']}
    new_symbols={s.name:s['st_value'] for s in after.get_section_by_name('.dynsym').iter_symbols() if s['st_value']}
    if old_symbols!=new_symbols:raise ValueError('Gadget exported function addresses changed')
    needed=[t.needed for t in after.get_section_by_name('.dynamic').iter_tags() if t.entry.d_tag=='DT_NEEDED']
    if needed.count('libsaomd_party_tick.so')!=1:raise ValueError('Dependency not recorded')
    return patched

def prepare(source,tick,output,mode,room_diagnostics=False,town_network=False,repair_party_number=False):
    from elftools.elf.elffile import ELFFile
    if room_diagnostics and mode!='party':raise ValueError('Room diagnostics require party mode')
    if town_network and mode!='party':raise ValueError('Town networking requires private adapter mode')
    if repair_party_number and mode!='party':raise ValueError('Party number recovery requires private adapter mode')
    raw=source.read_bytes()
    if sha(raw)!=APK_SHA:raise ValueError('Wrong baseline APK')
    native=tick.read_bytes();elf=ELFFile(io.BytesIO(native))
    if elf['e_machine']!='EM_AARCH64':raise ValueError('Wrong bridge architecture')
    imports=[s.name for s in elf.get_section_by_name('.dynsym').iter_symbols() if s.name and s['st_shndx']=='SHN_UNDEF']
    allowed={'__cxa_finalize','__cxa_atexit','__android_log_write','__android_log_print','clock_gettime'}
    if set(imports)-allowed:raise ValueError('Unexpected bridge imports')
    if elf.get_section_by_name('.init_array'):raise ValueError('Unexpected bridge constructors')
    with zipfile.ZipFile(io.BytesIO(raw)) as z:
        if z.testzip() or len(z.namelist())!=len(set(z.namelist())):raise ValueError('Source ZIP invalid')
        original={i.filename:z.read(i) for i in z.infolist()}
        if sha(original[LIB])!=ELF_SHA or sha(original[BOOT])!=BOOT_SHA:raise ValueError('Wrong source payload')
        if TICK in original:raise ValueError('Bridge already present')
        gadget_file=output.with_suffix('.gadget.so')
        if gadget_file.exists() or output.exists():raise ValueError('Output already exists')
        output.parent.mkdir(parents=True,exist_ok=True)
        gadget=gadget_dependency(original[GADGET],gadget_file)
        boot=original[BOOT]
        root=Path(__file__).resolve().parents[1]
        logger='const writer=new NativeFunction(Module.getGlobalExportByName("__android_log_write"),"int",["int","pointer","pointer"]);const tag=Memory.allocUtf8String("SAOMD_JNI_FRAME");const report=event=>writer(4,tag,Memory.allocUtf8String(String(event)));'
        if mode=='pass':
            code=(root/'client/native_party_tick/install.js').read_text()
            code+='\n'+logger+'try{installNativePartyFrame(Process.getModuleByName("libcocos2dcpp.so"),globalThis,true,report);report("pass-through-installed");}catch(error){report("disabled: "+String(error));}\n'
            boot=b';(function(){\n'+code.encode()+b'\n})();\n'+boot
        elif mode=='party':
            from build_p44869_private_photon import prepare as party_prepare
            temp=output.with_suffix('.party.tmp.apk')
            if temp.exists():raise ValueError('Temporary output exists')
            party_prepare(source,root/'client/p44869_private_photon.js',temp,tick,room_diagnostics,town_network,repair_party_number)
            with zipfile.ZipFile(temp) as candidate:boot=candidate.read(BOOT)
        with zipfile.ZipFile(output,'x') as dst:
            for info in z.infolist():
                if not is_signature(info.filename):
                    data=gadget if info.filename==GADGET else boot if info.filename==BOOT else original[info.filename]
                    dst.writestr(copy.copy(info),data)
            dst.writestr(TICK,native,compress_type=zipfile.ZIP_DEFLATED)
    with zipfile.ZipFile(output) as check:
        if check.testzip():raise ValueError('Candidate CRC failure')
        for name,data in original.items():
            if not is_signature(name) and name not in (GADGET,BOOT) and check.read(name)!=data:
                raise ValueError('Unrelated payload changed: '+name)
        if not check.read(BOOT).endswith(original[BOOT]):raise ValueError('Original boot not preserved')
    result={'mode':mode,'sourceSha256':sha(raw),'candidateSha256':sha(output.read_bytes()),
        'gadgetOriginalSha256':sha(original[GADGET]),'gadgetPatchedSha256':sha(gadget),
        'nativeBridgeSha256':sha(native),'gadgetExecutableSectionsAndAddressesPreserved':True,
        'gameLibraryUnchanged':True,'dexUnchanged':True,'originalBootPreservedAsSuffix':True,
        'bridgeImports':imports,'roomDiagnostics':room_diagnostics,'townNetwork':town_network,'repairPartyNumber':repair_party_number,'signed':False,'installed':False,'multiplayerValidated':False}
    output.with_suffix('.json').write_text(json.dumps(result,indent=2)+'\n')
    return result

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    for name in ('source','tick','output'):p.add_argument('--'+name,type=Path,required=True)
    p.add_argument('--deps',type=Path,required=True)
    p.add_argument('--mode',choices=('load','pass','party'),required=True)
    p.add_argument('--room-diagnostics',action='store_true')
    p.add_argument('--town-network',action='store_true')
    p.add_argument('--repair-party-number',action='store_true')
    a=p.parse_args()
    import sys
    sys.path.insert(0,str(a.deps.resolve()))
    if a.room_diagnostics and a.mode!='party':p.error('Room diagnostics require party mode')
    print(json.dumps(prepare(a.source,a.tick,a.output,a.mode,a.room_diagnostics,a.town_network,a.repair_party_number),indent=2))
