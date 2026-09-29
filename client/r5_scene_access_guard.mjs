/**
 * R5 navigation policy, NOT a native UI hook. The Android adapter must bind
 * all actual inventory surfaces to this policy BEFORE enabling R5 gameplay.
 * No scene is permitted to fall back to the offline DummyDriver 952 roster.
 */
'use strict';
const SCENES=Object.freeze([
 'inventory','party','member-selection','character-detail','favourite'
]);
const fail=why=>Object.freeze({action:'block',reason:why,
 allowNativeDummyRosterFallback:false,allowNativeSaveWrites:false});
export const R5_CHARACTER_SCENES=SCENES;
export function guardR5CharacterScene(scene,presentation,adapterCoverage,sessionEpoch){
 if(!SCENES.includes(scene))return fail('unrecognized character-scene route');
 if(!presentation||presentation.scope!=='r5-authenticated-display-model-not-android'||
    presentation.build!==555||!Number.isSafeInteger(presentation.formationRevision)||
    presentation.formationRevision<1||!Array.isArray(presentation.fullInventoryCards)||
    presentation.fullInventoryCards.length!==presentation.ownedInventoryCount||
    presentation.fullInventoryCardCount!==presentation.ownedInventoryCount||
    presentation.ownedInventoryCount<1||
    !Number.isSafeInteger(presentation.eligibleMemberSelectionCount)||
    presentation.eligibleMemberSelectionCount!==presentation.eligibleMemberSelectionCards?.length||
    presentation.gameSaveModified!==false||presentation.backendWritten!==false||
    presentation.scoutEnabled!==false)
  return fail('current authenticated display model unavailable');
 if(!Number.isSafeInteger(sessionEpoch)||sessionEpoch<1||
    !adapterCoverage||adapterCoverage.sessionEpoch!==sessionEpoch||
    adapterCoverage.profileRevision!==presentation.formationRevision)
  return fail('account changed or native adapter has stale snapshot');
 if(!SCENES.every(s=>adapterCoverage[s]===true)||
    adapterCoverage.authoritativeNativeLevelRenderer!==true||
    adapterCoverage.authenticatedCountRenderer!==true||
    adapterCoverage.nativeRosterFallbackDisabled!==true)
  return fail('R5 incomplete native coverage; cannot expose old offline roster');
 if(presentation.fullInventoryCards.some(row=>
    !Number.isSafeInteger(row.serverCharacterLevel)||row.serverCharacterLevel<1))
  return fail('invalid authoritative character level');
 const count=scene==='member-selection'?
   presentation.eligibleMemberSelectionCount:presentation.ownedInventoryCount;
 return Object.freeze({action:'allow-authenticated-only',scene,
  visibleCharacterCount:count,formationRevision:presentation.formationRevision,
  authoritativeLevelSource:'server-owned-profile',
  allowNativeDummyRosterFallback:false,allowNativeSaveWrites:false,
  nativeIntegrationVerified:false});
}
