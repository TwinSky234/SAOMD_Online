/**
 * Compose EXACT original native local/master identity derivation with the R5
 * authenticated inventory-vs-selection rules. Pure, uninstalled, no I/O.
 * The eligible vector is a list of original pointer KEYS in the original UI's
 * order; its master IDs come ONLY from the validated full native scan.
 * Caller cannot label a local owned ID (e.g. 71) as master11001.
 */
'use strict';
import {bindR5NativeIdentities} from './r5_native_identity_contract.mjs';
import {buildR5VerifiedDualView} from './r5_verified_dual_view.mjs';
const bad=s=>{throw Error('R5 provenance/dual-view STOP: '+s);};
export function composeR5ProvenancedDualView(snapshot,nativeIdentityCapture,eligiblePointerKeys){
 const native=bindR5NativeIdentities(snapshot,nativeIdentityCapture);
 if(!Array.isArray(eligiblePointerKeys)||eligiblePointerKeys.length>native.originalNativeCount)
  bad('original eligible native vector unavailable or oversized');
 const byKey=new Map(native.allNativeRows.map(row=>[row.pointerKey,row]));
 const seen=new Set(),eligible=[];
 for(const key of eligiblePointerKeys){
  if(typeof key!=='string'||seen.has(key)||!byKey.has(key))
   bad('eligible pointer missing from complete original native scan or duplicated');
  seen.add(key);
  eligible.push(byKey.get(key));
 }
 const views=buildR5VerifiedDualView(snapshot,native.allNativeRows,eligible);
 if(views.inventoryCount!==native.ownedCount||
    views.excludedUnownedGlobalCount!==native.excludedUnownedCount)
  bad('native and authoritative inventory disagreement');
 return Object.freeze({scope:'r5-provenanced-owned-and-eligible-views',build:555,
  formationRevision:snapshot.formationRevision,
  ownedInventoryCount:native.ownedCount,
  eligibleMemberSelectionCount:views.eligibleSelectionCount,
  inventory:views.inventory,eligibleMemberSelection:views.eligibleSelection,
  nativeOwnedIdentityMap:native.ownedNativeRows,
  party:views.party,favoriteMasterId:views.favoriteMasterId,
  nativeLocalIdIsMasterId:false,actualNativeUiInstalled:false,
  sharedGlobalRosterModified:false,nativeSaveModified:false,
  backendWritten:false,scoutEnabled:false});
}
