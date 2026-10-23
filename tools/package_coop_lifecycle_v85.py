"""Preserve V84 native image; restore explicit repeat requests and retained formation selection."""
import argparse,hashlib,json,re,struct,zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
PINS={'5555':'afbfc23e4e9e790b0730011086a365c49a82abdc79f3672c15ec7b650c3be951','5595':'b6ae4b54cad8fa06d31e80af93e3b5c38dfa07ffae35e1865fef43b3be12b529'}
NATIVE='fdd3d57df6d6a0d09b30a3b35becb86f53a005c9a459205889aa6999acac89a0'
BOOT='lib/arm64-v8a/libsaomd_boot.js.so';LIB='lib/arm64-v8a/libcocos2dcpp.so'
sha=lambda b:hashlib.sha256(b).hexdigest()
def main():
 p=argparse.ArgumentParser(description=__doc__)
 for n in ['source','output']:p.add_argument('--'+n,type=Path,required=True)
 p.add_argument('--client',choices=PINS,required=True);a=p.parse_args()
 assert sha(a.source.read_bytes())==PINS[a.client]
 old_script=(ROOT/'client/experimental/coop_battle_lifecycle_v84.js').read_text(encoding='utf-8').encode()
 new_script=(ROOT/'client/experimental/coop_battle_lifecycle_v85.js').read_text(encoding='utf-8').encode()
 assert b'0xc9f5e0' not in new_script and new_script.count(b'Interceptor.attach')==5 and old_script.count(b'Interceptor.attach')==4
 with zipfile.ZipFile(a.source) as old:
  native=old.read(LIB);assert sha(native)==NATIVE
  phoff=struct.unpack_from('<Q',native,0x20)[0];phsize,count=struct.unpack_from('<HH',native,0x36);loads=[]
  for i in range(count):
   at=phoff+i*phsize
   if struct.unpack_from('<I',native,at)[0]==1:
    off,va=struct.unpack_from('<QQ',native,at+8);size=struct.unpack_from('<Q',native,at+32)[0];loads.append((off,va,size))
  pins=new_script.decode().split('pins=',1)[1].split('for(const [r,w]',1)[0]
  for r,w in re.findall(r'\[(0x[0-9a-f]+),(0x[0-9a-f]+)\]',pins):
   r,w=int(r,16),int(w,16);off,va,size=next(s for s in loads if s[1]<=r and r+4<=s[1]+s[2]);assert struct.unpack_from('<I',native,off+r-va)[0]==w
  boot=old.read(BOOT)
  def replace(before,after):
   nonlocal boot
   assert boot.count(before)==1,before[:100];boot=boot.replace(before,after,1)
  replace(old_script,new_script)
  replace(b"coop-battle-lifecycle-install-start',{version:84}",b"coop-battle-lifecycle-install-start',{version:85}")
  replace(b'binding={owner,pause,resume,waiting:true,after:frame}',b'binding={owner,pause,resume,waiting:true,after:frame,intent:joinIntent}')
  replace(b'binding=null;if(!options?.preserveJoinIntent)joinIntent=null;rosterKey=null;',b'const keepNew=options?.preserveJoinIntent&&joinIntent!==binding.intent;binding=null;if(!keepNew)joinIntent=null;rosterKey=null;')
  replace(b"  log('quest-original-join-response-completed'",b"  if(p)env.SAOMDCoopBattleLifecycle?.resumeRequestedSession?.(api,p.quest_id,0);\n  log('quest-original-join-response-completed'")
  replace(b"  report('adapter-installed-before-party-construction-required');",b"  env.SAOMDPrivateCoopResume=(owner,role,prepare)=>env.SAOMDCoopBattleLifecycle?.requestPrivateResume?.(clients.get(owner.add(8).toString()),role,prepare,tick,report)===true;\n  report('adapter-installed-before-party-construction-required');")
  a.output.parent.mkdir(parents=True,exist_ok=True)
  with zipfile.ZipFile(a.output,'x') as new:
   for info in old.infolist():
    if not info.filename.upper().startswith('META-INF/'):new.writestr(info,boot if info.filename==BOOT else old.read(info))
 with zipfile.ZipFile(a.source) as old,zipfile.ZipFile(a.output) as new:
  changed=[n for n in new.namelist() if old.read(n)!=new.read(n)];assert changed==[BOOT]
 print(json.dumps(dict(client=a.client,sha256=sha(a.output.read_bytes()),nativeSha256=NATIVE,changedEntries=changed,newRuntimeInterceptors=1,accountDataChanged=False,reentryVerified=False)))
if __name__=='__main__':main()
