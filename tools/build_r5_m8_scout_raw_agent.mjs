/* R5 M8 build-only deterministic raw Gadget SCRIPT for ONE initial upgrade.
 *
 * Pinned proven K1 prefix remains BYTE-IDENTICAL. The additive owned-native
 * factory, ORIGINAL v0.5a verifier hook and restricted Java Scout gateway
 * coexist inside one raw Frida .js (NEVER a compiled Frida VFS .mjs entry).
 * Native Scout entry/footer callbacks arm immediately after the pinned native
 * owner hook, BEFORE the optional owned Java verifier bridge. Gateway/network
 * readiness remains separate; no HTTPS/draw runs until the verified class is
 * available. A Java verifier failure must not leave the Town Scout padlocked.
 *
 * Default Scout metadata, prices, weights and activation are obtained LIVE
 * from Supabase; no future APK rebuild for those data updates. This module
 * signs/installs NO APK and contains NO player credential or live charges.
 */
import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';
import crypto from 'node:crypto';
import {fileURLToPath} from 'node:url';
import {assembleOwnedRawSource,K1_SHA} from './build_r5_owned_raw_agent.mjs';
const ROOT=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
const read=p=>fs.readFileSync(path.join(ROOT,p),'utf8');
const sha=s=>crypto.createHash('sha256').update(s).digest('hex');

