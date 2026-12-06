/**
 * Authenticated display payload for R5 inventory/Party/MemberSelection.
 * Does not read native memory, write saves, or pretend to have native rendering.
 * IMPORTANT: all card LEVELS derive from the authenticated server, never from
 * the original generated DummyDriver's native character level (e.g. 70).
 */
'use strict';
import {buildR5VerifiedDualView} from './r5_verified_dual_view.mjs';
const fail=s=>{throw Error('R5 presentation STOP: '+s);};
const freezeArray=rows=>Object.freeze(rows.map(r=>Object.freeze(r)));
export function createR5InventoryPresentation(snapshot,originalGlobalRows,originalEligibleRows){
 const v=buildR5VerifiedDualView(snapshot,originalGlobalRows,originalEligibleRows);
 const owned=v.inventory.map(c=>({
   masterCharacterId:c.masterId,backendOwnedId:c.backendOwnedId,
   name:c.name,rarity:c.rarity,copies:c.copies,spriteImage:c.sprite_image,
   serverCharacterLevel:c.authoritativeDisplayLevel,
   originalNativeIdentityKey:c.nativePointerKey,
 }));
 const byMaster=new Map(owned.map(r=>[r.masterCharacterId,r]));
 const party=v.party.map(row=>{
  const member=byMaster.get(row.masterId);
  if(!member)fail('Party member not in full authenticated collection');
  return {slot:row.slot,masterCharacterId:row.masterId,
    serverCharacterLevel:member.serverCharacterLevel};
 });
 const selected=v.eligibleSelection.map(row=>{
  const card=byMaster.get(row.masterId);
  if(!card||card.originalNativeIdentityKey!==row.pointerKey)
   fail('eligible row not in full authenticated collection');
  return {masterCharacterId:row.masterId,
    serverCharacterLevel:card.serverCharacterLevel,
    originalNativeIdentityKey:row.pointerKey};
 });
 const favourite=v.favoriteMasterId===null?null:byMaster.get(v.favoriteMasterId);
 if(v.favoriteMasterId!==null&&!favourite)fail('Favourite is not owned');
 if(!party.some(row=>row.slot===1))fail('Leader not owned');
 if(new Set(party.map(p=>p.slot)).size!==party.length||
   new Set(party.map(p=>p.masterCharacterId)).size!==party.length)
   fail('invalid Party formation');
 return Object.freeze({scope:'r5-authenticated-display-model-not-android',
   build:555,formationRevision:v.formationRevision,
   // Inventory and eligible Party selection are NOT the same count.
   ownedInventoryCount:owned.length,fullInventoryCardCount:owned.length,
   eligibleMemberSelectionCount:selected.length,
   fullInventoryCards:freezeArray(owned),
   eligibleMemberSelectionCards:freezeArray(selected),
   party:freezeArray(party),
   favourite:favourite?Object.freeze({masterCharacterId:favourite.masterCharacterId,
     serverCharacterLevel:favourite.serverCharacterLevel}):null,
   originalGlobalObjectCount:originalGlobalRows.length,
   excludedUnownedObjectCount:v.excludedUnownedGlobalCount,
   nativeRenderingImplemented:false,serverLevelNativeRenderingImplemented:false,
   gameSaveModified:false,backendWritten:false,scoutEnabled:false});
}
