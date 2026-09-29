/* R5 original ARM64 native identity/Level1 display SOURCE ONLY, NOT installed.
 * ABI provenance from the existing client/native_player_state.js (build555):
 *   native localOwnedId = object +0x10 (S32)
 *   catalogue masterId  = readMaster(object +0x18), RVA 0xB2C9D0
 *   local generatedLevel = readLevel(object +0x70), RVA 0xB2D224
 * DO NOT use localOwnedId as catalogue/master ID. Backend-owned ID separate.
 * Source must be concatenated into a later pinned Frida bundle (not run alone).
 */
'use strict';
globalThis.SAOMDR5OriginalNativeReader=(()=>{
 const MASTER_RVA=0x00b2c9d0;
 const MAX=4096;
 const LEVEL_SITES=Object.freeze([
  Object.freeze({siteRva:0x011aed34,characterRegister:'x22',
   guard:Object.freeze([[0x011aed2c,0x9101c2c0],[0x011aed30,0x97e5f93d],
    [0x011aed34,0x2a0003e1],[0x011aed38,0x2a1f03e2],
    [0x011aed3c,0xaa1303e0],[0x011aed40,0x97f9c7d1]])}),
  Object.freeze({siteRva:0x011af8d8,characterRegister:'x25',
   guard:Object.freeze([[0x011af8d0,0x9101c320],[0x011af8d4,0x97e5f654],
    [0x011af8d8,0x2a0003e1],[0x011af8dc,0x2a1f03e2],
    [0x011af8e0,0xaa1303e0],[0x011af8e4,0x97f9c4e8]])})
 ]);
 const stop=why=>{throw Error('R5 pinned native identity STOP: '+why);};
 const valid=x=>Number.isSafeInteger(x)&&x>0&&x<=0xffffffff;
 /**
  * This scans the entire ORIGINAL vector. Calling readMaster is a native
  * method call; it has already been used by client/native_player_state.js,
  * but REAL R5 runtime safety still needs validation after a signed build.
  * This scanner reads original game objects, never creates ownership or writes.
  */
 function scanPinnedOriginalVector(base,begin,end){
  if(!base||!begin||!end||begin.isNull()||end.compare(begin)<=0||
     end.sub(begin).compare(ptr(MAX*8))>0)stop('missing/full native vector bounds');
  const bytes=end.sub(begin).toUInt32();
  if(bytes%8!==0)stop('native pointer vector is not aligned');
  const readMaster=new NativeFunction(base.add(MASTER_RVA),'uint',['pointer']);
  const rows=[],locals=new Set(),masters=new Set(),pointers=new Set();
  for(let offset=0;offset<bytes;offset+=8){
   const original=begin.add(offset).readPointer();
   if(original.isNull())stop('null native character pointer');
   const key=original.toString();
   if(pointers.has(key))stop('duplicated native object pointer');
   const localOwnedId=original.add(0x10).readS32();
   // CRITICAL FIX: +0x10 is local-owned ID (e.g. Kirito 71), NOT master11001.
   const masterCharacterId=Number(readMaster(original.add(0x18)));
   if(!valid(localOwnedId)||!valid(masterCharacterId)||
      locals.has(localOwnedId)||masters.has(masterCharacterId))
      stop('invalid/ambiguous original local/master identities');
   pointers.add(key);locals.add(localOwnedId);masters.add(masterCharacterId);
   rows.push(Object.freeze({pointer:original,pointerHandle:original,pointerKey:key,localOwnedId,
     masterCharacterId}));
  }
  if(!begin.add(bytes).equals(end))stop('native vector changed');
  return Object.freeze({scope:'r5-original-native-complete-identity-scan',
   build:555,complete:true,count:rows.length,
   derivation:'local=object+0x10;master=readMaster(object+0x18)',
   rows:Object.freeze(rows),nativeSaveModified:false,globalRosterModified:false});
 }
 /**
  * Turn authoritative owned rows into local-ID and original pointer lookups;
  * every owned MASTER must be mapped once; no implicit local-ID==master-ID.
  */
 function makeAuthenticatedOwnerIndex(snapshot,scan){
  if(!snapshot||snapshot.scope!=='r5-validated-in-process-owned-snapshot'||
     snapshot.originalV05aVerifierPassed!==true||!scan||scan.complete!==true||
     !Array.isArray(snapshot.entries)||scan.count!==scan.rows.length||
     snapshot.count!==snapshot.entries.length||snapshot.count<1)stop('no full verified owner scan');
  const nativeByMaster=new Map();
  for(const r of scan.rows){
    if(nativeByMaster.has(r.masterCharacterId))stop('duplicate original native master');
    nativeByMaster.set(r.masterCharacterId,r);
  }
  const byLocalId=new Map();
  for(const owned of snapshot.entries){
   const native=nativeByMaster.get(owned.masterId);
   if(!native)stop('future earned character has no original native instance (hydrate)');
   if(!valid(owned.authoritativeLevel)||owned.authoritativeLevel>1000||
      byLocalId.has(native.localOwnedId))stop('invalid server level/local mapping');
   byLocalId.set(native.localOwnedId,Object.freeze({masterId:owned.masterId,
    backendOwnedId:owned.backendOwnedId,localOwnedId:native.localOwnedId,
    pointer:native.pointer,authoritativeLevel:owned.authoritativeLevel}));
  }
  if(byLocalId.size!==snapshot.count)stop('incomplete authenticated native owner index');
  return Object.freeze({byLocalId,count:snapshot.count,
    formationRevision:snapshot.formationRevision,
    globalOriginalCount:scan.count});
 }
 function guardLevelSites(base){
  for(const site of LEVEL_SITES){
   for(const [rva,word] of site.guard){
    if(base.add(rva).readU32()!==word)
      stop('original Level setter opcode mismatch at '+rva.toString(16));
   }
  }
 }
 /**
  * On the TWO PINNED ORIGINAL callsites: original readLevel(...+0x70) has
  * just returned in W0, next instruction MOV W1,W0 passes level to original
  * UI setter 0x1020C84. Only substitute this return REGISTER for an exact
  * same-pointer, same-local-owned-ID match from current authenticated profile;
  * never write object+0x70, all other character/object levels stay unchanged.
  * Candidate card/Party Level overlay only; does NOT prove all scenes covered.
  */
 function attachLevelReturnOverlays(base,getCurrentIndex,log){
  if(typeof getCurrentIndex!=='function')stop('current authenticated owner-index provider required');
  guardLevelSites(base);
  const attached=[];
  try{
   for(const site of LEVEL_SITES){
    const handle=Interceptor.attach(base.add(site.siteRva),{
     onEnter(){
      try{
       const index=getCurrentIndex();
       if(!index||!index.byLocalId||index.count<1)return;
       const original=this.context[site.characterRegister];
       if(!original||original.isNull())return;
       const localId=original.add(0x10).readS32();
       const entry=index.byLocalId.get(localId);
       if(!entry||!original.equals(entry.pointer)||!valid(entry.authoritativeLevel)||
          entry.authoritativeLevel>1000)return;
       // x0's low32 is W0; the next original instruction is MOV W1,W0.
       this.context.x0=ptr(entry.authoritativeLevel);
       if(typeof log==='function')log('scoped-server-level-overlay-applied',{
         siteRva:'0x'+site.siteRva.toString(16)});
      }catch(_){if(typeof log==='function')log('scoped-server-level-unavailable');}
     }
    });
    attached.push(handle);
   }
  }catch(e){for(const h of attached)try{h.detach();}catch(_){};throw e;}
  return Object.freeze({candidateNativeLevelSites:LEVEL_SITES.length,handles:attached,
   levelRenderingGloballyVerified:false});
 }
 /**
  * Deprecated R5 R2/R4 count-hook entrypoint. The original result stored
  * at 0x11AA3F0 has NOT been proven to be exclusively a display label:
  * changing it could affect another original consumer/allocation.
  * The combined R5 source now observes the read-only original GameApi+0xe0
  * getter directly; native displayed count remains a separate release gate.
  */
 function attachScopedCountOverlay(){
  stop('R5 native count override DISABLED: original consumer unverified');
 }

 return Object.freeze({MASTER_RVA,LEVEL_SITES,scanPinnedOriginalVector,
  makeAuthenticatedOwnerIndex,guardLevelSites,attachLevelReturnOverlays,
  attachScopedCountOverlay});
})();