export function assembleM8ScoutRawSource(javaIife){
 const base=assembleOwnedRawSource(javaIife);
 const registry=JSON.parse(read('client/client555_roster.json'));
 if(registry.build!==555||!Array.isArray(registry.masters)||
    registry.masters.length<900||new Set(registry.masters).size!==registry.masters.length||
    registry.masters[0]!==11001)
  throw Error('Pinned original complete build555 native master registry unavailable');
 const contract=read('client/r5_scout_in_game_gateway_contract.mjs')
  .replaceAll('export function ','function ');
 const delivery=read('client/r5_registered_scout_delivery.mjs')
  .replaceAll('export function ','function ');
 if(!contract.includes('function validateInGameScoutPreview(')||
    !contract.includes('function reconcileInGameScoutDraw(')||
    !delivery.includes('function prepareR5ScoutNativeDelivery(')||
    !read('client/r5_boot_authenticated_owned_provider.js').includes(
      'SAOMDR5BootOwnedProfileProvider'))
  throw Error('Required registered Scout gateway/native/boot contract exports drifted');
 const addon=[
  read('client/r5_compact_native_registry.js'),
  read('client/r5_boot_authenticated_owned_provider.js'),
  read('client/r5_compact_formation_bridge.js'),
  read('client/r5_party_local_id_trace.js'),
  contract,delivery,
  'globalThis.SAOMDR5OriginalMasterIds=Object.freeze('+JSON.stringify(registry.masters)+');',
  read('client/native_lottery.js'),
  read('client/native_scout_result.js'),
  read('client/scout_art_fix.js'),
  // Reuse the previously device-verified native Scout artwork resolver for
  // the permanent Dream Stage default banner. Only ID 555001 is populated by
  // the standalone build; historical preview entries remain dormant until M10.
  "globalThis.SAOMDDreamStageImage='/sdcard/Android/data/com.bandainamcoent.saomdeu/files/personal-scout/dream_stage_default.jpg';",
  read('client/historical_banner_preview.js'),
  read('client/r5_scout_android_transport_source.js'),
  read('client/r5_registered_scout_live.js'),
  read('client/scout_preview.js'),
  `globalThis.SAOMDM8ScoutInstaller=(()=>{
   let armed=false,nativeArmed=false,gatewayReady=false,scheduled=false,disposed=false,preview=null;
   const event=(value)=>{
    const payload=JSON.stringify({event:value});
    try{
     const logger=new NativeFunction(Module.getGlobalExportByName('__android_log_write'),
      'int',['int','pointer','pointer']);
     logger(4,Memory.allocUtf8String('SAOMD_M8_SCOUT'),Memory.allocUtf8String(payload));
    }catch(_){try{console.log('SAOMD_M8_SCOUT '+payload);}catch(_){}}
   };
   globalThis.SAOMDM8ScoutEvent=event;
   globalThis.SAOMDM8ScoutGatewayReady=()=>{
    if(disposed||!nativeArmed||gatewayReady)return;
    gatewayReady=true;armed=true;
    event('scout-gateway-ready-on-menu-open');
    event('original-scout-default-list-installed-server-charged-switch');
   };
   function arm(){
    if(scheduled||disposed)return;
    scheduled=true;
    // Town's footer setters run during scene construction. Attach the proven
    // native hooks now, as the working host bridge did, without waiting for
    // Java.perform's application class-loader callback. Network/draw calls
    // retain the transport's independent authentication/readback checks.
    try{
     if(globalThis.SAOMDR5CompactFormationBridge)
      globalThis.SAOMDR5CompactFormationBridge.arm();
     if(globalThis.SAOMDR5PartyLocalIdTrace)
      globalThis.SAOMDR5PartyLocalIdTrace.arm();
     preview=globalThis.SAOMDScoutPreview.install(base);
     nativeArmed=true;
     event('scout-native-hooks-installed-before-java-wait');
     // R4.4 primes a read-only Java-side preview cache while the app's main
     // thread is already JVM-attached. The Scout GL callback later performs
     // only a fast direct-JNI cached read; no HTTPS runs on that callback.
     try{
      if(globalThis.SAOMDR5ScoutTransport&&
         typeof globalThis.SAOMDR5ScoutTransport.primeReadOnlyCache==='function')
       globalThis.SAOMDR5ScoutTransport.primeReadOnlyCache();
     }catch(_){event('scout-r44-cache-prime-call-failed');}
    }catch(_){
     event('scout-native-hooks-unavailable-k1-retained');
     return;
    }
    event('scout-java-arm-scheduled');
    // Java callback is separate from K1/native addon. Missing gateway must
    // NOT allow legacy offline ownership or corrupt the working K1 Town.
    try{
     Java.perform(()=>{
      if(disposed)return;
      event('scout-java-callback-entered');
      try{
       Java.use('org.cocos2dx.lib.SaomdStandaloneScoutGateway');
       armed=true;
       event('scout-gateway-class-found');
       // R4 does not call GatewayReady merely because the Java class exists.
       // Readiness means an authenticated live catalogue/profile has actually
       // returned and replaced the safe local Scout shell on original GL.
      }catch(_){
       armed=false;
       gatewayReady=false;
       event('scout-gateway-absent-or-native-hooks-unavailable-k1-retained');
      }
     });
    }catch(_){
     event('scout-java-startup-probe-deferred-to-menu-open');
    }
   }
   function dispose(){
    disposed=true;armed=false;nativeArmed=false;gatewayReady=false;
    if(preview)try{preview.dispose();}catch(_){}
    if(globalThis.SAOMDR5PartyLocalIdTrace)
     try{globalThis.SAOMDR5PartyLocalIdTrace.dispose();}catch(_){}
    if(globalThis.SAOMDR5CompactFormationBridge)
     try{globalThis.SAOMDR5CompactFormationBridge.dispose();}catch(_){}
    preview=null;
   }
   return Object.freeze({arm,dispose,
    status(){return {source:'one-time-extra-dex-with-live-catalogue',
      armed,nativeArmed,gatewayReady,scheduled,disposed,chargedScoutServerControlled:true,
      offline952Imported:false,gameplayAndroidVerified:false};}});
  })();`
 ].join('\n');
 new vm.Script(addon);
 // The existing owned RAW builder contains exactly one guarded direct eval of
 // verified Java+native additions. Extend that ONE sandboxed additive part,
 // never modify the original K1 byte prefix or add VFS entry file ambiguity.
 const pattern=/eval\(("(?:[^"\\]|\\.)*")\);/g;
 const matches=[...base.source.matchAll(pattern)];
 if(matches.length!==1)throw Error('R5 original optional evaluated script shape drift');
 const old=JSON.parse(matches[0][1]);
 if(!old.includes('SAOMDR5OwnedNativeHydrator'))
  throw Error('Pinned owner injection missing from raw startup');
 const updated=old+'\n'+addon;
 new vm.Script(updated);
 let source=base.source.replace(matches[0][0],()=> 'eval('+JSON.stringify(updated)+');');
 const anchor=`   report('owned-native-arm-returned');
   report('owned-java-bridge-arm-enter');
   addon.armBridge();
   optionalState='evaluated';
   report('owned-optional-evaluation-completed');`;
 if(!source.includes(anchor))throw Error('R5 owned bootstrap hook order changed');
 source=source.replace(anchor,`   report('owned-native-arm-returned');
   // The Town footer is constructed before the optional original-v0.5a Java
   // verifier is guaranteed to be hookable. Arm the proven native Scout entry
   // hooks FIRST. The Scout installer's own Java callback still gates gateway
   // authentication/network/draw readiness separately.
   try{
    if(globalThis.SAOMDM8ScoutInstaller)globalThis.SAOMDM8ScoutInstaller.arm();
   }catch(_){report('scout-bootstrap-disabled-k1-retained');}
   report('owned-java-bridge-arm-enter');
   try{
    addon.armBridge();
    optionalState='evaluated';
    report('owned-optional-evaluation-completed');
   }catch(_){
    // BlueStacks ARM64 can have a valid direct-JNI Java gateway while Frida's
    // Java bridge is unavailable. Keep the pinned native hydrator armed for
    // verified pending Scout recovery instead of disposing it.
    optionalState='native-recovery-retained';
    report('owned-java-bridge-unavailable-native-recovery-retained');
   }`);
 const status=`  k1:original.status(),owned:addon?addon.status():null,`;
 if(!source.includes(status))throw Error('R5 original loader status signature drift');
 source=source.replace(status,`  k1:original.status(),owned:addon?addon.status():null,
  scout:globalThis.SAOMDM8ScoutInstaller?
   globalThis.SAOMDM8ScoutInstaller.status():null,`);
 const dispose=`  try{if(addon)addon.dispose();}finally{original.dispose();}`;
 if(!source.includes(dispose))throw Error('R5 original guarded disposal signature drift');
 source=source.replace(dispose,`  try{
    if(globalThis.SAOMDM8ScoutInstaller)
     globalThis.SAOMDM8ScoutInstaller.dispose();
   }finally{try{if(addon)addon.dispose();}finally{original.dispose();}}`);
 try{new vm.Script(source,{filename:'m8-gadget-raw.js'});}
 catch(e){throw Error('M8 final source syntax: '+e.name+': '+e.message);}
 const k1=read('client/r5_kirito_only_dummy_bootstrap_pilot.js');
 if(sha(k1)!==K1_SHA||!source.startsWith(k1)||
    source.includes('merge-local')||source.includes('scout-live-reply-')||
    source.includes('frida-compiled-vfs-entry.mjs')||
    !source.includes('SAOMDM8ScoutInstaller')||
    !source.includes('SAOMDR5CompactNativeRegistry')||
    !source.includes('SAOMDR5CompactFormationBridge')||
    !source.includes('SAOMDR5BootOwnedProfileProvider'))
  throw Error('K1/owned-boot prefix or standalone registered Scout isolation violated');
 return Object.freeze({source,sha256:sha(source),
  originalK1PrefixSHA256:K1_SHA,defaultClientBannerId:555001,
  originalMasterCount:registry.masters.length,
  scriptType:'raw-standalone-frida-17-js',
  newGatewayDexRequired:true,serverBannerUpdatesDoNotRequireNewApk:true,
  doesNotInstallOrSign:true,androidGameplayVerified:false});
}
if(process.argv[1]&&path.resolve(process.argv[1])===fileURLToPath(import.meta.url)){
 const [java,out,...rest]=process.argv.slice(2);
 if(!java||!out||rest.length||!out.endsWith('.js'))
  throw Error('Usage: node tools/build_r5_m8_scout_raw_agent.mjs <reviewed-java-iife.js> <NEW-raw-agent.js>');
 const result=assembleM8ScoutRawSource(fs.readFileSync(java,'utf8'));
 fs.writeFileSync(out,result.source,{flag:'wx'});
 console.log(JSON.stringify({...result,source:undefined},null,2));
}
