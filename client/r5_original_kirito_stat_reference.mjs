/**
 * R5 Kirito ORIGINAL GAME catalogue <-> VERIFIED OWNED STARTER data bridge.
 *
 * Actual original asset provenance: github Actions run 36549948646 decoded
 * split_InstallTimeAssetPack/assets/character.bin (955 original character
 * records), using the checked fb/character.schema with 11001/Kirito/rarity1.
 *
 * These base/max/limit structs are ORIGINAL CATALOGUE DATA. A Level1 battle
 * interpolation formula and the native protected readLevel() body are still
 * unknown. NEVER present base_value itself as proven PLAYABLE Level1, never
 * write into DummyDriver's generated local Level70, never grant ownership
 * merely because a character appears in the original catalogue.
 */
'use strict';
const stop=why=>{throw Error('R5 Kirito original stat bridge STOP: '+why);};
const obj=x=>x!==null&&typeof x==='object'&&!Array.isArray(x);
const stats=Object.freeze({
 hp:Object.freeze([1090,2708,3369]),
 mp:Object.freeze([54,54,54]),
 attack:Object.freeze([263,655,815]),
 defense:Object.freeze([211,525,653]),
 critical_chance:Object.freeze([245,608,757]),
 mental:Object.freeze([0,0,0]),
 accuracy:Object.freeze([10000,10000,10000]),
 evasion:Object.freeze([0,0,0])
});
const original=Object.freeze({
 build:555,masterId:11001,rarity:1,
 originalCharacterBinSha256:'9c943292b9e838e2824a8223e86486563cf320d61ba06d348c815d09cafcbbcf',
 originalSchemaSha256:'531edf77d97da38d8c713bf571f92614f02ce5fb3e80446d7b8b998c023072d7',
 originalDecodedJsonSha256:'9af4b990cddc3d672e3345bd496aeb5b49d5e9fa8d7ec7f7d55bd0d069ea41b6',
 originalCharacterCount:955
});
export const R5_ORIGINAL_KIRITO_REFERENCE=original;

export function validateOriginalKiritoStatEvidence(proof){
 if(!obj(proof)||proof.kind!=='r5-original-master11001-catalogue-reference'||
    proof.build!==555||proof.original_master_id!==original.masterId||
    proof.original_catalogue_rarity!==1||
    proof.original_character_bin_sha256!==original.originalCharacterBinSha256||
    proof.original_character_schema_sha256!==original.originalSchemaSha256||
    proof.decoded_character_json_sha256!==original.originalDecodedJsonSha256||
    proof.original_character_rows_total!==original.originalCharacterCount||
    proof.source_stat_base_value_is_automatically_playable_level1!==false||
    proof.level1_battle_stat_formula_verified!==false||
    proof.backend_owner_verified_by_catalogue_data!==false||
    proof.native_character_plus_0x70_level70_written!==false||
    proof.apk_built_or_installed!==false||
    !obj(proof.original_stat_structs))
   stop('original hash, 11001, rarity or remaining native-proof flags differ');
 for(const [field,actual] of Object.entries(stats)){
  const row=proof.original_stat_structs[field];
  if(!obj(row)||Object.keys(row).length!==3||
     row.base_value!==actual[0]||row.max_value!==actual[1]||
     row.limit_break_max_value!==actual[2])
   stop('original '+field+' base/max/limit stat struct changed');
 }
 if(Object.keys(proof.original_stat_structs).length!==Object.keys(stats).length)
  stop('original catalogue stat field set changed');
 return Object.freeze({
  source:'exact-original-build555-character.bin-stat-struct',
  masterId:original.masterId,rarity:1,
  originalSourceSha256:original.originalCharacterBinSha256,
  statStructs:Object.freeze(Object.fromEntries(
   Object.entries(stats).map(([name,values])=>[name,Object.freeze({
    base_value:values[0],max_value:values[1],limit_break_max_value:values[2]
   })])
  )),
  playableLevel1FormulaVerified:false,
  nativeGameplayWritesAuthorized:false,
  nativeCharacterLevel70Changed:false
 });
}

export function prepareOwnedKiritoStatResearch(verifiedFrame,sceneView,proof){
 const reference=validateOriginalKiritoStatEvidence(proof);
 const snap=verifiedFrame?.snapshot;
 if(!Number.isSafeInteger(verifiedFrame?.epoch)||verifiedFrame.epoch<1||
    !obj(snap)||snap.originalV05aVerifierPassed!==true||
    snap.scope!=='r5-validated-in-process-owned-snapshot'||
    snap.build!==555||!Array.isArray(snap.entries)||
    snap.count!==snap.entries.length||!obj(sceneView)||
    sceneView.scope!=='r5-internal-authenticated-original-native-scene-model'||
    sceneView.build!==555||sceneView.verifiedEpoch!==verifiedFrame.epoch||
    sceneView.formationRevision!==snap.formationRevision||
    sceneView.ownedInventoryCount!==snap.count||
    !Array.isArray(sceneView.ownedInventory)||
    sceneView.ownedInventory.length!==snap.count)
  stop('fresh original verifier and same-epoch native owned view required');
 const owned=snap.entries.filter(c=>c.masterId===11001);
 const displayed=sceneView.ownedInventory.filter(c=>c.masterCharacterId===11001);
 if(owned.length!==1||displayed.length!==1||
    owned[0].rarity!==1||owned[0].authoritativeLevel!==1||
    displayed[0].serverLevel!==1||
    displayed[0].rarity!==1||
    owned[0].backendOwnedId!==displayed[0].backendOwnedId||
    !Number.isSafeInteger(displayed[0].localNativeOwnedId)||
    displayed[0].localNativeOwnedId<1||
    typeof displayed[0].originalPointerKey!=='string'||
    displayed[0].originalPointerKey.length<1)
  stop('not the original genuinely owned one-star Level1 starter in native view');
 return Object.freeze({
  scope:'r5-owned-original-kirito-static-stat-research',
  masterId:11001,serverLevel:1,
  backendOwnedId:owned[0].backendOwnedId,
  originalNativeLocalId:displayed[0].localNativeOwnedId,
  verifiedEpoch:verifiedFrame.epoch,formationRevision:snap.formationRevision,
  statReference:reference,
  sourceStatBaseValueIsActualPlayableLevel1:false,
  completeNativeLevelHydrationImplemented:false,
  fullNativeStatGetterFormulaProven:false,
  originalGlobalVectorChanged:false,
  originalNativeSaveChanged:false,backendWritten:false
 });
}
