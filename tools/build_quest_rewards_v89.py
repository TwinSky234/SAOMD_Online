"""Pinned V87 -> item-only delivery and result evidence; no formation/profile patch."""
import argparse,hashlib,json,re,struct,subprocess,zipfile
from pathlib import Path
from build_multiplayer_identity_probe import repack

ROOT=Path(__file__).resolve().parents[1]
BASES={'5555':'96219add9a8a1d2fbe1f45385a2db813ead3d19e69911b0abee5ace09a62f6d2','5595':'2853b25000d241c2459369d752c5466ebfadafe9fbc83d1120fff0e70c29e72c'}
SPLITS={'5555':'ba7a2e820c3bacf73b3e93b0d1be6192ce622e6190f5d328338d0d9e3f88fc03','5595':'3466bdbca114d16904e6b6329d47596e29a8878d364374ea581cbdd18afb7e05'}
NATIVE='16a644657ea2f563145cc84427fdef892720b61f034413e02d61ed23e03de3c6'
ITEM='8f6bdcdf0a1862e0348ab60dbbe2280853523b29803a6b2429a1ccf970a395e9'
BOOT='lib/arm64-v8a/libsaomd_boot.js.so';LIB='lib/arm64-v8a/libcocos2dcpp.so'
sha=lambda b:hashlib.sha256(b).hexdigest()

def main():
 p=argparse.ArgumentParser(description=__doc__)
 for n in ('inputs','work','sdk','output'):p.add_argument('--'+n,type=Path,required=True)
 a=p.parse_args();a.output.mkdir(exist_ok=False)
 code=(ROOT/'client/experimental/quest_rewards_v89.js').read_bytes()
 assert sha((ROOT/'split_InstallTimeAssetPack/assets/item.bin').read_bytes())==ITEM
 android=a.sdk/'platforms/android-35/android.jar';classes=a.output/'classes';classes.mkdir();dex=a.output/'dex';dex.mkdir()
 java=ROOT/'android/java/org/cocos2dx/lib'
 subprocess.run(['javac','-source','8','-target','8','-classpath',str(android),'-d',str(classes),*[str(java/(n+'.java')) for n in ('SaomdFreeShop','SaomdQuestCoop','SaomdQuestRewards')]],check=True)
 subprocess.run([str(a.sdk/'build-tools/35.0.1/d8.bat'),'--lib',str(android),'--min-api','26','--output',str(dex),*[str(f) for f in sorted(classes.rglob('*.class'))]],check=True)
 worker=(dex/'classes.dex').read_bytes();reports={}
 for port in BASES:
  base=a.inputs/(port+'-base.apk');split=a.work/('coop-catalog-v87-'+port)/'signed/v87-arm64-aligned-debugSigned.apk'
  assert sha(base.read_bytes())==BASES[port];assert sha(split.read_bytes())==SPLITS[port]
  with zipfile.ZipFile(base) as old:old_entries={n:sha(old.read(n)) for n in old.namelist() if not n.upper().startswith('META-INF/')}
  repack(base,a.output/(port+'-base.apk'),{'classes4.dex':worker})
  with zipfile.ZipFile(a.output/(port+'-base.apk')) as new:
   changed=[n for n in new.namelist() if n in old_entries and sha(new.read(n))!=old_entries[n]];assert changed==['classes4.dex']
  with zipfile.ZipFile(split) as z:
   native=z.read(LIB);assert sha(native)==NATIVE;boot=z.read(BOOT)
   assert b'installLocalPartySelection' in boot and b'installCoopBattleLifecycle' in boot
   loads=[];off=struct.unpack_from('<Q',native,32)[0];size,count=struct.unpack_from('<HH',native,54)
   for i in range(count):
    at=off+i*size
    if struct.unpack_from('<I',native,at)[0]==1:
     fileoff,va=struct.unpack_from('<QQ',native,at+8);filesize=struct.unpack_from('<Q',native,at+32)[0];loads.append((fileoff,va,filesize))
   sites={int(r,16):int(w,16) for r,w in re.findall(rb'\[(0x[a-f0-9]+),(0x[a-f0-9]+)\]',code)}
   sites.update({0xc9b38c:0xa9ba6ffc,0xdd4778:0xa9be4ff4,0xdd48a4:0xa9bd57f6,0xd6dd50:0x2a0003e1,0xd636ec:0x942ab3da,0xf9275c:0xa9ba6ffc})
   for r,w in sites.items():
    f,v,n=next(s for s in loads if s[1]<=r and r+4<=s[1]+s[2]);assert struct.unpack_from('<I',native,f+r-v)[0]==w,(hex(r),hex(w))
  addition=b'\n;(function(){\n'+code+b'\nconst tag=Memory.allocUtf8String("SAOMD_QUEST_REWARDS"),log=new NativeFunction(Module.getGlobalExportByName("__android_log_write"),"int",["int","pointer","pointer"]);const report=(event,data={})=>log(4,tag,Memory.allocUtf8String(JSON.stringify({event,...data})));try{globalThis.SAOMDQuestRewardsV89=installQuestRewardsV89(Process.getModuleByName("libcocos2dcpp.so"),globalThis,report,"'+ITEM.encode()+b'");}catch(e){report("quest-rewards-v89-rejected",{reason:String(e.message).slice(0,100)});}\n})();\n'
  repack(split,a.output/(port+'-arm64.apk'),{BOOT:boot+addition})
  reports[port]={'base_sha256':sha((a.output/(port+'-base.apk')).read_bytes()),'arm64_sha256':sha((a.output/(port+'-arm64.apk')).read_bytes()),'native_sha256':NATIVE,'original_boot_prefix_sha256':sha(boot),'new_source_sha256':sha(code),'native_sites_verified':len(sites),'base_changes':['classes4.dex'],'arm64_changes':[BOOT],'formation_code_changed':False,'completion_grants_enabled':False}
 (a.output/'build.json').write_text(json.dumps(reports,indent=2)+'\n');print(json.dumps(reports,indent=2))
if __name__=='__main__':main()
