"""Prepare an unsigned DEVELOPMENT split; never installs or edits the source APK."""
import argparse
import copy
import hashlib
import io
import json
from pathlib import Path
import zipfile
from p44869_multiplayer_gate import APK_SHA,ELF_SHA,BOOT_SHA,LIB,BOOT,is_signature

def sha(data):return hashlib.sha256(data).hexdigest()
def prepare(source,adapter,output,native_tick=None,room_diagnostics=False,town_network=False,repair_party_number=False):
    raw=source.read_bytes()
    if sha(raw)!=APK_SHA:raise ValueError('Wrong P4.48.69 APK')
    script=adapter.read_bytes()
    if b'function installP44869PrivatePhoton(' not in script:raise ValueError('Missing adapter installer')
    config={'appId':'9b037705-051b-4962-bb0a-0b18097520db',
            'developmentAnonymous':True,'nativeSha256':ELF_SHA}
    if town_network:config['townNetwork']=True
    if repair_party_number:
        if not native_tick:raise ValueError('Party number recovery requires native bridge')
        config['repairEmptyPartyName']=True
    if room_diagnostics:
        if not native_tick:raise ValueError('Room diagnostics require native bridge')
        config['roomDiagnostics']=True
    native_data=None
    if native_tick:
        native_data=native_tick.read_bytes()
        if native_data[:6]!=b'\x7fELF\x02\x01' or int.from_bytes(native_data[18:20],'little')!=183:
            raise ValueError('Native tick must be little-endian ARM64 ELF')
        script+=(adapter.parent/'native_party_tick/install.js').read_bytes()
        config['nativeFrameBridge']=True
    tick_init='config.installNativeTick=installNativePartyFrame;' if native_data else ''
    start=('\n;try{const config='+json.dumps(config)+';'
           +tick_init+
           'const writer=new NativeFunction(Module.getGlobalExportByName("__android_log_write"),'
           '"int",["int","pointer","pointer"]);const tag=Memory.allocUtf8String("SAOMD_PRIVATE_PHOTON");'
           'config.onEvent=function(event){writer(4,tag,Memory.allocUtf8String(JSON.stringify(event)));};'
           'installP44869PrivatePhoton(config);'
           '}catch(error){const failure=new NativeFunction(Module.getGlobalExportByName("__android_log_write"),'
           '"int",["int","pointer","pointer"]);failure(6,Memory.allocUtf8String("SAOMD_PRIVATE_PHOTON"),'
           'Memory.allocUtf8String("adapter-disabled: "+String(error)));}\n').encode()
    result=io.BytesIO()
    with zipfile.ZipFile(io.BytesIO(raw)) as src:
        if src.testzip() is not None:raise ValueError('Invalid source CRC')
        if len(src.namelist())!=len(set(src.namelist())):raise ValueError('Duplicate entries')
        original={item.filename:src.read(item.filename) for item in src.infolist()}
        if sha(original[LIB])!=ELF_SHA or sha(original[BOOT])!=BOOT_SHA:
            raise ValueError('Wrong native or boot fingerprint')
        # Verify before the historical boot script installs its own inline hooks.
        boot=b';(function(){\n'+script+start+b'\n})();\n'+original[BOOT]
        with zipfile.ZipFile(result,'w') as target:
            target.comment=src.comment
            for item in src.infolist():
                if not is_signature(item.filename):
                    target.writestr(copy.copy(item),boot if item.filename==BOOT else original[item.filename])
            if native_data:
                name='lib/arm64-v8a/libsaomd_party_tick.so'
                if name in original:raise ValueError('Native tick already present')
                target.writestr(name,native_data,compress_type=zipfile.ZIP_DEFLATED)
    payload=result.getvalue()
    with zipfile.ZipFile(io.BytesIO(payload)) as check:
        if check.testzip() is not None:raise ValueError('Invalid candidate CRC')
        for name,data in original.items():
            if not is_signature(name) and name!=BOOT and check.read(name)!=data:
                raise ValueError('Unrelated payload changed')
        if not check.read(BOOT).endswith(original[BOOT]):raise ValueError('Original boot altered')
    with output.open('xb') as target:target.write(payload)
    return {'candidateSha256':sha(payload),'sourceSha256':sha(raw),'nativeSha256':ELF_SHA,
            'originalBootSha256':BOOT_SHA,'candidateBootSha256':sha(boot),
            'adapterSha256':sha(script),'nativeBytesUnchanged':True,'originalBootPreservedAsSuffix':True,
            'installed':False,'signed':False,'developmentOnly':True,'accountBound':False,
            'inGamePartyFlowValidated':False,'nativeFrameExperimental':bool(native_data),
            'nativeFrameSha256':sha(native_data) if native_data else None,
            'townNetwork':town_network,'repairPartyNumber':repair_party_number,
            'scope':'PartyNetwork and TownNetwork private Photon adapter candidate' if town_network else 'PartyNetwork private Photon adapter candidate'}

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    for name in ('source','adapter','output'):parser.add_argument('--'+name,type=Path,required=True)
    parser.add_argument('--native-tick',type=Path)
    parser.add_argument('--room-diagnostics',action='store_true')
    parser.add_argument('--town-network',action='store_true')
    parser.add_argument('--repair-party-number',action='store_true')
    args=parser.parse_args();report=prepare(args.source,args.adapter,args.output,args.native_tick,args.room_diagnostics,args.town_network,args.repair_party_number)
    args.output.with_suffix('.json').write_text(json.dumps(report,indent=2)+'\n')
    print(json.dumps(report,indent=2))
