"""Append Town promotion restoration to the exact installed V42 split only."""
import argparse,hashlib,json,zipfile
from pathlib import Path
from build_multiplayer_identity_probe import repack
BOOT='lib/arm64-v8a/libsaomd_boot.js.so'
PIN='86f36cd52e7c2e8808f08e03ff8f7f9c6e2c097bc6c3993e7dcf651c65393e57'
UNSIGNED_PIN='70439bc5d57e6e89c311a18bae279d811fd5ec37d532a4caf0d38bf44bd68b8a'
def main():
 p=argparse.ArgumentParser();p.add_argument('--source',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args()
 actual=hashlib.sha256(a.source.read_bytes()).hexdigest()
 if actual not in (PIN,UNSIGNED_PIN):raise ValueError('Exact V42 payload required')
 source=Path(__file__).resolve().parents[1]/'client/town_promotion_restore.js'
 with zipfile.ZipFile(a.source) as z:boot=z.read(BOOT)
 if b'town-promotion-adapter-ready' in boot:raise ValueError('Already appended')
 trailer=b'\n;(function(){\n'+source.read_bytes()+b'\nconst writeLog=new NativeFunction(Module.getGlobalExportByName("__android_log_write"),"int",["int","pointer","pointer"]);const tag=Memory.allocUtf8String("SAOMD_TOWN_PROMO");const report=(event,data={})=>writeLog(4,tag,Memory.allocUtf8String(JSON.stringify({event,...data})));try{installTownPromotionRestore(Process.getModuleByName("libcocos2dcpp.so"),globalThis,report,undefined,{traceShop:true,restoreDiamondShop:true});}catch(_){report("town-promotion-adapter-rejected");}\n})();\n'
 sha=repack(a.source,a.output,{BOOT:boot+trailer})
 report={'sourceSha256':actual,'candidateSha256':sha,'changedMembers':[BOOT],'v42BootPreservedAsExactPrefix':True,'nativeRendererMultiplayerAndExistingDexPreserved':True,'sourceSha256Adapter':hashlib.sha256(source.read_bytes()).hexdigest()}
 a.output.with_suffix('.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2))
if __name__=='__main__':main()
