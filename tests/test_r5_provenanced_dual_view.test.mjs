import assert from 'node:assert/strict';import {test} from 'node:test';
import {composeR5ProvenancedDualView as view} from '../client/r5_provenanced_dual_view.mjs';
import {R5_NATIVE_IDENTITY_DERIVATION as DERIVATION} from '../client/r5_native_identity_contract.mjs';
const own=(master,id,level)=>({masterId:master,backendOwnedId:id,authoritativeLevel:level,
  rarity:1,copies:1,name:'Card '+master,sprite_image:'original_asset'});
const snap=(...members)=>({scope:'r5-validated-in-process-owned-snapshot',build:555,
 originalV05aVerifierPassed:true,count:members.length,entries:members,formationRevision:1,
 party:[{slot:1,masterId:members[0].masterId}],favoriteMasterId:members[0].masterId,
 nativeSaveModified:false,backendWritten:false,scoutEnabled:false,chargedDrawsEnabled:false});
const item=(local,master,key)=>({localOwnedId:local,masterCharacterId:master,
 pointerKey:key,pointerHandle:{key}});
const captured=(...rows)=>({scope:'r5-original-native-complete-identity-scan',build:555,
 complete:true,derivation:DERIVATION,count:rows.length,rows});
test('full owned inventory ONE Kirito local71/master11001/level1; eligible screen can be EMPTY',()=>{
 const out=view(snap(own(11001,68996,1)),captured(item(71,11001,'kirito'),item(72,12001,'not-owned')),[]);
 assert.equal(out.ownedInventoryCount,1);assert.equal(out.eligibleMemberSelectionCount,0);
 assert.equal(out.inventory[0].masterId,11001);assert.equal(out.inventory[0].authoritativeDisplayLevel,1);
 assert.equal(out.nativeOwnedIdentityMap[0].localOwnedId,71);assert.equal(out.nativeLocalIdIsMasterId,false);
});
test('earned Asuna appears in permanent inventory and selection in ORIGINAL native order',()=>{
 const s=snap(own(11001,68996,1),own(12001,68997,7));s.party=[{slot:1,masterId:11001}];
 const out=view(s,captured(item(71,11001,'k'),item(73,12001,'a'),item(70,13001,'u')),['u','a']);
 assert.equal(out.ownedInventoryCount,2);assert.deepEqual(out.eligibleMemberSelection.map(x=>x.masterId),[12001]);
 assert.equal(out.eligibleMemberSelection[0].authoritativeDisplayLevel,7);
 assert.equal(out.inventory[0].masterId,11001);
});
test('the UI cannot invent an eligible native pointer or duplicate an eligible entry',()=>{
 const s=snap(own(11001,68996,1)),c=captured(item(71,11001,'k'));
 assert.throws(()=>view(s,c,['made-up-pointer']),/missing from complete/);
 assert.throws(()=>view(s,c,['k','k']),/oversized|duplicated/);
});
test('historical local owned ID treated as catalogue master fails CLOSED',()=>{
 assert.throws(()=>view(snap(own(11001,68996,1)),captured(item(71,71,'k')),[]),/hydration required/);
});
test('unverified same-account snapshot never exposes original 952',()=>{
 const s=snap(own(11001,68996,1));s.originalV05aVerifierPassed=false;
 assert.throws(()=>view(s,captured(item(71,11001,'k')),[]),/authenticated/);
});
