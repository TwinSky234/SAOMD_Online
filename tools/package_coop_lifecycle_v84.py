"""Keep V83 native battle fix; retire an ended session on its next profile request."""
import argparse,hashlib,json,re,struct,zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
PINS={'5555':'5c17d4927ce85134306ae96296753abcd87c1e3542de181d8117337c416f5dab','5595':'62d0ff402e02a41c325b9f928fe980b6184507b661995b011b123fdbf6de8c97'}
NATIVE='fdd3d57df6d6a0d09b30a3b35becb86f53a005c9a459205889aa6999acac89a0'
BOOT='lib/arm64-v8a/libsaomd_boot.js.so';LIB='lib/arm64-v8a/libcocos2dcpp.so'
sha=lambda b:hashlib.sha256(b).hexdigest()
def main():
 p=argparse.ArgumentParser(description=__doc__)
 for n in ['source','output']:p.add_argument('--'+n,type=Path,required=True)
 p.add_argument('--client',choices=PINS,required=True);a=p.parse_args()
 assert sha(a.source.read_bytes())==PINS[a.client]
 old_script=(ROOT/'client/experimental/coop_battle_lifecycle_v80.js').read_text(encoding='utf-8').encode()
 new_script=(ROOT/'client/experimental/coop_battle_lifecycle_v84.js').read_text(encoding='utf-8').encode()
 assert b'0xc9f5e0' not in new_script and new_script.count(b'Interceptor.attach')==old_script.count(b'Interceptor.attach')==4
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
  replace(b"coop-battle-lifecycle-install-start',{version:80}",b"coop-battle-lifecycle-install-start',{version:84}")
  replace(b"const row=clients.get(args[0].toString());\n        if(row && row.ready && !row.requested && partyOwner(row.owner) &&",
   b"const row=clients.get(args[0].toString());\n        if(this.returnAddress.equals(m.base.add(0x159f1b4)))env.SAOMDCoopBattleLifecycle?.rearmConnection?.(row,tick,report);\n        if(row && row.ready && !row.requested && partyOwner(row.owner) &&")
  # Re-entry can block before the next profile request. Use the already-installed
  # Party update hook, after Town's initializer has fully returned, as well.
  replace(b"const row=clients.get(args[0].add(8).toString());\n        if(row){\n          if(tick)tick.observe(row.owner);",
   b"const row=clients.get(args[0].add(8).toString());\n        if(row){\n          env.SAOMDCoopBattleLifecycle?.rearmConnection?.(row,tick,report);\n          if(tick)tick.observe(row.owner);")
  replace(b'partyRetire(owner){closeHost();if(binding&&binding.owner.equals(owner)){binding=null;joinIntent=null;rosterKey=null;}}',
   b'partyRetire(owner,options){closeHost();if(binding&&binding.owner.equals(owner)){binding=null;if(!options?.preserveJoinIntent)joinIntent=null;rosterKey=null;}}')
  a.output.parent.mkdir(parents=True,exist_ok=True)
  with zipfile.ZipFile(a.output,'x') as new:
   for info in old.infolist():
    if not info.filename.upper().startswith('META-INF/'):new.writestr(info,boot if info.filename==BOOT else old.read(info))
 with zipfile.ZipFile(a.source) as old,zipfile.ZipFile(a.output) as new:
  changed=[n for n in new.namelist() if old.read(n)!=new.read(n)];assert changed==[BOOT]
 print(json.dumps(dict(client=a.client,sha256=sha(a.output.read_bytes()),nativeSha256=NATIVE,changedEntries=changed,newRuntimeInterceptors=0,accountDataChanged=False,reentryVerified=False)))
if __name__=='__main__':main()
