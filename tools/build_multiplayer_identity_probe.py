"""Build-only additive identity probe from pinned V29 and each preserved base."""
import argparse,hashlib,json,struct,zipfile,zlib,subprocess,re
from pathlib import Path
from p44869_multiplayer_gate import is_signature,BOOT,LIB
ROOT=Path(__file__).resolve().parents[1]
BASES={'5555':'be770bbc97059ef6441139875104d792c1cb0898ab98562a432332f73756478d',
       '5595':'edb50c502fb016ef37bcf02a6d949c8db1f3e9a783ecc514acf699b6c66116ad'}
SPLIT='878542551b21af6e2cd5936dcbd0656296b1f9e57d5c868afa22b07364ec72af'
def sha(b):return hashlib.sha256(b).hexdigest()

def adapt_verified_module_size(boot,profile):
 # The separate zero-filled wire record extends only the final LOAD by 24.
 # Keep exact-size guards rather than disabling/loosening the original bridges.
 if profile.get('patchedSha256')!='482f1e6b243f4b732b76e3bbfdccabfe73f4d8a3b8e6250eb71d818dc09a0a58' or profile.get('recordRva')!=40330480:
  raise ValueError('Unverified module-size adaptation')
 pattern=rb'\b(SIZE|EXPECTED_MODULE_SIZE|__p448614_size)(\s*=\s*)40330480\b'
 result,count=re.subn(pattern,lambda m:m.group(1)+m.group(2)+b'40330504',boot)
 if count!=13:raise ValueError('Expected exactly 13 pinned legacy module-size declarations')
 return result
def inspect_dex(data):
 if data[:8] not in (b'dex\n035\0',b'dex\n038\0',b'dex\n039\0'):raise ValueError('Wrong DEX')
 u32=lambda off:struct.unpack_from('<I',data,off)[0]
 if len(data)!=u32(32) or hashlib.sha1(data[32:]).digest()!=data[12:32] or zlib.adler32(data[12:])&0xffffffff!=u32(8):raise ValueError('DEX checksums')
 if u32(96)!=1:raise ValueError('Only one additive class allowed')
 def string(i):
  off=u32(u32(60)+i*4)
  while data[off]&128:off+=1
  off+=1
  return data[off:data.index(b'\0',off)].decode()
 tid=u32(u32(100));name=string(u32(u32(68)+4*tid))
 if name!='Lorg/cocos2dx/lib/SaomdMultiplayerIdentity;':raise ValueError('Unexpected class')
 return name
def repack(source,output,extra):
 with zipfile.ZipFile(source) as z:
  if z.testzip() or len(z.namelist())!=len(set(z.namelist())):raise ValueError('Bad source ZIP')
  old={i.filename:z.read(i) for i in z.infolist() if not is_signature(i.filename)}
  with zipfile.ZipFile(output,'x') as target:
   for info in z.infolist():
    if not is_signature(info.filename):target.writestr(info,extra.get(info.filename,z.read(info)))
   for name,data in extra.items():
    if name not in old:target.writestr(name,data)
 with zipfile.ZipFile(output) as z:
  if z.testzip() or len(z.namelist())!=len(set(z.namelist())):raise ValueError('Bad candidate ZIP')
  for name,data in old.items():
   if z.read(name)!=extra.get(name,data):raise ValueError('Unexpected payload change: '+name)
  if set(z.namelist())!=set(old)|set(extra):raise ValueError('Unexpected payload')
 return sha(output.read_bytes())
