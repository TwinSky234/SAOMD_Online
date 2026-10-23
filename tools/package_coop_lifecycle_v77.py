"""Keep V76's per-client data policies and add a private battle lifecycle test."""
import argparse,hashlib,json,struct,zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
OLD='bc6b99a8deb457ae56bd271c0752291650ffd40eb504b0673507a6f554b40003'
NEW='bd6ab7ef045e728853af46eb9aff794d1d6fa513c736f4e92229146807ed31a6'
SOURCES={'5555':'8960849e93fe7fc54365b6b3b53cecd5dd39b7022a5ca6b52d81a16f927f7ed5','5595':'34c9c9c0cd6cf3f7f49243688778bb349afbd0ac44c6bba6c2c1059ed5eabc90'}
BOOT='lib/arm64-v8a/libsaomd_boot.js.so';LIB='lib/arm64-v8a/libcocos2dcpp.so'
sha=lambda b:hashlib.sha256(b).hexdigest()
p=argparse.ArgumentParser()
for n in ['source','native','output']:p.add_argument('--'+n,type=Path,required=True)
p.add_argument('--client',choices=['5555','5595'],required=True);a=p.parse_args()
assert sha(a.source.read_bytes())==SOURCES[a.client];native=a.native.read_bytes();assert sha(native)==NEW
script=(ROOT/'client/experimental/coop_battle_lifecycle_v77.js').read_text()
phoff=struct.unpack_from('<Q',native,0x20)[0];phsize,phcount=struct.unpack_from('<HH',native,0x36)
def word(r):
 for i in range(phcount):
  at=phoff+i*phsize
  if struct.unpack_from('<I',native,at)[0]!=1:continue
  off,va=struct.unpack_from('<QQ',native,at+8);size=struct.unpack_from('<Q',native,at+32)[0]
  if va<=r and r+4<=va+size:return struct.unpack_from('<I',native,off+r-va)[0]
import re
pins=script.split('pins=',1)[1].split('for(const [r,w]',1)[0]
for r,w in re.findall(r'\[(0x[0-9a-f]+),(0x[0-9a-f]+)\]',pins):assert word(int(r,16))==int(w,16)
with zipfile.ZipFile(a.source)as old:
 assert sha(old.read(LIB))==OLD
 boot=old.read(BOOT);assert boot.count(OLD.encode())>=3
 boot=boot.replace(OLD.encode(),NEW.encode())
 trailer='\n;(function(){\n'+script+'''
const logFn=new NativeFunction(Module.getGlobalExportByName('__android_log_write'),'int',['int','pointer','pointer']);
const tag=Memory.allocUtf8String('SAOMD_COOP_LIFECYCLE');
const report=(event,data={})=>logFn(4,tag,Memory.allocUtf8String(JSON.stringify({event,...data})));
try{globalThis.SAOMDCoopBattleLifecycle=installCoopBattleLifecycle(Process.getModuleByName('libcocos2dcpp.so'),globalThis,report);}
catch(error){report('coop-battle-lifecycle-rejected',{reason:String(error.message).slice(0,100)});}
})();
'''
 boot+=trailer.encode();a.output.parent.mkdir(parents=True,exist_ok=True)
 with zipfile.ZipFile(a.output,'x')as new:
  for info in old.infolist():
   if info.filename.upper().startswith('META-INF/'):continue
   new.writestr(info,boot if info.filename==BOOT else native if info.filename==LIB else old.read(info))
with zipfile.ZipFile(a.source)as old,zipfile.ZipFile(a.output)as new:
 changed=[n for n in new.namelist()if old.read(n)!=new.read(n)];assert set(changed)=={BOOT,LIB}
print(json.dumps({'client':a.client,'sha256':sha(a.output.read_bytes()),'nativeSha256':NEW,'changedEntries':changed,'accountAndFormationMembersChanged':False,'sharedBattleVerified':False,'rewardDeliveryEnabled':False}))
