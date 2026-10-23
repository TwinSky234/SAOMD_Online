"""Extend V86 only at catalog guards, lifecycle and the original difficulty call."""
import argparse,hashlib,json,zipfile
from pathlib import Path
from build_coop_catalog_v87 import build
ROOT=Path(__file__).resolve().parents[1]
PINS={'5555':'8419e789241c4ac753d562c1f0052e1912904ca2785428ed8a8663d94b880df6','5595':'afc81b592b7e0b44e4da307df5930d67826a53e3eb7b628e93ddc56a45d9d8fd'}
BOOT='lib/arm64-v8a/libsaomd_boot.js.so';LIB='lib/arm64-v8a/libcocos2dcpp.so'
sha=lambda b:hashlib.sha256(b).hexdigest()
def source(name):return (ROOT/name).read_text(encoding='utf-8').encode()
def main():
 p=argparse.ArgumentParser(description=__doc__)
 for n in ['source','native','profile','output']:p.add_argument('--'+n,type=Path,required=True)
 p.add_argument('--client',choices=PINS,required=True);a=p.parse_args();assert sha(a.source.read_bytes())==PINS[a.client]
 audit=build();catalog=json.loads(source('client/experimental/coop_catalog_v87.json'))
 assert catalog=={k:audit[k] for k in ['version','build','sources','approved']}
 profile=json.loads(a.profile.read_text());native=a.native.read_bytes();assert sha(native)==profile['patchedSha256'] and profile['sourceSha256']=='fdd3d57df6d6a0d09b30a3b35becb86f53a005c9a459205889aa6999acac89a0'
 with zipfile.ZipFile(a.source) as old:
  before=old.read(LIB);assert sha(before)==profile['sourceSha256'] and len(native)==len(before)
  assert all(x==y or 0x21c2a00<=i<0x21c2a80 for i,(x,y) in enumerate(zip(before,native)))
  boot=old.read(BOOT)
  def replace(before,after):
   nonlocal boot
   assert boot.count(before)==1,before[:120];boot=boot.replace(before,after,1)
  replace(source('client/experimental/coop_battle_lifecycle_v85.js'),source('client/experimental/coop_battle_lifecycle_v87.js'))
  olddir=source('client/quest_coop_directory.js');newdir=source('client/experimental/quest_coop_directory_v87.js')
  def gate(s):return s.split(b'function coopDepartureAckAllowed',1)[1].split(b'function validateCoopDirectoryResult',1)[0]
  replace(b'function coopDepartureAckAllowed'+gate(olddir),b'function coopDepartureAckAllowed'+gate(newdir))
  replace(b'if(bytes<32||bytes>48||bytes%16)return;',b'if(bytes<16||bytes>48||bytes%16)return;')
  replace(b'if(!coopDepartureAckAllowed(state))',b'const level=lookupLevel(api,state.questId,state.nativeDifficulty);\n   if(level.isNull()||level.readU32()!==state.questId)return;state.catalogDifficulty=level.add(4).readU8();\n   if(!coopDepartureAckAllowed(state,env.SAOMDCoopCatalogPolicy))')
  replace(b"coop-battle-lifecycle-install-start',{version:85}",b"coop-battle-lifecycle-install-start',{version:87}")
  boot+=b'\n;(function(){\n'+source('client/experimental/coop_catalog_policy_v87.js')+b'\nglobalThis.SAOMDCoopCatalogPolicy=createCoopCatalogPolicy('+json.dumps(catalog,separators=(',',':')).encode()+b');\n})();\n'
  # No residual single-event restriction remains in the two extended modules.
  assert b'v.questId!==4202021' not in boot and b'quest:4202021' not in boot
  a.output.mkdir(parents=True,exist_ok=False)
  with zipfile.ZipFile(a.output/'v87-arm64.apk','x') as new:
   for info in old.infolist():
    if not info.filename.upper().startswith('META-INF/'):new.writestr(info,boot if info.filename==BOOT else native if info.filename==LIB else old.read(info))
  (a.output/'boot.js').write_bytes(boot)
 with zipfile.ZipFile(a.source) as old,zipfile.ZipFile(a.output/'v87-arm64.apk') as new:
  changed=[n for n in new.namelist() if old.read(n)!=new.read(n)];assert set(changed)=={BOOT,LIB}
 print(json.dumps({'client':a.client,'changedEntries':changed,'nativeSha256':sha(native),'catalogEntries':len(catalog['approved']),'newInterceptors':0,'baseChanged':False,'accountOrFormationMembersChanged':False,'liveQuestVerified':False}))
if __name__=='__main__':main()
