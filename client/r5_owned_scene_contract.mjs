/** SAOMD EU build555 R5 authoritative scene candidate. PURE PREVIEW, NOT installed.
 * No native hooks/writes, no network, no roster imports, no Scout transaction.
 * This consumes the existing independently validated complete backend-owned
 * projection, and does not treat DummyDriver records as proof of ownership.
 */
'use strict';
import {previewRegisteredOwnedUiProjection} from './registered_owned_ui_projection.mjs';

const stop=reason=>{throw new Error('R5 scene candidate STOP: '+reason);};

export function planR5OwnedScene(server, local, receipt) {
  const p=previewRegisteredOwnedUiProjection(server,local,receipt);
  if(p.status!=='complete-preview'||p.fullProjectionAvailable!==true||
     p.serverAuthenticatedReceiptMatched!==true||p.nativeMutationAllowed!==false||
     p.globalGameApiVectorMutationAllowed!==false||p.backendMergeAllowed!==false||
     p.scoutEnabled!==false || p.entries.length!==p.serverOwnedCount)
    stop('incomplete server-to-native owned projection; no partial fallback');

  const localIDs=new Set(),masters=new Set(),ownedIds=new Set();
  const visible=p.entries.map(e=>{
    if(localIDs.has(e.local_dummy_id_candidate)||masters.has(e.master_character_id)||
       ownedIds.has(e.backend_owned_id)||
       !Number.isSafeInteger(e.local_dummy_id_candidate)||e.local_dummy_id_candidate<1||
       !Number.isSafeInteger(e.display_level)||e.display_level<1)
      stop('ambiguous/missing owned native mapping');
    masters.add(e.master_character_id);localIDs.add(e.local_dummy_id_candidate);
    ownedIds.add(e.backend_owned_id);
    return Object.freeze({
      master_character_id:e.master_character_id,
      backend_owned_id:e.backend_owned_id,
      local_pointer_identity_candidate_id:e.local_dummy_id_candidate,
      name:e.name,rarity:e.rarity,sprite_image:e.sprite_image,
      // Native generated lvl70 is NOT account Kirito lvl1.
      authoritative_display_level:e.display_level,
      copies:e.copies,party_slot:e.party_slot,is_favorite:e.is_favorite,
    });
  });
  const party=Object.freeze(p.party.map(partyRow=>Object.freeze({
    slot:partyRow.slot,
    master_character_id:partyRow.master_character_id,
    backend_owned_id:partyRow.backend_owned_id,
    local_pointer_identity_candidate_id:partyRow.local_dummy_id_candidate,
  })));
  if(!party.some(e=>e.slot===1)||
     party.some(e=>!masters.has(e.master_character_id)||!localIDs.has(e.local_pointer_identity_candidate_id)))
    stop('Party includes a missing or unowned character');
  return Object.freeze({
    scope:'r5-owned-scene-offline-plan-only',build:555,
    expectedVisibleCount:visible.length,
    excludedOfflineDummyCount:p.excludedUnownedDummyCount,
    authoritativeFormationRevision:p.formation_revision,
    visible:Object.freeze(visible),party,
    favorite_master_character_id:p.favorite_master_character_id,
    backendSnapshotRequired:true,
    nativeReceiverRva:'0x11abc4c',
    // Native receiver lifetime and authoritative displayed level still require
    // original code inspection before an APK patch.
    nativeReceiverLifetimeVerified:false,
    androidUiImplemented:false,nativeGameObjectHydrated:false,
    sharedGlobalRosterModified:false,nativeSaveModified:false,
    backendWritten:false,scoutEnabled:false,
  });
}
