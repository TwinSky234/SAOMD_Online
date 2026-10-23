"""Account-scoped selection persistence plus read-only Java result-crash diagnostics."""
import argparse,hashlib,json,re,struct,zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
PINS={'5555':'56e8b98e65c6ad22d141e2d537c3d0482f0bc2a879743502f087b08aa1fd9fb6','5595':'e3927370cdac66c8b8d04dbd1bde6e098ad808cdefa3398ab08de4d26af1c734'}
BASES={'5555':'f7cc88b9ee5573784cd908ac1caa87fd55195f5f95e6eb179ba48ec1868502b8','5595':'5d0298cac6125c5e896909ca22118c8e58a62dc93008d28d40551fb711245541'}
BOOT='lib/arm64-v8a/libsaomd_boot.js.so';LIB='lib/arm64-v8a/libcocos2dcpp.so'
NATIVE='fdd3d57df6d6a0d09b30a3b35becb86f53a005c9a459205889aa6999acac89a0'
sha=lambda b:hashlib.sha256(b).hexdigest()
def write(source,out,replacements):
 with zipfile.ZipFile(source) as old,zipfile.ZipFile(out,'x') as new:
  for info in old.infolist():
   if not info.filename.upper().startswith('META-INF/'):new.writestr(info,replacements.get(info.filename,old.read(info)))
 with zipfile.ZipFile(source) as old,zipfile.ZipFile(out) as new:
  changed=[n for n in new.namelist() if old.read(n)!=new.read(n)];assert set(changed)==set(replacements)
 return changed
def main():
 p=argparse.ArgumentParser(description=__doc__)
 for name in ['source','base','rebuilt-base','output']:p.add_argument('--'+name,type=Path,required=True)
 p.add_argument('--client',choices=PINS,required=True);a=p.parse_args()
 assert sha(a.source.read_bytes())==PINS[a.client];assert sha(a.base.read_bytes())==BASES[a.client]
 source=(ROOT/'client/experimental/local_party_selection_v86.js').read_bytes()
 with zipfile.ZipFile(a.source) as old:
  native=old.read(LIB);assert sha(native)==NATIVE
  phoff=struct.unpack_from('<Q',native,0x20)[0];phsize,count=struct.unpack_from('<HH',native,0x36);loads=[]
  for i in range(count):
   at=phoff+i*phsize
   if struct.unpack_from('<I',native,at)[0]==1:
    off,va=struct.unpack_from('<QQ',native,at+8);size=struct.unpack_from('<Q',native,at+32)[0];loads.append((off,va,size))
  for r,w in re.findall(rb'\[(0x[0-9a-f]+),(0x[0-9a-f]+)\]',source):
   r,w=int(r,16),int(w,16);off,va,size=next(s for s in loads if s[1]<=r and r+4<=s[1]+s[2]);assert struct.unpack_from('<I',native,off+r-va)[0]==w
  boot=old.read(BOOT);anchor=b"    // Town's first actor is constructed before the scene-ready identity gate."
  assert boot.count(anchor)==1
  boot=boot.replace(anchor,b'    env.SAOMDLocalPartySelection?.restore?.();\n'+anchor,1)
  options={'seedWire':'100000001','seedId':2} if a.client=='5595' else {}
  boot+=b'\n;(function(){\n'+source+b'\nconst log=new NativeFunction(Module.getGlobalExportByName("__android_log_write"),"int",["int","pointer","pointer"]);\nconst tag=Memory.allocUtf8String("SAOMD_COOP_LIFECYCLE");\nconst report=(event,data={})=>log(4,tag,Memory.allocUtf8String(JSON.stringify({event,...data})));\ntry{globalThis.SAOMDLocalPartySelection=installLocalPartySelection(Process.getModuleByName("libcocos2dcpp.so"),globalThis,'+json.dumps(options).encode()+b',report);}catch(error){report("local-party-selection-rejected",{reason:String(error.message).slice(0,100)});}\n})();\n'
 with zipfile.ZipFile(a.rebuilt_base) as rebuilt: dex=rebuilt.read('classes.dex')
 assert dex.startswith(b'dex\n') and b'SAOMD_RENDER_JAVA' in dex
 a.output.mkdir(parents=True,exist_ok=False)
 changes={'arm64':write(a.source,a.output/'v86-arm64.apk',{BOOT:boot}),'base':write(a.base,a.output/'v86-base.apk',{'classes.dex':dex})}
 (a.output/'boot.js').write_bytes(boot)
 print(json.dumps({'client':a.client,'changedEntries':changes,'nativeSha256':NATIVE,'newInterceptors':1,'formationMembersChanged':False,'backendWritten':False,'resultCrashFixed':False}))
if __name__=='__main__':main()