def main():
 p=argparse.ArgumentParser();p.add_argument('--work',type=Path,required=True);p.add_argument('--sdk',type=Path,required=True);p.add_argument('--version',choices=['v37','v38','v39','v40','v41','v42'],default='v42');p.add_argument('--static-native',type=Path,required=True);p.add_argument('--native-tick',type=Path,required=True);a=p.parse_args()
 tick=a.native_tick.read_bytes()
 if a.version!='v42':raise ValueError('Historical candidates require their matching source checkout; this installer registers all 13 renderer methods')
 expected_tick='fb121a9dd400e9c86e87499d542dd79ce5b26e56ddb1cacdcce94cf71b701026' if a.version=='v42' else 'ab80c01d97509e4f959d439c1fcb7f9bc517bbfb216d88c470943c567c710480'
 if sha(tick)!=expected_tick:raise ValueError('Unverified JNI renderer bridge')
 profile=None
 if a.static_native:
  profile=json.loads(a.static_native.with_suffix('.json').read_text())
  if profile['version']!=1 or profile['patchedSha256']!='482f1e6b243f4b732b76e3bbfdccabfe73f4d8a3b8e6250eb71d818dc09a0a58' or sha(a.static_native.read_bytes())!=profile['patchedSha256']:raise ValueError('Unverified static native library')
 out=a.work/('identity-'+a.version);out.mkdir(exist_ok=False)
 classes=out/'classes';classes.mkdir();dex=out/'dex';dex.mkdir()
 android=a.sdk/'platforms/android-35/android.jar'
 subprocess.run(['javac','-source','8','-target','8','-classpath',str(android),'-d',str(classes),str(ROOT/'android/java/org/cocos2dx/lib/SaomdMultiplayerIdentity.java')],check=True)
 subprocess.run([str(a.sdk/'build-tools/35.0.1/d8.bat'),'--lib',str(android),'--min-api','26','--output',str(dex),str(classes/'org/cocos2dx/lib/SaomdMultiplayerIdentity.class')],check=True)
 data=(dex/'classes.dex').read_bytes();defined=inspect_dex(data);reports={}
 for port,name in [('5555','original-base.apk'),('5595','current-5595-base.apk')]:
  source=a.work/'second-instance-5555'/name
  if sha(source.read_bytes())!=BASES[port]:raise ValueError('Wrong original base')
  with zipfile.ZipFile(source) as z:
   if 'classes3.dex' in z.namelist():raise ValueError('Additive DEX already present')
  reports[port]=repack(source,out/(port+'-base-unsigned.apk'),{'classes3.dex':data})
 split=a.work/'town-restore/signed-v29/v29-aligned-debugSigned.apk'
 if sha(split.read_bytes())!=SPLIT:raise ValueError('Wrong V29 split')
 with zipfile.ZipFile(split) as z:
  boot=z.read(BOOT)
  if profile and sha(z.read(LIB))!=profile['sourceSha256']:raise ValueError('Static native source mismatch')
 # Replace only the two exact checked-in V29 modules inside the pinned boot.
 # Installing a new independent hook before their guards invalidates prefixes.
 for name in ['client/p44869_private_photon.js','client/native_party_tick/install.js']:
  previous=subprocess.check_output(['git','show','c4a44e2:'+name],cwd=ROOT,text=True).encode()
  if boot.count(previous)!=1:raise ValueError('Pinned V29 source module missing: '+name)
  boot=boot.replace(previous,(ROOT/name).read_text().encode(),1)
 if profile:
  boot=adapt_verified_module_size(boot,profile)
  pattern=rb'const config=(\{[^\n]+?\});config.installNativeTick'
  matches=list(re.finditer(pattern,boot))
  if len(matches)!=1:raise ValueError('Unique baked config missing')
  match=matches[0];config=json.loads(match.group(1));config['restoreTownPeerProfiles']=a.version in ('v41','v42');config['nativeSha256']=profile['patchedSha256'];config['nativeIdentityPatch']=profile
  boot=boot[:match.start(1)]+json.dumps(config,separators=(',',':')).encode()+boot[match.end(1):]
 probe=(ROOT/'client/multiplayer_identity_probe.js').read_bytes()
 code=b';(function(){\n'+probe+b'\nconst logger=new NativeFunction(Module.getGlobalExportByName("__android_log_write"),"int",["int","pointer","pointer"]);const tag=Memory.allocUtf8String("SAOMD_MP_IDENTITY");const report=(event,data={})=>logger(4,tag,Memory.allocUtf8String(JSON.stringify({event,...data})));try{globalThis.SAOMDMultiplayerIdentityProbe=installMultiplayerIdentityProbe(Process.getModuleByName("libcocos2dcpp.so"),globalThis,report);report("native-identity-provider-installed");}catch(_){report("native-identity-provider-disabled");}\n})();\n'
 if profile:
  needle=b'globalThis,report);report("native-identity-provider-installed")'
  if code.count(needle)!=1:raise ValueError('Identity initializer missing')
  code=code.replace(needle,b'globalThis,report,'+json.dumps(profile,separators=(',',':')).encode()+b');report("native-identity-provider-installed")')
 extra={BOOT:code+boot}
 if profile:extra[LIB]=a.static_native.read_bytes()
 extra['lib/arm64-v8a/libsaomd_party_tick.so']=tick
 reports['split']=repack(split,out/(a.version+'-arm64-unsigned.apk'),extra)
 report={'scope':'authenticated-response-JNI-to-native-Town-identity','unsignedSha256':reports,'newClass':defined,'newDexSha256':sha(data),'nativeBridgeSha256':sha(tick),'legacyExactSizeDeclarationsUpdated':13,'existingDexAndUndeclaredPayloadsPreserved':True,'staticNativeProfile':profile,'globalNativeIdentityWritten':False,'accountCredentialsExposed':False}
 (out/'build.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2))
if __name__=='__main__':main()
