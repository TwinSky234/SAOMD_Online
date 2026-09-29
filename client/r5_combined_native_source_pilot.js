/* SAOMD EU 555 / R5 combined NATIVE source pilot.
 * Build after original-v0.5a validator, bridge and pinned native reader.
 * This is NOT a signed APK or Android-verified complete UI implementation.
 * Source supersedes earlier R5 Bridge R1 and R2 Frida pilots: native +0x10 is
 * LOCAL owned ID (Kirito 71); catalogue master ID is readMaster(char+0x18)
 * (Kirito 11001); backend-owned ID is a third unrelated namespace.
 *
 * Uncovered native inventory/Town/screen routes and user-action dispatch
 * remain RELEASE BLOCKERS. Do not install until a later complete R5 release.
 */
'use strict';
globalThis.SAOMDR5CombinedSource=(()=>{
 const R=globalThis.SAOMDR5OriginalNativeReader;
 const B=globalThis.SAOMDR5OriginalVerifierBridge;
 const VERSION='r5-combined-source-r15-original-kirito-stat-source-uninstalled';
 const SIZE=40330480,MAX=4096;
 const RVAS=Object.freeze({receiver:0x11abc4c,returnSite:0x11ac6e0,
   originalDirectCaller:0x11b9db4,directReturnSite:0x11b9db8,
   unprovenOtherDirectCaller:0x11b9ebc,
   globalAccessor:0xdda7f0,master:0xb2c9d0});
 let started=false,base=null,observer=null,levelHooks=null,globalAccessorHook=null,receiverHook=null;
 let emptyStorage=null,indexBundle=null,lastGlobalHeader=null,indexBusy=false;
 let originalMasterGetter=null,identityCheckBusy=false;
 let accessorHits=0,receiverHits=0,directReceiverHits=0,levelLogs=0;
 let originalDirectCallerPinned=false;
 const TAG=Memory.allocUtf8String('SAOMD_R5');
 let androidLog=null;
 function log(event,fields={}){
  // Whitelist only numeric site/count/revision diagnostics.
  const allowed={};
  for(const k of ['ownedCount','eligibleCount','globalCount','formationRevision','siteRva']){
   const x=fields[k];
   if(typeof x==='number'&&Number.isSafeInteger(x))allowed[k]=x;
   else if(k==='siteRva'&&typeof x==='string'&&/^0x[0-9a-f]{1,9}$/i.test(x))
    allowed[k]=x;
  }
  const line='v0.5b-'+VERSION+' '+JSON.stringify({event,build:555,
   backendWritten:false,nativeSaveModified:false,
   globalRosterModified:false,scoutEnabled:false,chargedDrawsEnabled:false,
   actualNativeUiCoverageVerified:false,...allowed});
  try{
   if(!androidLog)androidLog=new NativeFunction(
    Module.getGlobalExportByName('__android_log_write'),'int',['int','pointer','pointer']);
   androidLog(4,TAG,Memory.allocUtf8String(line));
  }catch(_){console.log('SAOMD_R5 '+line);}
 }
 function guardImage(mod){
  if(mod.size!==SIZE)throw Error('unexpected original native module size');
  const words=[
   [0xdda7f0,0x91038000],[0xdda7f4,0xd65f03c0],
   [0x11abc4c,0xa9ba6ffc],[0x11abc8c,0xaa0103f4],
   [0x11abcd4,0xa9402688],[0x11abd00,0xf8797908],
   [0x11abd04,0xb9401116],[0x11abec4,0xd63f0100],
   [0x11abf00,0xd65f03c0],
   [0x11ac6cc,0xf9400268],[0x11ac6d0,0xf943b108],
   [0x11ac6d4,0x910003e1],[0x11ac6d8,0xaa1303e0],
   [0x11ac6dc,0xd63f0100]
  ];
  for(const [rva,word] of words)
   if(mod.base.add(rva).readU32()!==word)
    throw Error('original receiver/caller code signature mismatch');
  // Native size, original accessor and scoped receiver/caller code are pinned.
  // Deliberately DO NOT modify the original count at 0x11AA3EC: its consumer
  // has not been proven to be exclusively a text/display setter.
  R.guardLevelSites(mod.base);
 }
 /**
  * Original R5 receiver manifest lists EXACTLY two original direct BL xrefs:
  * 0x11B9DB4 and 0x11B9EBC. Only the first is proven in the uploaded
  * 1,937-line focused original ELF disassembly to supply x1=SP, a fresh
  * local COPY of GameApi+0xE0 filtered with original 0xFA697C, and to free
  * its copy after synchronous receiver return. The second wrapper has no
  * established x1 lifetime/ownership and MUST NOT be interpreted as an
  * eligible 8-byte pointer-vector without more original source evidence.
  *
  * Pin EVERY machine word of the first direct caller's data lineage at
  * runtime, not just the return address; if R4.4 changed ANY original
  * instruction, never enable this second route. This does NOT assert which
  * game menu owns the caller.
  */
 function pinOriginalDirectCopiedVectorCaller(mod){
  const pinned=[
   [0x11b9d94,0x97f08297], // BL original GameApi+0xE0 getter 0xDDA7F0
   [0x11b9d98,0xaa0003e1], // MOV X1,X0 (original vector HEADER)
   [0x11b9d9c,0x910003e0], // MOV X0,SP (local vector header)
   [0x11b9da0,0x97ebda1b], // BL original 8-byte pointer-copy 0xCB060C
   [0x11b9da4,0x910003e0], // MOV X0,SP
   [0x11b9da8,0x97f7b2f5], // BL original local filter 0xFA697C
   [0x11b9dac,0x910003e1], // MOV X1,SP (independent local vector)
   [0x11b9db0,0xaa1303e0], // MOV X0,X19 (receiver instance)
   [0x11b9db4,0x97ffc7a6]  // BL SAME receiver 0x11ABC4C
  ];
  try{
   for(const [rva,expectedWord] of pinned)
    if(mod.base.add(rva).readU32()!==expectedWord)return false;
   return true;
  }catch(_){return false;}
 }
 function emptyVector(){
  const sentinel=Memory.alloc(8),header=Memory.alloc(24);
  header.writePointer(sentinel);
  header.add(8).writePointer(sentinel);
  header.add(16).writePointer(sentinel);
  return Object.freeze({header,sentinel});
 }
 function allocateSelectedVector(state,selected){
  // Only original game object POINTERS are borrowed, not copied/freed.
  // The temporary vector allocation lives until this receiver invocation
  // returns. Original caller still owns/frees its original local vector.
  const array=Memory.alloc(Math.max(8,selected.length*8));
  for(let i=0;i<selected.length;i++)array.add(i*8).writePointer(selected[i]);
  const header=Memory.alloc(24),end=array.add(selected.length*8);
  header.writePointer(array);header.add(8).writePointer(end);
  header.add(16).writePointer(end);
  state.r5Storage={array,header};
  return header;
 }
 function originalGlobalStillMatches(b){
  if(!b||!b.capture||!Array.isArray(b.capture.rows)||!b.begin||!b.end||
     !b.globalHeader)return false;
  try{
   if(!b.globalHeader.readPointer().equals(b.begin)||
      !b.globalHeader.add(8).readPointer().equals(b.end)||
      b.capture.rows.length>MAX||
      b.end.sub(b.begin).toUInt32()!==b.capture.rows.length*8)return false;
   // A native game may replace/sort pointers IN PLACE with the same original
   // vector header and begin/end. Header equality alone is not an identity
   // guarantee. Compare the entire original pointer span before every use.
   for(let i=0;i<b.capture.rows.length;i++){
    if(!b.begin.add(i*8).readPointer().equals(b.capture.rows[i].pointer))
     return false;
   }
   // A character object's +0x10 local ID or protected +0x18 master value
   // may change IN PLACE while the original pointer and vector stay equal.
   // Revalidate all owned identities before exposing a Level overlay,
   // receiver selection or Party/Favourite native reference.
   if(!originalMasterGetter||!b.owner||!b.owner.byLocalId||
      identityCheckBusy||b.owner.byLocalId.size!==b.owner.count)return false;
   identityCheckBusy=true;
   try{
    for(const [localId,owned] of b.owner.byLocalId){
     if(!owned||!owned.pointer||owned.pointer.isNull()||
        owned.localOwnedId!==localId||
        owned.pointer.add(0x10).readS32()!==localId||
        Number(originalMasterGetter(owned.pointer.add(0x18)))!==owned.masterId)
      return false;
    }
   }finally{identityCheckBusy=false;}
   return true;
  }catch(_){return false;}
 }
 function currentIndex(){
  const now=B.current(),b=indexBundle;
  if(!now||!b||b.epoch!==now.epoch||b.snapshot!==now.snapshot)return null;
  if(!originalGlobalStillMatches(b)){
   indexBundle=null;lastGlobalHeader=null;return null;
  }
  return b.owner;
 }
 function scanAndIndexFromObservedAccessor(header,mod){
  if(indexBusy)return null; // prevent a nested readMaster/getter recursion
  const now=B.current();
  if(!now||now.snapshot.originalV05aVerifierPassed!==true)return null;
  if(!header||header.isNull())throw Error('no original global vector header');
  const begin=header.readPointer(),end=header.add(8).readPointer(),
        capacity=header.add(16).readPointer();
  if(begin.isNull()||end.compare(begin)<=0||capacity.compare(end)<0||
     end.sub(begin).compare(ptr(MAX*8))>0||end.sub(begin).toUInt32()%8)
   throw Error('original global vector header incomplete/unstable');
  const old=indexBundle;
  if(old&&old.epoch===now.epoch&&old.snapshot===now.snapshot&&
     old.globalHeader.equals(header)&&old.begin.equals(begin)&&old.end.equals(end)&&
     originalGlobalStillMatches(old))return old;
  indexBusy=true;indexBundle=null;
  try{
   const capture=R.scanPinnedOriginalVector(mod.base,begin,end);
   if(!header.readPointer().equals(begin)||
      !header.add(8).readPointer().equals(end))
    throw Error('original global vector relocated mid-scan');
   const latest=B.current();
   if(!latest||latest.epoch!==now.epoch||latest.snapshot!==now.snapshot)
    throw Error('account snapshot changed mid-native scan');
   const owner=R.makeAuthenticatedOwnerIndex(latest.snapshot,capture);
   if(owner.globalOriginalCount!==capture.count||owner.count!==latest.snapshot.count)
    throw Error('original native index incomplete');
   const byPointer=new Map();
   for(const row of capture.rows){
    if(byPointer.has(row.pointerKey))throw Error('duplicate original pointer');
    byPointer.set(row.pointerKey,row);
   }
   const next={epoch:latest.epoch,snapshot:latest.snapshot,capture,owner,
     globalHeader:header,begin,end,byPointer};
   indexBundle=next;
   return next;
  }finally{indexBusy=false;}
 }
 /**
  * The integrated model now connects ORIGINAL authenticated Java profile,
  * complete actual native object identities, and the full server-owned
  * Inventory/Party/Favourite/Character Detail representations. This model
  * does not itself enable an unverified original Android scene renderer.
  */
 function readAuthenticatedScenes(){
  try{
   const projection=globalThis.SAOMDR5NativeSceneProjection;
   const frame=B.current(),b=indexBundle,owner=currentIndex();
   if(!projection||!frame||!b||!owner||
      b.epoch!==frame.epoch||b.snapshot!==frame.snapshot||
      owner.count!==frame.snapshot.count)return null;
   const view=projection.buildR5NativeSceneView(frame,b.capture,B.current);
   if(!view||view.ownedInventoryCount!==owner.count||
      view.formationRevision!==frame.snapshot.formationRevision||
      !originalGlobalStillMatches(b))return null;
   return view;
  }catch(_){return null;}
 }
 /**
  * Bind exact original 955-entry character.bin/rarity1 master11001 source
  * stats to the CURRENT verified in-process owned/native row. This internal
  * read-only reference cannot modify native Level70 or calculate gameplay
  * Level1 from unproven interpolation. Do not expose a player credential.
  */
 function readAuthenticatedStarterStatReference(){
  try{
   const provider=globalThis.SAOMDR5OriginalKiritoStats;
   const frame=B.current(),b=indexBundle;
   if(!provider||!frame||!b||
      b.epoch!==frame.epoch||b.snapshot!==frame.snapshot)return null;
   const view=readAuthenticatedScenes();
   if(!view||view.verifiedEpoch!==frame.epoch||
      view.formationRevision!==frame.snapshot.formationRevision)return null;
   const research=provider.prepareOwnedKiritoStatResearch(frame,view);
   const after=B.current();
   if(!research||research.masterId!==11001||
      research.completeNativeLevelHydrationImplemented!==false||
      research.sourceStatBaseValueIsActualPlayableLevel1!==false||
      !after||after.epoch!==frame.epoch||
      after.snapshot!==frame.snapshot||
      !originalGlobalStillMatches(b)||!currentIndex())return null;
   return research;
  }catch(_){return null;}
 }
 function readAuthenticatedCharacterDetail(choice){
  try{
   const originalFrame=B.current(),bundle=indexBundle;
   const view=readAuthenticatedScenes();
   if(!originalFrame||!bundle||!view||
      view.verifiedEpoch!==originalFrame.epoch||
      bundle.epoch!==originalFrame.epoch||
      bundle.snapshot!==originalFrame.snapshot)return null;
   const projection=globalThis.SAOMDR5NativeSceneProjection;
   const detail=projection.resolveR5OwnedCharacterDetail(view,choice);
   // Verify one post-lookup account generation and the same original
   // native roster. A detail model built for account A must never be
   // returned after account B is freshly verified during this call.
   const after=B.current();
   if(!after||after.epoch!==originalFrame.epoch||
      after.snapshot!==originalFrame.snapshot||
      !originalGlobalStillMatches(bundle)||!currentIndex())return null;
   return detail;
  }catch(_){return null;}
 }
 /**
  * Connect EXPLICIT original-native UI selection identities to the SAME
  * v0.5a authenticated snapshot and full original native catalogue scan.
  * Source-only request preview; NO native click hook, Java PUT or credential
  * handling is smuggled into this method.
  */
 function previewNativeFormationIntent(kind,event){
  try{
   const provider=globalThis.SAOMDR5NativeFormationIntent;
   const frame=B.current(),bundle=indexBundle,owner=currentIndex();
   if(!provider||!frame||!bundle||!owner||
      bundle.epoch!==frame.epoch||bundle.snapshot!==frame.snapshot||
      !readAuthenticatedScenes())return null;
   const getter=()=>B.current();
   const plan=kind==='party'?
     provider.planR5NativePartyConfirmation(frame,bundle.capture,event,getter):
     kind==='favourite'?
     provider.planR5NativeFavouriteConfirmation(frame,bundle.capture,event,getter):null;
   // Take ONE post-translation original verifier snapshot; do not compare
   // three different reads during an overlapping account refresh.
   const after=B.current();
   if(!plan||!after||after.epoch!==frame.epoch||
      after.snapshot!==frame.snapshot||
      !originalGlobalStillMatches(bundle))return null;
   return plan;
  }catch(_){return null;}
 }
 function previewNativePartyConfirmation(event){
  return previewNativeFormationIntent('party',event);
 }
 function previewNativeFavouriteConfirmation(event){
  return previewNativeFormationIntent('favourite',event);
 }
  /**
  * Build in-process Party/Favourite native references from the CURRENT
  * authenticated server snapshot. Native UI button hooks are NOT installed.
  * Kirito's default slot1 is never hardcoded; subsequent user-selected
  * legitimately owned leaders/favourites are resolved by master ID.
  */
 function resolveReadOnlyFormation(){
  try{
   const now=B.current(),bundle=indexBundle,owner=currentIndex();
   if(!now||!bundle||!owner||!base||now.epoch!==bundle.epoch||
      now.snapshot!==bundle.snapshot)return null;
   const snapshot=now.snapshot;
   const scene=readAuthenticatedScenes();
   if(!scene||scene.formationRevision!==snapshot.formationRevision||
      scene.ownedInventoryCount!==owner.count)return null;
   if(!Array.isArray(snapshot.party)||snapshot.party.length<1||
      snapshot.party.length>3||!Array.isArray(snapshot.entries)||
      snapshot.entries.length!==owner.count)return null;
   const byMaster=new Map();
   for(const entry of owner.byLocalId.values()){
    if(byMaster.has(entry.masterId))return null;
    byMaster.set(entry.masterId,entry);
   }
   if(byMaster.size!==owner.count)return null;
   const getter=new NativeFunction(base.add(RVAS.master),'uint',['pointer']);
   const validate=entry=>{
    if(!entry||!entry.pointer||entry.pointer.isNull()||
       entry.pointer.add(0x10).readS32()!==entry.localOwnedId||
       Number(getter(entry.pointer.add(0x18)))!==entry.masterId)
     throw Error('formation native pointer/model identity changed');
    return Object.freeze({masterId:entry.masterId,
      localOwnedId:entry.localOwnedId,originalPointer:entry.pointer,
      serverCharacterLevel:entry.authoritativeLevel});
   };
   const slots=new Set(),masters=new Set(),party=[];
   for(const row of snapshot.party){
    if(!row||!Number.isSafeInteger(row.slot)||row.slot<1||row.slot>3||
       slots.has(row.slot)||masters.has(row.masterId))return null;
    const owned=byMaster.get(row.masterId);
    if(!owned)return null; // a Party member must be owned by THIS account.
    slots.add(row.slot);masters.add(row.masterId);
    party.push(Object.freeze({slot:row.slot,...validate(owned)}));
   }
   if(!slots.has(1))return null;
   const favId=snapshot.favoriteMasterId;
   const favorite=favId===null?null:validate(byMaster.get(favId));
   const after=B.current();
   if(!after||after.epoch!==now.epoch||after.snapshot!==now.snapshot||
      !originalGlobalStillMatches(bundle))return null;
   return Object.freeze({scope:'r5-authenticated-original-formation-refs',
    formationRevision:snapshot.formationRevision,
    ownedInventoryCount:owner.count,
    party:Object.freeze(party.sort((a,b)=>a.slot-b.slot)),
    favorite,localNativeSaveWritten:false,backendWritten:false,
    nativeTownOrPartyHookInstalled:false});
  }catch(_){return null;}
 }
 function selectOriginalEligible(header,bundle,mod){
  if(!header||header.isNull())throw Error('member local vector header absent');
  const begin=header.readPointer(),end=header.add(8).readPointer(),
    capacity=header.add(16).readPointer();
  if(begin.isNull()||end.compare(begin)<0||capacity.compare(end)<0||
     end.sub(begin).compare(ptr(MAX*8))>0)
   throw Error('member local vector out of bounds');
  const byteCount=end.sub(begin).toUInt32();
  if(byteCount%8)throw Error('member local vector misaligned');
  const originalMaster=new NativeFunction(mod.base.add(RVAS.master),'uint',['pointer']);
  const keys=new Set(),selected=[];
  for(let i=0;i<byteCount;i+=8){
   const object=begin.add(i).readPointer(),key=object.toString();
   if(object.isNull()||keys.has(key))throw Error('null/duplicate eligible native pointer');
   keys.add(key);
   const original=bundle.byPointer.get(key);
   if(!original||!original.pointer.equals(object))
    throw Error('eligible pointer missing from original full global scan');
   // Validate both namespaces against ORIGINAL native object again:
   const localId=object.add(0x10).readS32();
   const masterId=Number(originalMaster(object.add(0x18)));
   if(localId!==original.localOwnedId||masterId!==original.masterCharacterId)
    throw Error('eligible source changed since authenticated full scan');
   const backendOwned=bundle.owner.byLocalId.get(localId);
   if(!backendOwned)continue; // Unowned native DummyDriver card never selected.
   if(backendOwned.masterId!==masterId||!backendOwned.pointer.equals(object))
    throw Error('authenticated identity mapping changed');
   selected.push(object); // Preserve original eligible-filter/sort ordering.
  }
  return selected; // Can legitimately be [] when starter is already in Party.
 }
 function attachToModule(mod){
  if(base||mod.name!=='libcocos2dcpp.so')return;
  try{guardImage(mod);}catch(_){log('pinned-native-release-guard-failed');return;}
  let handles=[];
  try{
   // Native source check is read-only; never infer master from local +0x10.
   originalMasterGetter=new NativeFunction(
    mod.base.add(RVAS.master),'uint',['pointer']);
   emptyStorage=emptyVector();
   // Independent optional original direct-caller signature: no native hook
   // is attached here; only the already-scoped common receiver is reused.
   originalDirectCallerPinned=pinOriginalDirectCopiedVectorCaller(mod);
   const levels=R.attachLevelReturnOverlays(mod.base,currentIndex,
    (kind,data)=>{if(levelLogs++<6)log(kind,data);});
   handles.push(...levels.handles);
   // The exact original getter returns x0 = GameApi +0xE0. Observe its
   // RETURN, not a possibly unrelated later count calculation. This call
   // is read-only; never mutate its retval or any global pointer.
   const getter=Interceptor.attach(mod.base.add(RVAS.globalAccessor),{
    onEnter(args){this.r5ExpectedHeader=args[0].add(0xe0);},
    onLeave(retval){
     accessorHits++;
     try{
      if(!retval.equals(this.r5ExpectedHeader))
       throw Error('unexpected original GameApi vector header');
      lastGlobalHeader=retval;
      const b=scanAndIndexFromObservedAccessor(retval,mod);
      if(b&&accessorHits<=8)log('authenticated-global-pointer-index-ready',{
       ownedCount:b.owner.count,globalCount:b.capture.count});
     }catch(_){
      indexBundle=null;lastGlobalHeader=null;
      if(accessorHits<=8)log('original-global-accessor-index-unavailable');
     }
    }
   });
   handles.push(getter);
   const receiver=Interceptor.attach(mod.base.add(RVAS.receiver),{
    onEnter(args){
     const originalVirtual=this.returnAddress.equals(
       mod.base.add(RVAS.returnSite));
     const originalDirect=originalDirectCallerPinned&&
       this.returnAddress.equals(mod.base.add(RVAS.directReturnSite));
     if(!originalVirtual&&!originalDirect)return;
     receiverHits++;
     if(originalDirect)directReceiverHits++;
     // Fail CLOSED for either PROVEN local-copy caller. They separately
     // retain ownership of their original stack-local vector and free it
     // only AFTER 0x11ABC4C returns; game objects are only borrowed.
     const supplied=args[1];
     args[1]=emptyStorage.header;
     try{
      const current=B.current();
      // Member Selection must not depend on the unrelated 0x11AA3EC count
      // instruction running first. The original accessor is observed directly.
      let bundle=indexBundle;
      if(current&&(!bundle||bundle.epoch!==current.epoch||
          bundle.snapshot!==current.snapshot)&&lastGlobalHeader)
       bundle=scanAndIndexFromObservedAccessor(lastGlobalHeader,mod);
      if(!current||!bundle||current.epoch!==bundle.epoch||
         current.snapshot!==bundle.snapshot||!currentIndex())
       throw Error('authenticated same-account snapshot/index not available');
      const selected=selectOriginalEligible(supplied,bundle,mod);
      // The original profile can be reverified by another thread while the
      // list is scanned; never publish the old player's pointers afterward.
      const after=B.current();
      if(!after||after.epoch!==current.epoch||after.snapshot!==current.snapshot||
         !originalGlobalStillMatches(bundle))
       throw Error('owner epoch or original native source changed during selection');
      if(selected.length)args[1]=allocateSelectedVector(this,selected);
      if(receiverHits<=12)log('original-receiver-owned-local-copy-only',{
       eligibleCount:selected.length,ownedCount:bundle.owner.count,
       siteRva:originalDirect?'0x11b9db4':'0x11ac6dc'});
     }catch(_){
      if(receiverHits<=12)log('original-receiver-empty-fail-closed',{
       siteRva:originalDirect?'0x11b9db4':'0x11ac6dc'});
     }
    },
    onLeave(){this.r5Storage=null;}
   });
   handles.push(receiver);
   [levelHooks,globalAccessorHook,receiverHook]=[levels,getter,receiver];
   base=mod.base;
   log('source-pilot-guards-and-native-hooks-armed');
  }catch(_){
   for(const handle of handles.reverse())try{handle.detach();}catch(__){}
   indexBundle=null;lastGlobalHeader=null;originalMasterGetter=null;
   originalDirectCallerPinned=false;
   levelHooks=globalAccessorHook=receiverHook=null;
   log('source-pilot-atomic-hook-install-rejected');
  }
 }
 function init(stage){
  if(started)throw Error('R5 source pilot already initialized');
  started=true;
  log('source-pilot-init');
  if(Process.arch!=='arm64'||Process.pointerSize!==8){
   log('unsupported-original-native-architecture');return;
  }
  try{B.install(()=>{indexBundle=null;lastGlobalHeader=null;},log);}catch(_){log('verified-base-bridge-unavailable');return;}
  try{observer=Process.attachModuleObserver({onAdded:attachToModule});}
  catch(_){log('original-native-module-observer-unavailable');}
 }
 function dispose(){
  // Detach the native hooks once. Never leave base pointing at stale unloaded
  // code or report a previously detached native receiver as still active.
  // Java wrappers are process-lifetime, but the bridge's disposed guard
  // permanently disables snapshot publication and passes through original.
  indexBundle=null;lastGlobalHeader=null;originalMasterGetter=null;
  for(const handle of [
   ...(levelHooks?levelHooks.handles:[]),globalAccessorHook,receiverHook,observer
  ])try{if(handle)handle.detach();}catch(_){}
  levelHooks=globalAccessorHook=receiverHook=observer=null;
  base=null;emptyStorage=null;indexBusy=false;identityCheckBusy=false;
  originalDirectCallerPinned=false;
  B.dispose();
  log('source-pilot-disposed');
 }
 function releaseGates(){
  return Object.freeze({realOriginalVerifierHooked:B.armed,
    scopedNativeSourceAttached:base!==null,
    originalSecondDirectReceiverCallerPinned:base!==null&&originalDirectCallerPinned,
    originalSecondDirectReceiverHits:directReceiverHits,
    unprovenOtherDirectCallerIntercepted:false,
    originalGlobalAccessorObserved:accessorHits>0,
    originalOwnedPointerIndexReady:currentIndex()!==null,
    readOnlyFormationPointerMappingReady:resolveReadOnlyFormation()!==null,
    authenticatedNativeSceneModelReady:readAuthenticatedScenes()!==null,
    originalKiritoStatSourceConnected:!!globalThis.SAOMDR5OriginalKiritoStats,
    actualPlayableNativeLevel1StatFormulaVerified:false,
    nativePartyFavouriteConfirmationPlannerConnected:
     !!globalThis.SAOMDR5NativeFormationIntent,
    actualCharacterDetailNativeViewHookInstalled:false,
    nativeTownOrPartyDisplayHookInstalled:false,
    unverifiedNativeCountMutationDisabled:true,
    authenticatedInventoryCountRenderingComplete:false,
    completeNativeInventoryScreens:false,
    actualPartyAndFavouriteActionCallbacks:false,
    nativeLevelAcrossAllScenesVerified:false,
    authenticatedScoutHydration:false,
    signedOrInstalled:false,readyForUserApkInstall:false});
 }
 return Object.freeze({init,dispose,releaseGates,
  // Callable ONLY within the same injected process; not exposed through rpc.
  readAuthenticatedScenes,readAuthenticatedCharacterDetail,
  readAuthenticatedStarterStatReference,resolveReadOnlyFormation,
  previewNativePartyConfirmation,previewNativeFavouriteConfirmation});
})();
rpc.exports={
 init(stage){globalThis.SAOMDR5CombinedSource.init(stage);},
 dispose(){globalThis.SAOMDR5CombinedSource.dispose();}
};
