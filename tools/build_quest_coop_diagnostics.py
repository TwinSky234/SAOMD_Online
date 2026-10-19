"""Append read-only quest diagnostics to the exact V56 ARM split; preserve all other payloads."""
import argparse,hashlib,json,zipfile,struct
from pathlib import Path
from build_multiplayer_identity_probe import repack
PIN='61f50f51d476d6d5ce9ad38c6418b4fd31dd8b36c1e91c72536ae55830121429'
BOOT='lib/arm64-v8a/libsaomd_boot.js.so'
LIB='lib/arm64-v8a/libcocos2dcpp.so'
def main():
 p=argparse.ArgumentParser();p.add_argument('--source',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args()
 if hashlib.sha256(a.source.read_bytes()).hexdigest()!=PIN:raise ValueError('Exact V56 source required')
 with zipfile.ZipFile(a.source)as z:boot=z.read(BOOT);native=z.read(LIB)
 if b'quest-entry-diagnostics-ready'in boot:raise ValueError('Already appended')
 for r,w in [(0xde7060,0xa9bc5ff8),(0xde74e4,0xa9bd57f6),(0xde7794,0xa9bd57f6),
             (0xe2f488,0xa9bb67fa),(0xe2ef58,0xa9bb67fa),(0xc99860,0xa9bd57f6)]:
  if struct.unpack_from('<I',native,r)[0]!=w:raise ValueError('Native quest handler changed')
 script=(Path(__file__).resolve().parents[1]/'client/quest_coop_restore.js').read_bytes()
 trailer=b'\n;(function(){\n'+script+b'\nconst fn=new NativeFunction(Module.getGlobalExportByName("__android_log_write"),"int",["int","pointer","pointer"]);const tag=Memory.allocUtf8String("SAOMD_QUEST_COOP");const report=(event,data={})=>fn(4,tag,Memory.allocUtf8String(JSON.stringify({event,...data})));try{globalThis.SAOMDQuestCoop=installQuestCoopDiagnostics(Process.getModuleByName("libcocos2dcpp.so"),globalThis,report);}catch(e){report("quest-entry-rejected",{reason:String(e.message)});}\n})();\n'
 sha=repack(a.source,a.output,{BOOT:boot+trailer})
 report={'sha256':sha,'sourceSha256':PIN,'bootPrefixPreserved':True,'changedMembers':[BOOT],
         'nativeAndRendererUnchanged':True,'accountDataChanged':False,'joiningEnabled':False}
 a.output.with_suffix('.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2))
if __name__=='__main__':main()
