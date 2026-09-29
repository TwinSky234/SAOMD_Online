/** R5 pure native-bridge contract. No Frida, I/O, persistence, or network.
 * The ORIGINAL global roster is checked as a non-authoritative source of
 * *available native objects*. Only a previously authenticated backend snapshot
 * grants ownership. The game's local selector may exclude an already assigned
 * Party member; absence from that eligible list is NOT loss of ownership.
 */
'use strict';
const stop=reason=>{throw new Error('R5 dual-view STOP: '+reason);};
const object=x=>x!==null&&typeof x==='object'&&!Array.isArray(x);
const positive=x=>Number.isSafeInteger(x)&&x>=1&&x<=0xffffffff;
const MAX=4096;

export function buildR5VerifiedDualView(snapshot,globalRows,eligibleRows){
 if(!object(snapshot)||snapshot.scope!=='r5-validated-in-process-owned-snapshot'||
    snapshot.build!==555||snapshot.originalV05aVerifierPassed!==true||
    !Number.isSafeInteger(snapshot.count)||snapshot.count<1||snapshot.count>MAX||
    !Array.isArray(snapshot.entries)||snapshot.entries.length!==snapshot.count||
    !Array.isArray(snapshot.party)||!snapshot.party.some(r=>object(r)&&r.slot===1)||
    snapshot.nativeSaveModified!==false||snapshot.backendWritten!==false||
    snapshot.scoutEnabled!==false||snapshot.chargedDrawsEnabled!==false)
   stop('missing complete, previously authenticated owner snapshot');
 if(!Array.isArray(globalRows)||globalRows.length<snapshot.count||globalRows.length>MAX||
    !Array.isArray(eligibleRows)||eligibleRows.length>MAX)
   stop('missing or oversized native scene sources');
 const owned=new Map(),backendIDs=new Set();
 for(const c of snapshot.entries){
   if(!object(c)||!positive(c.masterId)||!positive(c.backendOwnedId)||
     !Number.isSafeInteger(c.authoritativeLevel)||c.authoritativeLevel<1||
     c.authoritativeLevel>1000||owned.has(c.masterId)||backendIDs.has(c.backendOwnedId))
     stop('invalid/duplicated authoritative owned record');
   owned.set(c.masterId,c);backendIDs.add(c.backendOwnedId);
 }
 const globals=new Map(),globalMasters=new Map();
 for(const r of globalRows){
   if(!object(r)||!positive(r.masterId)||typeof r.pointerKey!=='string'||
      r.pointerKey.length<1||r.pointerKey.length>80||r.pointerHandle===null||
      r.pointerHandle===undefined||globals.has(r.pointerKey))
     stop('malformed or duplicated original native object');
   globals.set(r.pointerKey,r);
   if(!owned.has(r.masterId))continue;
   if(globalMasters.has(r.masterId))stop('ambiguous native match for owned character');
   globalMasters.set(r.masterId,r);
 }
 if(globalMasters.size!==owned.size)
   stop('some account-owned master has no original native object (hydration required)');
 const inventory=Object.freeze(snapshot.entries.map(c=>Object.freeze({
   masterId:c.masterId,backendOwnedId:c.backendOwnedId,
   nativePointerKey:globalMasters.get(c.masterId).pointerKey,
   nativePointerHandle:globalMasters.get(c.masterId).pointerHandle,
   // Native rendering still needs a separately verified row/level hook.
   authoritativeDisplayLevel:c.authoritativeLevel,
   rarity:c.rarity,copies:c.copies,name:c.name,sprite_image:c.sprite_image,
 })));
 const eligibleKeys=new Set(),selection=[];
 for(const r of eligibleRows){
   if(!object(r)||!positive(r.masterId)||typeof r.pointerKey!=='string'||
      !globals.has(r.pointerKey)||globals.get(r.pointerKey).masterId!==r.masterId||
      eligibleKeys.has(r.pointerKey))
     stop('eligible scene does not contain an original global native object');
   eligibleKeys.add(r.pointerKey);
   if(!owned.has(r.masterId))continue;
   const global=globalMasters.get(r.masterId);
   if(global.pointerKey!==r.pointerKey)stop('eligible pointer disagrees with owned global match');
   selection.push(Object.freeze({masterId:r.masterId,pointerKey:r.pointerKey,
     pointerHandle:global.pointerHandle,
     authoritativeDisplayLevel:owned.get(r.masterId).authoritativeLevel}));
 }
 return Object.freeze({scope:'r5-dual-view-offline-only',
  inventoryCount:inventory.length,eligibleSelectionCount:selection.length,
  excludedUnownedGlobalCount:globalRows.length-inventory.length,
  inventory,eligibleSelection:Object.freeze(selection),
  party:snapshot.party,favoriteMasterId:snapshot.favoriteMasterId,
  formationRevision:snapshot.formationRevision,
  fullGlobalOwnedMappingVerified:true,
  sourceGlobalVectorModified:false,originalCharacterObjectsModified:false,
  nativeSaveModified:false,backendWritten:false,scoutEnabled:false,
  // A future UI-level hook must display authoritativeDisplayLevel, not the
  // original DummyDriver native object's possibly generated level.
  actualLevelRenderingInstalled:false,actualCountRenderingInstalled:false,
  nativeUiInstalled:false});
}
