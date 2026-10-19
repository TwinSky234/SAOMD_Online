"""Build from preserved installed bases and the exact V56 native split."""
import argparse,hashlib,json,subprocess,zipfile
from pathlib import Path
from build_multiplayer_identity_probe import repack,inspect_dex
ROOT=Path(__file__).resolve().parents[1]
PINS={'5555':'9d0fcb7f4d2259a0cb90409796d65e2eebced485212939552f993c4acbf2b75f',
      '5595':'749f7f8bcee699c991c26edd0c3c520dff5e9308540ea71af0808bb49efa8a68'}
SPLIT='61f50f51d476d6d5ce9ad38c6418b4fd31dd8b36c1e91c72536ae55830121429'
def main():
 p=argparse.ArgumentParser();p.add_argument('--inputs',type=Path,required=True);p.add_argument('--split',type=Path,required=True);p.add_argument('--sdk',type=Path,required=True);p.add_argument('--output',type=Path,required=True);p.add_argument('--bridge',type=Path);p.add_argument('--version',choices=['v61'],default='v61');a=p.parse_args()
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
 if a.version=='v61':
  if not a.bridge or sha(a.bridge.read_bytes())!='a37c442d480d2d5464ae7fafd0396268ee9284205bf4d2c74caed7304a7c2120':raise ValueError('Verified V60/V61 bridge required; V62 getter hook is rejected')
  installer=subprocess.check_output(['git','show','f3134dc:client/native_party_tick/install.js'],cwd=ROOT)
  if boot.count(installer)!=1:raise ValueError('Pinned renderer installer not unique')
  boot=boot.replace(installer,(ROOT/'client/native_party_tick/install.js').read_bytes(),1)
 script=(ROOT/'client/quest_coop_directory.js').read_bytes()
 trailer=b'\n;(function(){\n'+script+b'\nconst fn=new NativeFunction(Module.getGlobalExportByName("__android_log_write"),"int",["int","pointer","pointer"]);const tag=Memory.allocUtf8String("SAOMD_QUEST_COOP");const report=(event,data={})=>fn(4,tag,Memory.allocUtf8String(JSON.stringify({event,...data})));try{globalThis.SAOMDQuestCoopDirectory=installQuestCoopDirectory(Process.getModuleByName("libcocos2dcpp.so"),globalThis,report);}catch(e){report("quest-directory-rejected",{reason:String(e.message)});}\n})();\n'
 replacements={bootname:boot+trailer}
 if a.bridge:replacements['lib/arm64-v8a/libsaomd_party_tick.so']=a.bridge.read_bytes()
 result['split']=repack(a.split,a.output/(a.version+'-arm64-unsigned.apk'),replacements)
 report={'sha256':result,'sourceBases':PINS,'sourceSplit':SPLIT,'originalDex1And2Preserved':True,'nativeGameUnchanged':True,'rendererBridgeChanged':bool(a.bridge),'accountDataChanged':False,'identityDexSha256':sha(identity),'workerDexSha256':sha(worker)}
 (a.output/'build.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2))
if __name__=='__main__':main()
