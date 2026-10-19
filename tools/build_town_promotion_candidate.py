"""Append Town promotion restoration to the exact installed V42 split only."""
import argparse,hashlib,json,zipfile
from pathlib import Path
from build_multiplayer_identity_probe import repack
BOOT='lib/arm64-v8a/libsaomd_boot.js.so'
PIN='86f36cd52e7c2e8808f08e03ff8f7f9c6e2c097bc6c3993e7dcf651c65393e57'
UNSIGNED_PIN='70439bc5d57e6e89c311a18bae279d811fd5ec37d532a4caf0d38bf44bd68b8a'
def main():
 p=argparse.ArgumentParser();p.add_argument('--source',type=Path,required=True);p.add_argument('--output',type=Path,required=True);p.add_argument('--diamond-entry',action='store_true');p.add_argument('--free-shop',action='store_true');a=p.parse_args()
 if a.free_shop and not a.diamond_entry:p.error('--free-shop requires --diamond-entry')
 actual=hashlib.sha256(a.source.read_bytes()).hexdigest()
 if actual not in (PIN,UNSIGNED_PIN):raise ValueError('Exact V42 payload required')
 source=Path(__file__).resolve().parents[1]/'client/town_promotion_restore.js'
 with zipfile.ZipFile(a.source) as z:
  boot=z.read(BOOT)
  native=z.read('lib/arm64-v8a/libcocos2dcpp.so')
 extra={}
 if b'town-promotion-adapter-ready' in boot:raise ValueError('Already appended')
 trailer=b'\n;(function(){\n'+source.read_bytes()+b'\nconst writeLog=new NativeFunction(Module.getGlobalExportByName("__android_log_write"),"int",["int","pointer","pointer"]);const tag=Memory.allocUtf8String("SAOMD_TOWN_PROMO");const report=(event,data={})=>writeLog(4,tag,Memory.allocUtf8String(JSON.stringify({event,...data})));try{installTownPromotionRestore(Process.getModuleByName("libcocos2dcpp.so"),globalThis,report,undefined,{traceShop:true});}catch(_){report("town-promotion-adapter-rejected");}\n})();\n'
 if a.diamond_entry:
  from verify_diamond_shop_route import patch_native_route
  patched=patch_native_route(native)
  if a.free_shop:
   import struct
   if struct.unpack_from('<I',patched,0x122edb8)[0]!=0xd63f0100:raise ValueError('Original billing query mismatch')
   patched=patched[:0x122edb8]+struct.pack('<I',0xd503201f)+patched[0x122edbc:]
  extra['lib/arm64-v8a/libcocos2dcpp.so']=patched
  shop=source.with_name('diamond_shop_entry.js').read_bytes()
  trailer+=b'\n;(function(){\n'+shop+b'\nconst fn=new NativeFunction(Module.getGlobalExportByName("__android_log_write"),"int",["int","pointer","pointer"]);const tag=Memory.allocUtf8String("SAOMD_TOWN_PROMO");const report=(event,data={})=>fn(4,tag,Memory.allocUtf8String(JSON.stringify({event,...data})));try{verifyOriginalDiamondShopEntry(Process.getModuleByName("libcocos2dcpp.so"),globalThis,report);}catch(error){report("diamond-shop-route-rejected",{reason:String(error.message).slice(0,100)});}\n})();\n'
 if a.free_shop:
  adapter=source.with_name('free_diamond_shop.js').read_bytes()
  trailer+=b'\n;(function(){\n'+adapter+b'\nconst fn=new NativeFunction(Module.getGlobalExportByName("__android_log_write"),"int",["int","pointer","pointer"]);const tag=Memory.allocUtf8String("SAOMD_TOWN_PROMO");const report=(event,data={})=>fn(4,tag,Memory.allocUtf8String(JSON.stringify({event,...data})));try{globalThis.SAOMDFreeShopAdapter=installFreeDiamondShop(Process.getModuleByName("libcocos2dcpp.so"),globalThis,report);}catch(error){report("free-shop-adapter-rejected",{reason:String(error.message).slice(0,100)});}\n})();\n'
 extra[BOOT]=boot+trailer
 sha=repack(a.source,a.output,extra)
 report={'sourceSha256':actual,'candidateSha256':sha,'changedMembers':list(extra),'v42BootPreservedAsExactPrefix':True,'rendererMultiplayerAndExistingDexPreserved':True,'nativeGameFilePreserved':not a.diamond_entry,'sourceSha256Adapter':hashlib.sha256(source.read_bytes()).hexdigest()}
 if a.diamond_entry:
  report['diamondEntrySourceSha256']=hashlib.sha256(shop).hexdigest()
  report['nativeGameSha256']=hashlib.sha256(patched).hexdigest()
  report['nativeChangedRange']={'offset':0xb23908,'length':20,'packagedBeforeLoading':True}
 if a.free_shop:
  report['freeShopSourceSha256']=hashlib.sha256(adapter).hexdigest()
  report['originalBillingQuerySkippedAt']=0x122edb8
 a.output.with_suffix('.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2))
if __name__=='__main__':main()
