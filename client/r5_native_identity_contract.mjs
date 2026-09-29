/**
 * SAOMD EU build555: provenance-safe mapping between THREE DISTINCT identity
 * namespaces. Pure contract, not a native reader, game patch, or installed UI.
 *
 * Original native_player_state.js establishes:
 *    localOwnedId      = character.add(0x10).readS32();
 *    masterCharacterId = readMaster(character.add(0x18)); // RVA 0xB2C9D0
 *    localLevel        = readLevel(character.add(0x70));  // RVA 0xB2D224
 * Backend inventory's backendOwnedId is NOT localOwnedId or masterCharacterId.
 */
'use strict';
const bad=msg=>{throw Error('R5 native identity STOP: '+msg);};
const isRecord=x=>x!==null&&typeof x==='object'&&!Array.isArray(x);
const valid=(n,max=0xffffffff)=>Number.isSafeInteger(n)&&n>=1&&n<=max;
export const R5_NATIVE_IDENTITY_DERIVATION='local=object+0x10;master=readMaster(object+0x18)';

/** Captured rows MUST originate from a complete pinned-original vector reader. */
export function bindR5NativeIdentities(snapshot,capture){
 if(!isRecord(snapshot)||snapshot.scope!=='r5-validated-in-process-owned-snapshot'||
    snapshot.build!==555||snapshot.originalV05aVerifierPassed!==true||
    !Array.isArray(snapshot.entries)||snapshot.count!==snapshot.entries.length||
    !valid(snapshot.count,4096)||!Number.isSafeInteger(snapshot.formationRevision)||
    snapshot.formationRevision<1||snapshot.nativeSaveModified!==false||
    snapshot.backendWritten!==false||snapshot.scoutEnabled!==false)
   bad('missing complete authenticated account snapshot');
 if(!isRecord(capture)||capture.scope!=='r5-original-native-complete-identity-scan'||
    capture.build!==555||capture.complete!==true||capture.derivation!==R5_NATIVE_IDENTITY_DERIVATION||
    !Array.isArray(capture.rows)||capture.rows.length!==capture.count||
    !valid(capture.count,4096))bad('no complete provenance-checked native scan');
 const ptrs=new Set(),locals=new Set(),masters=new Set(),nativeByMaster=new Map(),all=[];
 for(const row of capture.rows){
  if(!isRecord(row)||!valid(row.localOwnedId,0x7fffffff)||
     !valid(row.masterCharacterId)||typeof row.pointerKey!=='string'||
     !row.pointerKey||row.pointerKey.length>80||row.pointerHandle===null||
     row.pointerHandle===undefined||ptrs.has(row.pointerKey)||
     locals.has(row.localOwnedId)||masters.has(row.masterCharacterId))
    bad('invalid or duplicate original local/master/pointer identity');
  ptrs.add(row.pointerKey);locals.add(row.localOwnedId);masters.add(row.masterCharacterId);
  const n=Object.freeze({masterId:row.masterCharacterId,localOwnedId:row.localOwnedId,
    pointerKey:row.pointerKey,pointerHandle:row.pointerHandle});
  all.push(n);nativeByMaster.set(row.masterCharacterId,n);
 }
 const usedBackend=new Set(),owned=[];
 for(const entry of snapshot.entries){
  if(!isRecord(entry)||!valid(entry.masterId)||!valid(entry.backendOwnedId,0x7fffffff)||
     !valid(entry.authoritativeLevel,1000)||usedBackend.has(entry.backendOwnedId))
    bad('invalid authenticated server-owned entry');
  usedBackend.add(entry.backendOwnedId);
  const native=nativeByMaster.get(entry.masterId);
  if(!native)bad('server-owned master lacks native object; explicit hydration required');
  owned.push(Object.freeze({masterId:entry.masterId,backendOwnedId:entry.backendOwnedId,
    localOwnedId:native.localOwnedId,pointerKey:native.pointerKey,
    pointerHandle:native.pointerHandle,authoritativeLevel:entry.authoritativeLevel}));
 }
 if(new Set(owned.map(x=>x.masterId)).size!==snapshot.count)
   bad('ambiguous ownership mapping');
 return Object.freeze({scope:'r5-provenance-verified-native-identities',build:555,
   formationRevision:snapshot.formationRevision,
   originalNativeCount:all.length,ownedCount:owned.length,
   excludedUnownedCount:all.length-owned.length,
   allNativeRows:Object.freeze(all),ownedNativeRows:Object.freeze(owned),
   sourceGlobalVectorModified:false,originalCharacterObjectsModified:false,
   nativeSaveModified:false,backendWritten:false,scoutEnabled:false,
   nativeLevelRenderingInstalled:false});
}
