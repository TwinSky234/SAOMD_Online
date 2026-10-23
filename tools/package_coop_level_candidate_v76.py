"""Package the one-event difficulty adaptation and private departure test.

Keeps each client's existing formation policy and Scout recovery. No bases,
asset packs, backend/account state or rewards are changed.
"""
import argparse,hashlib,json,zipfile
from pathlib import Path
OLD='0c64a87b3c3ac1db579145ed59e43f41a56b5f16b85e37124f28d6b5bf709676'
NEW='bc6b99a8deb457ae56bd271c0752291650ffd40eb504b0673507a6f554b40003'
SOURCES={'5595':'95385872e1fb111b49332ab312dc39a3aa785af600c699ac283162f822c09c22',
         '5555':'ac103ebb0783f5d9688279c8f90fe5c6d91370541823227e7fa31b8a4f83a814'}
BOOT='lib/arm64-v8a/libsaomd_boot.js.so';LIB='lib/arm64-v8a/libcocos2dcpp.so'
sha=lambda b:hashlib.sha256(b).hexdigest()
p=argparse.ArgumentParser()
for n in ['source','native','output']:p.add_argument('--'+n,type=Path,required=True)
p.add_argument('--client',choices=['5555','5595'],required=True);a=p.parse_args()
assert sha(a.source.read_bytes())==SOURCES[a.client]
native=a.native.read_bytes();assert sha(native)==NEW
with zipfile.ZipFile(a.source) as old:
 assert sha(old.read(LIB))==OLD
 boot=old.read(BOOT)
 assert boot.count(OLD.encode())>=3 and b'globalThis.SAOMDPrivateDepartureAcknowledgement=true' not in boot
 boot=boot.replace(OLD.encode(),NEW.encode())
 boot+=b'\n;globalThis.SAOMDPrivateDepartureAcknowledgement=true;\n'
 a.output.parent.mkdir(parents=True,exist_ok=True)
 with zipfile.ZipFile(a.output,'x') as new:
  for info in old.infolist():
   if info.filename.upper().startswith('META-INF/'):continue
   value=boot if info.filename==BOOT else native if info.filename==LIB else old.read(info)
   new.writestr(info,value)
with zipfile.ZipFile(a.source) as old,zipfile.ZipFile(a.output) as new:
 changed=[n for n in new.namelist() if old.read(n)!=new.read(n)]
 assert set(changed)=={BOOT,LIB}
print(json.dumps({'client':a.client,'sha256':sha(a.output.read_bytes()),'nativeSha256':NEW,
 'changedEntries':changed,'formationPolicyPreserved':True,'privateFreeEventOnly':True,
 'persistentRunAuthorization':False,'rewardsEnabled':False,'battleVerified':False}))
