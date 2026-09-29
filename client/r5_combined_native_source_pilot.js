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
 const VERSION='r5-combined-source-r5-uninstalled';
 const SIZE=40330480,MAX=4096;
 const RVAS=Object.freeze({receiver:0x11abc4c,returnSite:0x11ac6e0,
   count:0x11aa3ec,master:0xb2c9d0});
 let started=false,base=null,observer=null,levelHooks=null,countHook=null,receiverHook=null;
 let emptyStorage=null,indexBundle=null,countHits=0,receiverHits=0,levelLogs=0;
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
  // The R5 native reader separately checks BOTH original detail Level sites.
  R.guardLevelSites(mod.base);
  const normalize=x=>String(x).toLowerCase()
   .replace(/#(-?(?:0x[0-9a-f]+|\d+))/gi,(_,v)=>'#'+parseInt(v,0))
   .replace(/\s+/g,'');
  for(const [rva,mn,operand] of [
   [0x11aa360,'ldp','x21,x22,[x0]'],
   [0x11aa3e8,'sub','x8,x22,x21'],
   [0x11aa3ec,'asr','x8,x8,#3'],
   [0x11aa3f0,'stur','x8,[x29,#-128]']]){
   const parsed=Instruction.parse(mod.base.add(rva));
   if(parsed.mnemonic!==mn||normalize(parsed.opStr)!==operand)
    throw Error('original count/ASR code signature mismatch');
  }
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
 function currentIndex(){
  const now=B.current();
  if(!now||!indexBundle||indexBundle.epoch!==now.epoch||
     indexBundle.snapshot!==now.snapshot)return null;
  return indexBundle.owner;
 }
 function scanAndIndex(ctx,mod){
  indexBundle=null;
  const now=B.current();
  if(!now||now.snapshot.originalV05aVerifierPassed!==true)return null;
  const begin=ctx.x21,end=ctx.x22;
  // This count site originally uses the full global pointer vector from
  // BL GameApi+0xE0. Do NOT treat native-generated objects as ownership.
  const capture=R.scanPinnedOriginalVector(mod.base,begin,end);
  const owner=R.makeAuthenticatedOwnerIndex(now.snapshot,capture);
  if(owner.globalOriginalCount!==capture.count||owner.count!==now.snapshot.count)
   throw Error('global source and complete backend-owned set disagree');
  const byPointer=new Map();
  for(const row of capture.rows){
   if(byPointer.has(row.pointerKey))throw Error('ambiguous native object pointer');
   byPointer.set(row.pointerKey,row);
  }
  const next={epoch:now.epoch,snapshot:now.snapshot,capture,owner,byPointer};
  indexBundle=next;
  return next;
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
   emptyStorage=emptyVector();
   const levels=R.attachLevelReturnOverlays(mod.base,currentIndex,
    (kind,data)=>{if(levelLogs++<6)log(kind,data);});
   handles.push(...levels.handles);
   const count=Interceptor.attach(mod.base.add(RVAS.count),{
    onEnter(){
     countHits++;
     try{
      const bundle=scanAndIndex(this.context,mod);
      if(!bundle)return; // No data rewrite when original profile absent.
      const begin=this.context.x21,end=this.context.x22;
      if(end.sub(begin).toUInt32()!==bundle.capture.count*8)
       throw Error('native global source count changed');
      // Original SUB X8,X22,X21 has JUST completed. Only scratch X8
      // changes before original ASR #3. NEVER rewrite X21/X22/end/global.
      this.context.x8=ptr(bundle.owner.count*8);
      if(countHits<=12)log('authenticated-original-global-count',{
       ownedCount:bundle.owner.count,globalCount:bundle.capture.count});
     }catch(_){indexBundle=null;if(countHits<=12)log('full-count-projection-blocked');}
    }
   });
   handles.push(count);
   const receiver=Interceptor.attach(mod.base.add(RVAS.receiver),{
    onEnter(args){
     if(!this.returnAddress.equals(mod.base.add(RVAS.returnSite)))return;
     receiverHits++;
     // Fail CLOSED for this scoped receiver. The original caller retains
     // ownership of its own local vector regardless of what x1 passes.
     const supplied=args[1];
     args[1]=emptyStorage.header;
     try{
      const current=B.current(),bundle=indexBundle;
      if(!current||!bundle||current.epoch!==bundle.epoch||
         current.snapshot!==bundle.snapshot)
       throw Error('authenticated same-account snapshot/index not available');
      const selected=selectOriginalEligible(supplied,bundle,mod);
      if(selected.length)args[1]=allocateSelectedVector(this,selected);
      if(receiverHits<=12)log('member-selection-owned-eligible-only',{
       eligibleCount:selected.length,ownedCount:bundle.owner.count});
     }catch(_){if(receiverHits<=12)log('member-selection-empty-fail-closed');}
    },
    onLeave(){this.r5Storage=null;}
   });
   handles.push(receiver);
   [levelHooks,countHook,receiverHook]=[levels,count,receiver];
   base=mod.base;
   log('source-pilot-guards-and-native-hooks-armed');
  }catch(_){
   for(const handle of handles.reverse())try{handle.detach();}catch(__){}
   indexBundle=null;levelHooks=countHook=receiverHook=null;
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
  try{B.install(()=>{indexBundle=null;},log);}catch(_){log('verified-base-bridge-unavailable');return;}
  try{observer=Process.attachModuleObserver({onAdded:attachToModule});}
  catch(_){log('original-native-module-observer-unavailable');}
 }
 function dispose(){
  indexBundle=null;
  for(const handle of [
   ...(levelHooks?levelHooks.handles:[]),countHook,receiverHook,observer
  ])try{if(handle)handle.detach();}catch(_){}
  levelHooks=countHook=receiverHook=observer=null;
  B.dispose();
  log('source-pilot-disposed');
 }
 function releaseGates(){
  return Object.freeze({realOriginalVerifierHooked:B.armed,
    scopedNativeSourceAttached:base!==null,
    completeNativeInventoryScreens:false,
    actualPartyAndFavouriteActionCallbacks:false,
    nativeLevelAcrossAllScenesVerified:false,
    authenticatedScoutHydration:false,
    signedOrInstalled:false,readyForUserApkInstall:false});
 }
 return Object.freeze({init,dispose,releaseGates});
})();
rpc.exports={
 init(stage){globalThis.SAOMDR5CombinedSource.init(stage);},
 dispose(){globalThis.SAOMDR5CombinedSource.dispose();}
};
