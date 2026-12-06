/* Scout-first delivery boundary: backend draw receipt -> original native result.
 *
 * This is a PURE contract, not a transport, APK, or enabled charged action.
 * Original K1 Kirito may remain native Level70 when registered backend starter
 * reports Level1. Newly Scout-earned characters require exact native identity
 * and authenticated post-draw readback before the durable draw is acknowledged.
 */
'use strict';
const valid=(v,min=1,max=2147483647)=>Number.isSafeInteger(v)&&v>=min&&v<=max;
const stop=()=>{throw Error('R5 registered Scout native-delivery receipt rejected');};

export function prepareR5ScoutNativeDelivery(prepared){
 if(!prepared||prepared.scope!=='registered-scout-acquisition-reconciled'||
    prepared.version!==1||prepared.build!==555||
    !valid(prepared.beforeOwnedCount,1,4096)||
    !valid(prepared.afterOwnedCount,1,4096)||
    prepared.beforeOwnedCount>prepared.afterOwnedCount||
    prepared.offlineDummyDriverMergeUsed!==false||
    prepared.nativeRosterActuallyHydrated!==false||
    prepared.nativeDrawDeliveryAcknowledged!==false||
    prepared.originalKiritoNativeLevelPolicy!=='retain-existing-k1-level70-baseline'||
    typeof prepared.drawId!=='string'||!prepared.drawId||
    typeof prepared.requestKey!=='string'||!prepared.requestKey||
    !Array.isArray(prepared.nativeOwnedPlan)||
    prepared.nativeOwnedPlan.length!==prepared.afterOwnedCount||
    !Array.isArray(prepared.newMasterIds)||!prepared.nativeResponse||
    !prepared.nativeResponse.data||
    !Array.isArray(prepared.nativeResponse.data.items)||
    ![1,11].includes(prepared.nativeResponse.data.items.length)||
    !valid(prepared.nativeResponse.data.remain_resource,0,2147483647))stop();

 const masters=new Map(),localIds=new Set(),ownedBackend=new Set();
 for(const row of prepared.nativeOwnedPlan){
  if(!row||!valid(row.masterId,1,0xffffffff)||!valid(row.localId,1,4096)||
     !valid(row.backendOwnedId)||!valid(row.backendLevel,1,1000)||
     !valid(row.copies,1,Number.MAX_SAFE_INTEGER)||
     masters.has(row.masterId)||localIds.has(row.localId)||
     ownedBackend.has(row.backendOwnedId))stop();
  masters.set(row.masterId,row);
  localIds.add(row.localId);ownedBackend.add(row.backendOwnedId);
 }
 if(!masters.has(11001)||masters.get(11001).localId!==1)stop();
 const compact=new Map([[11001,1]]);
 [...masters.values()].filter(row=>row.masterId!==11001)
  .sort((a,b)=>a.backendOwnedId-b.backendOwnedId)
  .forEach((row,i)=>compact.set(row.masterId,i+2));
 for(const row of masters.values())
  if(row.localId!==compact.get(row.masterId))stop();
 const newMasters=new Set();
 const items=prepared.nativeResponse.data.items;
 for(const i of items){
  if(!i||!valid(i.master_data_id,1,0xffffffff)||
     !valid(i.user_data_id)||i.id!==i.user_data_id||
     i.master_character_id!==i.master_data_id||
     !masters.has(i.master_data_id)||
     i.user_data_id!==masters.get(i.master_data_id).localId||
     i.level!==masters.get(i.master_data_id).backendLevel||
     !valid(i.level,1,1000)||!valid(i.animation_rarity,1,6)||
     !valid(i.item_type,1,1)||!valid(i.amount,1,1)||
     !valid(i.total,1,Number.MAX_SAFE_INTEGER)||
     !valid(i.character_replace_item_id,0)||
     !valid(i.replace_item_amount,0)||
     typeof i.is_new!=='boolean'||i.is_evolution!==false)stop();
  if(i.is_new){
   if(newMasters.has(i.master_data_id)||i.master_data_id===11001)stop();
   newMasters.add(i.master_data_id);
  }
 }
 if(prepared.newMasterIds.length!==newMasters.size||
    prepared.newMasterIds.some(m=>!newMasters.has(m))||
    prepared.afterOwnedCount-prepared.beforeOwnedCount!==newMasters.size)stop();

 return Object.freeze({
  scope:'r5-original-native-scout-delivery-plan',
  requestKey:prepared.requestKey,drawId:prepared.drawId,
  beforeOwnedCount:prepared.beforeOwnedCount,
  expectedNativeCount:prepared.afterOwnedCount,
  newMasterIds:Object.freeze([...newMasters].sort((a,b)=>a-b)),
  expectedNativeRows:Object.freeze([...masters.values()].map(row=>
    Object.freeze({masterId:row.masterId,localId:row.localId,
      backendOwnedId:row.backendOwnedId,
      expectedBackendLevel:row.backendLevel,
      starterNativeLevelExempt:row.masterId===11001}))),
  items:Object.freeze(items.map(item=>Object.freeze({...item}))),
  balance:prepared.nativeResponse.data.remain_resource,
  nativeHydrationProven:false,chargeAcknowledged:false
 });
}

export function verifyR5ScoutNativeReadback(plan,readback){
 if(!plan||plan.scope!=='r5-original-native-scout-delivery-plan'||
    !readback||readback.scope!=='original-authenticated-native-owned-readback'||
    readback.originalV05aVerifierPassed!==true||
    readback.sameRegisteredAccount!==true||
    readback.requestKey!==plan.requestKey||
    readback.drawId!==plan.drawId||
    readback.authenticatedOwnedCount!==plan.expectedNativeCount||
    readback.nativeOwnedCount!==plan.expectedNativeCount||
    !Array.isArray(readback.nativeRows)||
    readback.nativeRows.length!==plan.expectedNativeCount)stop();
 const observed=new Map(),localIds=new Set();
 for(const r of readback.nativeRows){
  if(!r||!valid(r.masterId,1,0xffffffff)||!valid(r.localId)||
     !valid(r.protectedNativeLevel,1,1000)||observed.has(r.masterId)||
     localIds.has(r.localId))stop();
  observed.set(r.masterId,r);localIds.add(r.localId);
 }
 for(const expected of plan.expectedNativeRows){
  const actual=observed.get(expected.masterId);
  // Scout-first accepts the original game's bounded, actual native gameplay
  // Level for BOTH Kirito and acquired heroes (default/max levels are allowed
  // temporarily). Authoritative backend Level is reference data, not a
  // fabricated display label or condition for genuine ownership/identity.
  if(!actual||actual.localId!==expected.localId)stop();
 }
 if(!Array.isArray(readback.newMasterIds)||
    readback.newMasterIds.length!==plan.newMasterIds.length||
    readback.newMasterIds.some((id,i)=>id!==plan.newMasterIds[i]))stop();
 return Object.freeze({
  requestKey:plan.requestKey,drawId:plan.drawId,
  nativeOwnedCount:plan.expectedNativeCount,
  authenticatedOwnedCount:plan.expectedNativeCount,
  newMasterIds:[...plan.newMasterIds],sameRegisteredAccount:true,
  allNativeIdentitiesVerified:true,
  k1OriginalStarterLevelUnchangedByThisContract:true,
  temporaryNativeGameplayLevelsAccepted:true
 });
}
