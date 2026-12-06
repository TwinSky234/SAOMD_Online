import {test} from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import {R5_ORIGINAL_KIRITO_REFERENCE as pinned,
 validateOriginalKiritoStatEvidence as validate,
 prepareOwnedKiritoStatResearch as prepare}
 from '../client/r5_original_kirito_stat_reference.mjs';
const proof=JSON.parse(fs.readFileSync(
 new URL('../docs/R5_R14_ORIGINAL_KIRITO11001_CATALOGUE_REFERENCE.json',import.meta.url),'utf8'));
const kirito=()=>({masterId:11001,backendOwnedId:68996,rarity:1,
 authoritativeLevel:1,copies:1,name:'Kirito',sprite_image:'1_kirito_11001'});
const asuna=()=>({masterId:12001,backendOwnedId:68997,rarity:4,
 authoritativeLevel:7,copies:1,name:'Asuna',sprite_image:'asuna_12001'});
function frame(...entries){
 return {epoch:7,snapshot:{
  scope:'r5-validated-in-process-owned-snapshot',
  originalV05aVerifierPassed:true,build:555,count:entries.length,
  formationRevision:3,entries,party:[{slot:1,masterId:entries[0].masterId}],
  favoriteMasterId:entries[0].masterId
 }};
}
function view(f){
 return {scope:'r5-internal-authenticated-original-native-scene-model',
  build:555,verifiedEpoch:f.epoch,
  formationRevision:f.snapshot.formationRevision,
  ownedInventoryCount:f.snapshot.count,
  ownedInventory:f.snapshot.entries.map((c,i)=>({
   masterCharacterId:c.masterId,backendOwnedId:c.backendOwnedId,
   rarity:c.rarity,serverLevel:c.authoritativeLevel,
   localNativeOwnedId:i===0?71:72,originalPointerKey:'original-'+c.masterId
  }))
 };
}
test('actual original 955-row character.bin proof has exact SHA, Kirito11001 rarity1 and correct HP/ATK/DEF stat structs',()=>{
 const s=validate(proof);
 assert.equal(pinned.originalCharacterCount,955);
 assert.equal(pinned.originalCharacterBinSha256,proof.original_character_bin_sha256);
 assert.equal(s.masterId,11001);
 assert.equal(s.rarity,1);
 assert.deepEqual(s.statStructs.hp,{base_value:1090,max_value:2708,limit_break_max_value:3369});
 assert.deepEqual(s.statStructs.attack,{base_value:263,max_value:655,limit_break_max_value:815});
 assert.deepEqual(s.statStructs.defense,{base_value:211,max_value:525,limit_break_max_value:653});
 assert.equal(s.statStructs.mp.base_value,54);
 assert.equal(s.statStructs.critical_chance.base_value,245);
 assert.equal(s.playableLevel1FormulaVerified,false);
 assert.equal(s.nativeGameplayWritesAuthorized,false);
 assert.ok(Object.isFrozen(s));assert.ok(Object.isFrozen(s.statStructs.hp));
});
test('only CURRENT genuine original-v0.5a owned Level1 master11001 may be linked to original stat research',()=>{
 const f=frame(kirito()),v=view(f),p=prepare(f,v,proof);
 assert.equal(p.masterId,11001);
 assert.equal(p.backendOwnedId,68996);
 assert.equal(p.originalNativeLocalId,71);
 assert.equal(p.serverLevel,1);
 assert.equal(p.verifiedEpoch,7);
 assert.equal(p.statReference.statStructs.hp.base_value,1090);
 assert.equal(p.sourceStatBaseValueIsActualPlayableLevel1,false);
 assert.equal(p.completeNativeLevelHydrationImplemented,false);
 assert.equal(p.originalGlobalVectorChanged,false);
 assert.equal(p.originalNativeSaveChanged,false);
 assert.equal(p.backendWritten,false);
});
test('when legitimately earned Asuna leads Party, original Kirito remains owned and stat reference does not reset Party',()=>{
 const f=frame(kirito(),asuna()),v=view(f);
 f.snapshot.party=[{slot:1,masterId:12001}];
 const oldParty=JSON.stringify(f.snapshot.party);
 const p=prepare(f,v,proof);
 assert.equal(p.masterId,11001);
 assert.equal(f.snapshot.entries.length,2);
 assert.equal(JSON.stringify(f.snapshot.party),oldParty);
 assert.equal(p.originalNativeLocalId,71);
 assert.equal(p.completeNativeLevelHydrationImplemented,false);
});
test('catalogue contains Kirito but cannot CREATE server ownership on another account',()=>{
 const f=frame(asuna()),v=view(f);
 assert.throws(()=>prepare(f,v,proof),/not the original genuinely owned/);
 assert.equal(f.snapshot.count,1);
});
test('a legitimately levelled Kirito Level2 cannot be disguised as the pending Level1 starter',()=>{
 const next=kirito();next.authoritativeLevel=2;
 const f=frame(next),v=view(f);
 assert.throws(()=>prepare(f,v,proof),/not the original genuinely owned/);
});
test('changed native scene epoch/account/backend-owned ID or missing source row blocks research',()=>{
 const f=frame(kirito()),v=view(f);
 assert.throws(()=>prepare(f,{...v,verifiedEpoch:8},proof),/same-epoch/);
 assert.throws(()=>prepare(f,{...v,ownedInventory:[{
  ...v.ownedInventory[0],backendOwnedId:68997
 }]},proof),/not the original genuinely owned/);
 assert.throws(()=>prepare(f,{...v,ownedInventory:[]},proof),/same-epoch/);
});
test('tampering original SHA, HP or proof of Level1 formula is rejected',()=>{
 for(const altered of [
  {...proof,original_character_bin_sha256:'0'.repeat(64)},
  {...proof,original_stat_structs:{
   ...proof.original_stat_structs,
   hp:{...proof.original_stat_structs.hp,base_value:9999}
  }},
  {...proof,level1_battle_stat_formula_verified:true},
  {...proof,backend_owner_verified_by_catalogue_data:true},
  {...proof,source_stat_base_value_is_automatically_playable_level1:true}
 ])assert.throws(()=>validate(altered),/STOP/);
});
test('no native pointer writes, API credential storage or autogenerated full-game Level1 interpolation',()=>{
 const source=fs.readFileSync(
  new URL('../client/r5_original_kirito_stat_reference.mjs',import.meta.url),'utf8');
 for(const pattern of [/Memory\.write/,/writePointer\s*\(/,
  /Interceptor\.attach\s*\(/,/authorizedPut\s*\(/,/fetch\s*\(/,
  /Math\.lerp/,/nativeLevel\s*=\s*1/])
  assert.doesNotMatch(source,pattern);
});
