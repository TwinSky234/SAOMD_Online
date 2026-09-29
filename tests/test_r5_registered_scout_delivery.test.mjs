import test from 'node:test';
import assert from 'node:assert/strict';
import {prepareR5ScoutNativeDelivery,verifyR5ScoutNativeReadback} from '../client/r5_registered_scout_delivery.mjs';

const item=(master,id,level,{isNew=true,total=1}={})=>({
 master_data_id:master,user_data_id:id,id,master_character_id:master,level,
 character_replace_item_id:isNew?0:2003,item_type:1,amount:1,total,
 animation_rarity:4,replace_item_amount:isNew?0:50,is_new:isNew,
 is_evolution:false
});
function after({duplicate=false}={}){
 const rows=[{masterId:11001,localId:1,backendOwnedId:5,backendLevel:1,copies:1},
  {masterId:12001,localId:9,backendOwnedId:9,backendLevel:70,copies:duplicate?2:1}];
 return {
  scope:'registered-scout-acquisition-reconciled',version:1,build:555,
  requestKey:'scout_abc123456',drawId:'draw-new-asuna',
  beforeOwnedCount:duplicate?2:1,afterOwnedCount:2,
  offlineDummyDriverMergeUsed:false,nativeRosterActuallyHydrated:false,
  nativeDrawDeliveryAcknowledged:false,
  originalKiritoNativeLevelPolicy:'retain-existing-k1-level70-baseline',
  newMasterIds:duplicate?[]:[12001],
  nativeOwnedPlan:rows,
  nativeResponse:{data:{items:[item(12001,9,70,{isNew:!duplicate,total:duplicate?2:1})],
   remain_resource:975}}
 };
}
function readback(p,starterLevel=70){
 return {scope:'original-authenticated-native-owned-readback',
  originalV05aVerifierPassed:true,sameRegisteredAccount:true,
  requestKey:p.requestKey,drawId:p.drawId,
  authenticatedOwnedCount:2,nativeOwnedCount:2,
  newMasterIds:[...p.newMasterIds],
  nativeRows:[{masterId:11001,localId:1,protectedNativeLevel:starterLevel},
   {masterId:12001,localId:9,protectedNativeLevel:70}]};
}
test('newly pulled Asuna is eligible for the original native Scout result without offline ID lookup',()=>{
 const p=prepareR5ScoutNativeDelivery(after());
 assert.equal(p.items[0].user_data_id,9);
 assert.equal(p.items[0].master_data_id,12001);
 assert.deepEqual(p.newMasterIds,[12001]);
 assert.equal(p.expectedNativeCount,2);
 const accepted=verifyR5ScoutNativeReadback(p,readback(p,70));
 assert.equal(accepted.allNativeIdentitiesVerified,true);
 assert.equal(accepted.nativeOwnedCount,2);
});
test('a registered LV1 backend starter may remain the original native LV70 or progress without masking',()=>{
 const p=prepareR5ScoutNativeDelivery(after());
 assert.equal(verifyR5ScoutNativeReadback(p,readback(p,71)).allNativeIdentitiesVerified,true);
});
test('original acquired default/max native Level may temporarily differ from backend, but identity must match',()=>{
 const p=prepareR5ScoutNativeDelivery(after());
 const r=readback(p);
 r.nativeRows[1].protectedNativeLevel=100;
 assert.equal(verifyR5ScoutNativeReadback(p,r).temporaryNativeGameplayLevelsAccepted,true);
});

test('duplicate pulled character increases copies but does not append a second owned entry',()=>{
 const p=prepareR5ScoutNativeDelivery(after({duplicate:true}));
 assert.equal(p.beforeOwnedCount,2);
 assert.equal(p.expectedNativeCount,2);
 assert.deepEqual(p.newMasterIds,[]);
 assert.equal(p.items[0].is_new,false);
 assert.equal(verifyR5ScoutNativeReadback(p,readback(p)).nativeOwnedCount,2);
});
test('reject unowned/offline 952 and forged newness',()=>{
 const p=after();p.afterOwnedCount=952;
 assert.throws(()=>prepareR5ScoutNativeDelivery(p),/rejected/);
 const q=after();q.nativeResponse.data.items[0].user_data_id=71;
 assert.throws(()=>prepareR5ScoutNativeDelivery(q),/rejected/);
 const w=after();w.newMasterIds=[];
 assert.throws(()=>prepareR5ScoutNativeDelivery(w),/rejected/);
});
test('fail closed on absent acquired native model, wrong identity and account without acknowledging draw',()=>{
 const p=prepareR5ScoutNativeDelivery(after());
 for(const mutation of [
  r=>{r.nativeRows.pop();r.nativeOwnedCount=1;},
  r=>{r.nativeRows[1].localId=71;},
  r=>{r.nativeRows[1].protectedNativeLevel=0;},
  r=>{r.originalV05aVerifierPassed=false;},
  r=>{r.sameRegisteredAccount=false;},
  r=>{r.nativeRows.push({masterId:77777,localId:77777,protectedNativeLevel:1});r.nativeOwnedCount=3;}
 ]){
  const receipt=readback(p);
  mutation(receipt);
  assert.throws(()=>verifyR5ScoutNativeReadback(p,receipt),/rejected/);
 }
});
