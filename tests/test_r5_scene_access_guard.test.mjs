import {test} from 'node:test';
import assert from 'node:assert/strict';
import {R5_CHARACTER_SCENES,guardR5CharacterScene as gate} from '../client/r5_scene_access_guard.mjs';
const display=()=>({scope:'r5-authenticated-display-model-not-android',build:555,
 formationRevision:3,ownedInventoryCount:1,fullInventoryCardCount:1,
 fullInventoryCards:[{masterCharacterId:11001,serverCharacterLevel:1}],
 eligibleMemberSelectionCount:0,eligibleMemberSelectionCards:[],
 gameSaveModified:false,backendWritten:false,scoutEnabled:false});
const coverage=()=>({sessionEpoch:11,profileRevision:3,
 inventory:true,party:true,'member-selection':true,'character-detail':true,favourite:true,
 authoritativeNativeLevelRenderer:true,authenticatedCountRenderer:true,nativeRosterFallbackDisabled:true});
test('five independent character-scene routes are enumerated for fail-closed integration',()=>{
 assert.deepEqual(R5_CHARACTER_SCENES,
  ['inventory','party','member-selection','character-detail','favourite']);
});
test('unverified startup never falls back to original 952 native roster',()=>{
 assert.deepEqual(gate('inventory',null,coverage(),11).action,'block');
 assert.equal(gate('inventory',null,coverage(),11).allowNativeDummyRosterFallback,false);
});
test('if ONE character screen is unguarded, ALL routes remain blocked',()=>{
 const c=coverage();c['character-detail']=false;
 for(const scene of R5_CHARACTER_SCENES)assert.equal(gate(scene,display(),c,11).action,'block');
});
test('the incomplete actual Android Level1 renderer prevents release of old generated Level70',()=>{
 const c=coverage();c.authoritativeNativeLevelRenderer=false;
 assert.equal(gate('inventory',display(),c,11).action,'block');
});
test('session change or stale formation revision invalidates model on every route',()=>{
 assert.equal(gate('party',display(),coverage(),12).action,'block');
 const c=coverage();c.profileRevision=2;
 assert.equal(gate('member-selection',display(),c,11).action,'block');
});
test('eligible Member Selection may be zero while permanent inventory remains one',()=>{
 const p=display(),c=coverage();
 assert.equal(gate('inventory',p,c,11).visibleCharacterCount,1);
 assert.equal(gate('member-selection',p,c,11).visibleCharacterCount,0);
 assert.equal(gate('member-selection',p,c,11).allowNativeDummyRosterFallback,false);
});
test('missing native full-count renderer blocks even if Member Selection is covered',()=>{
 const c=coverage();c.authenticatedCountRenderer=false;
 assert.equal(gate('member-selection',display(),c,11).action,'block');
});
test('native adapter must affirm old roster fallback is disabled on all routes',()=>{
 const c=coverage();c.nativeRosterFallbackDisabled=false;
 assert.equal(gate('party',display(),c,11).action,'block');
});
test('unknown scene and malformed display data cannot leak characters',()=>{
 assert.equal(gate('other',display(),coverage(),11).action,'block');
 const p=display();p.fullInventoryCardCount=952;
 assert.equal(gate('inventory',p,coverage(),11).action,'block');
});
