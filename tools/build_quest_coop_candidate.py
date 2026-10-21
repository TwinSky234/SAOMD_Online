"""Build from preserved installed bases and the exact V56 native split."""
import argparse,hashlib,json,re,struct,subprocess,zipfile
from pathlib import Path
from build_multiplayer_identity_probe import repack,inspect_dex
ROOT=Path(__file__).resolve().parents[1]
PINS={'5555':'9d0fcb7f4d2259a0cb90409796d65e2eebced485212939552f993c4acbf2b75f',
      '5595':'749f7f8bcee699c991c26edd0c3c520dff5e9308540ea71af0808bb49efa8a68'}
SPLIT='61f50f51d476d6d5ce9ad38c6418b4fd31dd8b36c1e91c72536ae55830121429'
def main():
 p=argparse.ArgumentParser();p.add_argument('--inputs',type=Path,required=True);p.add_argument('--split',type=Path,required=True);p.add_argument('--sdk',type=Path,required=True);p.add_argument('--output',type=Path,required=True);p.add_argument('--bridge',type=Path);p.add_argument('--native',type=Path);p.add_argument('--uid-profile',type=Path,required=True);p.add_argument('--version',choices=['v73'],default='v73');p.add_argument('--town-recovery-formation',type=int);a=p.parse_args()
 if a.town_recovery_formation is not None and not 1<=a.town_recovery_formation<=4096:raise ValueError('User-confirmed recovery formation out of bounds')
 sha=lambda b:hashlib.sha256(b).hexdigest()
 sources={port:a.inputs/(port+'-base.apk')for port in PINS}
 for port,source in sources.items():
  if sha(source.read_bytes())!=PINS[port]:raise ValueError('Preserved base mismatch '+port)
 if sha(a.split.read_bytes())!=SPLIT:raise ValueError('Exact V56 split required')
 a.output.mkdir(exist_ok=False);classes=a.output/'classes';classes.mkdir();dex3=a.output/'dex3';dex3.mkdir();dex4=a.output/'dex4';dex4.mkdir()
 android=a.sdk/'platforms/android-35/android.jar';java=ROOT/'android/java/org/cocos2dx/lib'
 subprocess.run(['javac','-source','8','-target','8','-classpath',str(android),'-d',str(classes),*[str(java/(n+'.java'))for n in ['SaomdMultiplayerIdentity','SaomdFreeShop','SaomdQuestCoop']]],check=True)
 folder=classes/'org/cocos2dx/lib';d8=str(a.sdk/'build-tools/35.0.1/d8.bat')
 subprocess.run([d8,'--lib',str(android),'--min-api','26','--output',str(dex3),str(folder/'SaomdMultiplayerIdentity.class')],check=True)
 workers=[p for p in sorted(folder.glob('*.class'))if p.name!='SaomdMultiplayerIdentity.class']
 subprocess.run([d8,'--lib',str(android),'--min-api','26','--output',str(dex4),*[str(p)for p in workers]],check=True)
 identity=(dex3/'classes.dex').read_bytes();inspect_dex(identity);worker=(dex4/'classes.dex').read_bytes()
 with zipfile.ZipFile(sources['5595'])as z:card=z.read('assets/free-shop-card.png')
 if sha(card)!='b09ad81e65fcd653b39bf8da82f6aeb55f58f3dcb97283ee6150433c0415ae1f':raise ValueError('Original Shop card mismatch')
 result={}
 for port,source in sources.items():result[port]=repack(source,a.output/(port+'-base-unsigned.apk'),{'classes3.dex':identity,'classes4.dex':worker,'assets/free-shop-card.png':card})
 bootname='lib/arm64-v8a/libsaomd_boot.js.so'
 with zipfile.ZipFile(a.split)as z:boot=z.read(bootname)
 old=subprocess.check_output(['git','show','a1a86b6:client/p44869_private_photon.js'],cwd=ROOT)
 new=(ROOT/'client/p44869_private_photon.js').read_text().encode()
 if boot.count(old)!=1:raise ValueError('Pinned native adapter source not unique')
 if boot.count(b'globalThis.SAOMDNativeCodec =')!=1:raise ValueError('Original native JSON codec absent')
 boot=boot.replace(old,new,1)
 if a.version=='v73':
  if not a.bridge or sha(a.bridge.read_bytes())!='a37c442d480d2d5464ae7fafd0396268ee9284205bf4d2c74caed7304a7c2120':raise ValueError('Verified V60/V61 bridge required; V62 getter hook is rejected')
  installer=subprocess.check_output(['git','show','f3134dc:client/native_party_tick/install.js'],cwd=ROOT)
  if boot.count(installer)!=1:raise ValueError('Pinned renderer installer not unique')
  boot=boot.replace(installer,(ROOT/'client/native_party_tick/install.js').read_bytes(),1)
 if not a.native or not a.uid_profile:raise ValueError('V63 requires verified native reader and profile')
 uid=json.loads(a.uid_profile.read_text());native=a.native.read_bytes()
 if uid.get('patchedSha256')!='0c64a87b3c3ac1db579145ed59e43f41a56b5f16b85e37124f28d6b5bf709676' or sha(native)!=uid['patchedSha256']:raise ValueError('Pinned V63 native reader mismatch')
 # Verify JS opcode guards against the actual packaged ELF, independently of
 # mocked JS fixtures. A wrong new pin must fail before signing/installing.
 addon=(ROOT/'client/quest_coop_directory.js').read_text()
 peer_source=(ROOT/'client/experimental/coop_peer_profile_v65.js').read_text()
 pin_text=addon.split('const pins=',1)[1].split('for(const [r,w]',1)[0]+peer_source.split('const pins=',1)[1].split('for(const [r,w]',1)[0]
 phoff=struct.unpack_from('<Q',native,0x20)[0];phsize,phcount=struct.unpack_from('<HH',native,0x36)
 loads=[]
 for i in range(phcount):
  at=phoff+i*phsize
  if struct.unpack_from('<I',native,at)[0]==1:
   offset,va=struct.unpack_from('<QQ',native,at+8);size=struct.unpack_from('<Q',native,at+32)[0];loads.append((offset,va,size))
 for r,w in re.findall(r'\[(0x[0-9a-f]+),(0x[0-9a-f]+)\]',pin_text):
  r,w=int(r,16),int(w,16);segment=next(s for s in loads if s[1]<=r and r+4<=s[1]+s[2])
  if struct.unpack_from('<I',native,segment[0]+r-segment[1])[0]!=w:raise ValueError('Packaged native addon pin mismatch '+hex(r))
 with zipfile.ZipFile(a.split)as z:
  if sha(z.read('lib/arm64-v8a/libcocos2dcpp.so'))!='dfb3bf429bceca1094c9b77889640bd125047bbfa46baff78d8a937266687471':raise ValueError('Native mapped baseline mismatch')
 old_sha=b'482f1e6b243f4b732b76e3bbfdccabfe73f4d8a3b8e6250eb71d818dc09a0a58'
 if boot.count(old_sha)<3:raise ValueError('Expected native identity pins absent')
 boot=boot.replace(old_sha,uid['patchedSha256'].encode())
 script=b'globalThis.SAOMDQuestUidReadPatch='+json.dumps(uid,separators=(',',':')).encode()+b';\n'+(ROOT/'client/quest_coop_directory.js').read_bytes()
 trailer=b'\n;(function(){\n'+script+b'\nconst fn=new NativeFunction(Module.getGlobalExportByName("__android_log_write"),"int",["int","pointer","pointer"]);const tag=Memory.allocUtf8String("SAOMD_QUEST_COOP");const report=(event,data={})=>fn(4,tag,Memory.allocUtf8String(JSON.stringify({event,...data})));try{globalThis.SAOMDQuestCoopDirectory=installQuestCoopDirectory(Process.getModuleByName("libcocos2dcpp.so"),globalThis,report);}catch(e){report("quest-directory-rejected",{reason:String(e.message)});}\n})();\n'
 trailer+=b'\n;(function(){\n'+(b'globalThis.SAOMDTownFormationRecoveryId='+str(a.town_recovery_formation).encode()+b';\n' if a.town_recovery_formation is not None else b'')+peer_source.encode()+b'\nconst fn=new NativeFunction(Module.getGlobalExportByName("__android_log_write"),"int",["int","pointer","pointer"]);const tag=Memory.allocUtf8String("SAOMD_QUEST_COOP");const report=(event,data={})=>fn(4,tag,Memory.allocUtf8String(JSON.stringify({event,...data})));try{const candidate=installCoopPeerProfiles(Process.getModuleByName("libcocos2dcpp.so"),globalThis,globalThis.SAOMDQuestCoopDirectory,report);candidate.enable();globalThis.SAOMDCoopPeerProfiles=candidate;}catch(e){report("quest-peer-profile-experiment-rejected",{reason:String(e.message)}); }\n})();\n'
 replacements={bootname:boot+trailer,'lib/arm64-v8a/libcocos2dcpp.so':native}
 if a.bridge:replacements['lib/arm64-v8a/libsaomd_party_tick.so']=a.bridge.read_bytes()
 result['split']=repack(a.split,a.output/(a.version+'-arm64-unsigned.apk'),replacements)
 report={'townRecoveryFormation':a.town_recovery_formation,'sha256':result,'sourceBases':PINS,'sourceSplit':SPLIT,'originalDex1And2Preserved':True,'nativeGameUnchanged':False,'nativeChange':'two Party UID read BLs and empty RX padding; shared getter untouched','nativeSha256':uid['patchedSha256'],'rendererBridgeChanged':bool(a.bridge),'accountDataChanged':False,'identityDexSha256':sha(identity),'workerDexSha256':sha(worker)}
 (a.output/'build.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2))
if __name__=='__main__':main()
