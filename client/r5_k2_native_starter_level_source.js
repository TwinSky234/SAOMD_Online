/* R5 K2 experimental SOURCE ONLY: genuine singleton starter native Level1.
 *
 * Bundle order: original v0.5a snapshot validator (export removed),
 * original-v0.5a same-thread verifier bridge, EXACT installed working K1
 * source, pure r5_k2_verified_starter_gate (export removed), THIS add-on.
 *
 * The ONLY authorised Level is returned by original validated current profile:
 * one original master 11001, rarity1, backend Level1, Party Slot1=Kirito.
 * If the original verifier isn't ready, keep actual K1 native Level70.
 * No raw char+0x70 mutation; call/preserve original native level writer RVA
 * 0xC6F510, which invokes protected writer 0xB383D8 then original gameplay
 * recalculation 0xC6F044 and 0xC6F1C0. No binary patch, Scout or HTTP.
 *
 * K2 is UNINSTALLED until separate source review/build/preflight/approval.
 */
'use strict';
globalThis.SAOMDR5K2StarterLevel=(()=>{
 const B=globalThis.SAOMDR5OriginalVerifierBridge;
 const TAG=Memory.allocUtf8String('SAOMD_R5K2');
 const RV=Object.freeze({
   originalConstructorSetterCall:0x012be1f8,
   originalConstructorSetterReturn:0x012be1fc,
   originalProtectedSetter:0x00c6f510,
   originalProtectedWriter:0x00b383d8,
   originalLevelRecompute:0x00c6f044,
   originalLevelFinalize:0x00c6f1c0,
   originalLevelReader:0x00b2d224,
   originalMasterReader:0x00b2c9d0,
   originalMemberSelectorGlobalAccessorCaller:0x011ac684,
   originalGlobalAccessor:0x00dda7f0
 });
 const PIN=Object.freeze([
   [0x012be1ec,0x97e6c5d1], // BL max rarity+20
   [0x012be1f0,0x2a0003e1], // MOV W1,W0
   [0x012be1f4,0xaa1903e0], // MOV X0,X25 (genuine constructed character)
   [0x012be1f8,0x97e6c4c6], // BL original protected Level setter
   [0x012be1fc,0xaa1903e0],
   [0x00c6f510,0xa9be4ff4],
   [0x00c6f520,0x9101c260], // ADD X0,X19,#0x70
   [0x00c6f524,0x97fb23ad], // BL protected integer writer
   [0x00c6f52c,0x97fffec6], // BL original Level dependent stat recomputation
   [0x00c6f53c,0x17ffff21], // B original finalisation
   [0x00b383d8,0xa9ba6ffc],
   [0x00b2d224,0xa9be4ff4]
   // IMPORTANT R5 K2.1: Do NOT pin 0xDDA7F0 or 0xDDA7F4 again here.
   // The VERIFIED original K1 bootstrap has ALREADY pinned both original
   // instructions before Interceptor.attach(0xDDA7F0). At this point Frida
   // has legitimately replaced the live entry opcode with an interceptor
   // trampoline. A second raw-word comparison of that location fails,
   // preventing ALL K2 native hooks (actual Android 21:26:31.340).
   // Instead keep K1 attached+guarded and independently guard original
   // untouched direct caller BL 0x11AC684 -> 0xDDA7F0 below.
 ]);
 let active=false,closed=false,modBase=null,moduleWatcher=null,writerHook=null,selectorHook=null;
 let originalLevelRead=null,originalMasterRead=null,originalLevelSet=null,logger=null;
 let nativeConstructorAttempts=0,deferredCount=0,verifiedWrites=0,
     failedReadbacks=0,lastRoute='not-attempted',selectorAlreadyLogged=false;
 let writing=false;
 function log(event,detail={}){
   const allowed={};
   for(const k of ['nativeLevel','originalNativeLevel','verifiedWrites','deferredCount',
                    'constructorAttempts','epoch']){
     if(Number.isSafeInteger(detail[k])&&detail[k]>=0)allowed[k]=detail[k];
   }
   const payload='r5-k2 '+JSON.stringify({event,build:555,
     originalProtectedSetterOnly:true,noMasterCatalogueChange:true,
     backendWritten:false,scoutEnabled:false,
     signedApkBuilt:false,actuallyDeviceVerified:false,...allowed});
   try{
     if(!logger)logger=new NativeFunction(
       Module.getGlobalExportByName('__android_log_write'),
       'int',['int','pointer','pointer']);
     logger(4,TAG,Memory.allocUtf8String(payload));
   }catch(_){console.log('SAOMD_R5K2 '+payload);}
 }
 function freshAuthorised(){
   try{
     if(closed||!B||B.disposed||!B.armed||
        typeof resolveK2SingleStarter!=='function')return null;
     return resolveK2SingleStarter(B.current());
   }catch(_){return null;}
 }
 function stillCurrent(authorised){
   try{
     const now=B.current();
     return !!authorised&&!!now&&!B.disposed&&B.armed&&
       now.epoch===authorised.epoch&&now.snapshot===authorised.snapshot;
   }catch(_){return false;}
 }
 function actualKirito(pointer){
   try{
     return !!pointer&&!pointer.isNull()&&
       pointer.add(0x10).readS32()===1&&
       Number(originalMasterRead(pointer.add(0x18)))===STARTER;
   }catch(_){return false;}
 }
 function pinOriginal(mod){
   if(Process.arch!=='arm64'||Process.pointerSize!==8||
      mod.size!==SIZE)throw Error('K2 unexpected original build555 native image');
   for(const [rva,word] of PIN){
     if((mod.base.add(rva).readU32()>>>0)!==(word>>>0))
       throw Error('K2 original native protected writer opcode mismatch at 0x'+rva.toString(16));
   }
   const bl=[
     [RV.originalConstructorSetterCall,RV.originalProtectedSetter],
     [0x00c6f524,RV.originalProtectedWriter],
     [0x00c6f52c,RV.originalLevelRecompute]
   ];
   for(const [site,target] of bl){
     if(targetOfBl(mod.base.add(site).readU32()>>>0,site)!==target)
       throw Error('K2 original setter/callsite target mismatch at 0x'+site.toString(16));
   }
   if(mod.base.add(RV.originalMemberSelectorGlobalAccessorCaller).readU32()>>>0===0)
     throw Error('K2 original Member Selection caller absent');
   if(targetOfBl(mod.base.add(RV.originalMemberSelectorGlobalAccessorCaller).readU32()>>>0,
      RV.originalMemberSelectorGlobalAccessorCaller)!==RV.originalGlobalAccessor)
     throw Error('K2 original verified Member Selection caller mismatch');
 }
 function readActualLevel(character){
   if(!actualKirito(character))return null;
   try{
     const n=Number(originalLevelRead(character.add(0x70)));
     return Number.isSafeInteger(n)&&n>=1&&n<=1000?n:null;
   }catch(_){return null;}
 }
 function installNative(mod){
   // K1 must already have pinned/attached the native image; never run K2 alone.
   if(!base||!mod.base.equals(base)||closed)throw Error('K2 missing original verified K1 native bootstrap');
   pinOriginal(mod);modBase=mod.base;
   originalMasterRead=new NativeFunction(modBase.add(RV.originalMasterReader),'int',['pointer']);
   originalLevelRead=new NativeFunction(modBase.add(RV.originalLevelReader),'int',['pointer']);
   originalLevelSet=new NativeFunction(modBase.add(RV.originalProtectedSetter),'void',['pointer','int']);
   writerHook=Interceptor.attach(modBase.add(RV.originalProtectedSetter),{
     onEnter(args){
       this.k2Pending=null;
       if(closed||writing||!this.returnAddress.equals(
           modBase.add(RV.originalConstructorSetterReturn)))return;
       nativeConstructorAttempts++;
       // No unsafely guessed source: original K1 already accepted exactly ONE
       // master lookup for genuine Kirito and this is the exact native setter.
       const character=args[0];
       if(current.starter!==1||!actualKirito(character))return;
       const original=args[1].toInt32();
       if(original!==70&&original!==1)return;
       const authorisation=freshAuthorised();
       if(!authorisation||!stillCurrent(authorisation)){
         deferredCount++;
         if(deferredCount===1)log('verified-profile-not-ready-at-original-constructor',{
           originalNativeLevel:original,constructorAttempts:nativeConstructorAttempts,
           deferredCount
         });
         return; // allow the native K1 Level70, never invent a backend value
       }
       this.k2Pending={character,authorisation,original};
       if(original===70){
         args[1]=ptr(authorisation.level);
         log('original-constructor-protected-level-argument-substituted',{
           originalNativeLevel:original,nativeLevel:authorisation.level,epoch:authorisation.epoch
         });
       }
     },
     onLeave(){
       if(!this.k2Pending||closed)return;
       const p=this.k2Pending;
       const level=readActualLevel(p.character);
       if(level===p.authorisation.level&&stillCurrent(p.authorisation)){
         verifiedWrites++;
         lastRoute='original-constructor';
         log('original-constructor-native-level-readback-pass',{
           nativeLevel:level,verifiedWrites,epoch:p.authorisation.epoch
         });
       }else{
         failedReadbacks++;
         log('original-constructor-native-level-unverified');
       }
     }
   });
   // The user ACTUALLY observed original 0x11AC684 in the successful K1
   // one-Kirito Member Selection run. Only this original game UI-site may
   // perform a deferred protected setter on its own native game thread, before
   // the game caller consumes the returned original character vector.
   selectorHook=Interceptor.attach(modBase.add(RV.originalGlobalAccessor),{
     onEnter(){
       this.k2Selector=!closed&&!writing&&
         this.returnAddress.equals(modBase.add(
           RV.originalMemberSelectorGlobalAccessorCaller+4));
     },
     onLeave(header){
       if(!this.k2Selector||closed||writing||!lastComplete||
          lastComplete.exactOriginalSourceShape!==true||
          lastComplete.starter!==1)return;
       const authorisation=freshAuthorised();
       if(!authorisation||!stillCurrent(authorisation)){
         if(!selectorAlreadyLogged){
           selectorAlreadyLogged=true;
           log('verified-profile-not-ready-at-member-selection');
         }
         return;
       }
       try{
         if(header.isNull())return;
         const begin=header.readPointer(),end=header.add(8).readPointer();
         if(begin.isNull()||!end.equals(begin.add(8)))return;
         const character=begin.readPointer();
         if(!actualKirito(character)||!stillCurrent(authorisation))return;
         const before=readActualLevel(character);
         if(before===authorisation.level)return; // already genuine Level1
         if(before!==70)return; // never roll back a legitimately progressed account
         writing=true;
         try{
           // Calls ORIGINAL protected setter, including native stat recalculation.
           // No raw +0x70 memory changes, no outside-thread timer, and no
           // mutation if original account verification is missing/stale.
           if(!stillCurrent(authorisation))return;
           originalLevelSet(character,authorisation.level);
           const after=readActualLevel(character);
           if(after===authorisation.level&&stillCurrent(authorisation)){
             verifiedWrites++;
             lastRoute='original-game-member-selection';
             log('deferred-original-protected-setter-native-level-readback-pass',{
               originalNativeLevel:before,nativeLevel:after,
               verifiedWrites,epoch:authorisation.epoch
             });
           }else{
             failedReadbacks++;
             log('deferred-original-protected-setter-readback-unverified');
           }
         }finally{writing=false;}
       }catch(_){
         failedReadbacks++;
         writing=false;
         log('member-selection-level-sync-unavailable');
       }
     }
   });
   active=true;
   log('k2-native-protected-level-hook-armed');
 }
 function armBridge(){
   if(closed)return;
   try{
     if(!B||typeof B.install!=='function'||
        typeof validateR5Snapshot!=='function'||
        typeof resolveK2SingleStarter!=='function')
       throw Error('missing original verifier/validator module');
     // K2 does NOT issue any new HTTP GET or obtain a credential: capture
     // only the original v0.5a same-thread verifier's completed snapshot.
     B.install(()=>{selectorAlreadyLogged=false;},(event,fields)=>{
       if(event==='validated-original-owned-snapshot')
         log('original-v05a-owned-profile-validated',{
           epoch:B.epoch,verifiedWrites,
           // owned count deliberately omitted to avoid assuming new account
         });
       else if(event==='owned-snapshot-blocked')
         log('original-v05a-owned-profile-unavailable');
       else if(event==='original-v05a-readonly-verifier-bridge-armed')
         log('original-v05a-verifier-bridge-armed');
       else if(event==='original-v05a-bridge-java-class-hooks-unavailable')
         log('original-v05a-bridge-java-class-hooks-unavailable');
     });
   }catch(e){
     const msg=String(e&&e.message||'');
     const reason=msg.includes('Java bridge unavailable')?'java-bridge-not-bundled':
       msg.includes('validator absent')?'source-validator-not-found':
       msg.includes('disposed')?'bridge-already-disposed':
       msg.includes('already armed')?'duplicate-bridge-install':
       'other-bridge-init-unavailable';
     log('original-v05a-bridge-unavailable-'+reason);
   }
 }
 function armNative(){
   if(closed)return;
   try{
     moduleWatcher=Process.attachModuleObserver({
       onAdded(mod){
         if(closed||modBase!==null||mod.name!=='libcocos2dcpp.so')return;
         try{installNative(mod);}
         catch(e){
           // Fixed, allowlisted non-sensitive diagnosis only; never log
           // pointers, Java profile JSON, account IDs, credentials or URLs.
           const msg=String(e&&e.message||'');
           const reason=msg.includes('opcode mismatch')?'pinned-original-opcode':
             msg.includes('callsite target mismatch')?'original-call-target':
             msg.includes('Member Selection caller mismatch')?'member-selector-target':
             msg.includes('missing original verified K1')?'k1-not-yet-attached':
             msg.includes('unexpected original build555')?'original-build-shape':
             'other-native-hook-unavailable';
           log('k2-native-hook-unavailable-'+reason);
           if(writerHook){try{writerHook.detach();}catch(_){} writerHook=null;}
           if(selectorHook){try{selectorHook.detach();}catch(_){} selectorHook=null;}
           active=false;modBase=null;
         }
       }
     });
   }catch(_){log('k2-module-observer-unavailable');}
 }
 function dispose(){
   if(closed)return;
   closed=true;active=false;
   for(const h of [writerHook,selectorHook])if(h)try{h.detach();}catch(_){}
   if(moduleWatcher)try{moduleWatcher.detach();}catch(_){}
   writerHook=selectorHook=moduleWatcher=null;
   try{if(B&&typeof B.dispose==='function')B.dispose();}catch(_){}
   originalMasterRead=originalLevelRead=originalLevelSet=null;
   log('k2-detached');
 }
 function status(){
   return Object.freeze({
     scope:'r5-k2-experimental-protected-genuine-starter-level1',
     nativeHookReady:active&&!closed,
     originalVerifierArmed:!!(B&&B.armed&&!B.disposed),
     currentVerifiedOneKiritoLevel1:!!freshAuthorised(),
     constructorAttempts:nativeConstructorAttempts,
     deferredCount,verifiedWrites,failedReadbacks,lastRoute,
     changedOriginalMasterBin:false,backendWritten:false,
     gameDeviceK2Verified:false,readyForUserApkInstall:false
   });
 }
 return Object.freeze({armBridge,armNative,dispose,status,pinOriginal,
   freshAuthorised});
})();

// Preserve every original K1 source hook/boot rule. Extend, don't replace
// the original init/status/dispose and never combine with the old R5
// per-screen overlay prototype.
{
 const k1Init=rpc.exports.init;
 const k1Status=rpc.exports.status;
 const k1Dispose=rpc.exports.dispose;
 rpc.exports.init=function(stage){
   k1Init(stage);
   // K1 must register its observer before either optional component.
   // Top-level import/evaluation failures still require the isolated M7 loader.
   try{globalThis.SAOMDR5K2StarterLevel.armNative();}catch(_){}
   try{globalThis.SAOMDR5K2StarterLevel.armBridge();}catch(_){}
 };
 rpc.exports.status=function(){
   return {k1:k1Status(),k2:globalThis.SAOMDR5K2StarterLevel.status()};
 };
 rpc.exports.dispose=function(){
   globalThis.SAOMDR5K2StarterLevel.dispose();
   k1Dispose();
 };
}
