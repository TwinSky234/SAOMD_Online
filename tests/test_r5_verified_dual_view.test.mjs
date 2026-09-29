import assert from 'node:assert/strict';
import {test} from 'node:test';
import {buildR5VerifiedDualView as view} from '../client/r5_verified_dual_view.mjs';
const c=(m,b,l)=>({masterId:m,backendOwnedId:b,authoritativeLevel:l,rarity:1,copies:1,name:'Character '+m,sprite_image:'asset'});
const s=(...entries)=>({scope:'r5-validated-in-process-owned-snapshot',build:555,
 originalV05aVerifierPassed:true,count:entries.length,entries,
 party:[{slot:1,masterId:entries[0].masterId}],favoriteMasterId:entries[0].masterId,
 formationRevision:1,nativeSaveModified:false,backendWritten:false,scoutEnabled:false,chargedDrawsEnabled:false});
const r=(m,key)=>({masterId:m,pointerKey:key,pointerHandle:{key}});
const global=()=>[r(11001,'k'),...Array.from({length:951},(_,i)=>r(200000+i,'u'+i))];
test('new account sees inventory count1 of original 952; authoritative Kirito Level1',()=>{
 const a=global(),input=JSON.stringify(a),v=view(s(c(11001,68996,1)),a,[r(11001,'k'),r(200002,'u2')]);
 assert.equal(v.inventoryCount,1);assert.equal(v.eligibleSelectionCount,1);
 assert.equal(v.excludedUnownedGlobalCount,951);assert.equal(v.inventory[0].authoritativeDisplayLevel,1);
 assert.deepEqual(v.eligibleSelection.map(x=>x.masterId),[11001]);assert.equal(JSON.stringify(a),input);
});
test('Kirito is in inventory even when already in party and ineligible for selector',()=>{
 const a=global(),v=view(s(c(11001,68996,1)),a,[r(200001,'u1')]);
 assert.equal(v.inventoryCount,1);assert.equal(v.eligibleSelectionCount,0);
 assert.equal(v.inventory[0].masterId,11001);assert.equal(v.party[0].masterId,11001);
});
test('after earned Asuna there are two owned, but local eligibility may show only Asuna',()=>{
 const a=[r(11001,'k'),r(12001,'a'),r(30001,'u')],snapshot=s(c(11001,68996,1),c(12001,68997,7));
 snapshot.party=[{slot:1,masterId:12001}];snapshot.favoriteMasterId=12001;snapshot.formationRevision=2;
 const v=view(snapshot,a,[r(11001,'k'),r(30001,'u')]);
 assert.deepEqual(v.inventory.map(x=>x.masterId),[11001,12001]);
 assert.deepEqual(v.eligibleSelection.map(x=>x.masterId),[11001]);
 assert.equal(v.party[0].masterId,12001);assert.equal(v.favoriteMasterId,12001);
});
test('native selector sorting/filtering is kept, never replaced with server inventory order',()=>{
 const a=[r(11001,'k'),r(12001,'a'),r(12002,'a2')],snap=s(c(11001,68996,1),c(12001,68997,7),c(12002,68998,3));
 const v=view(snap,a,[r(12002,'a2'),r(12001,'a'),r(11001,'k')]);
 assert.deepEqual(v.eligibleSelection.map(x=>x.masterId),[12002,12001,11001]);
});
test('owner absence from global native roster requires proper future hydration, not silently losing a card',()=>{
 const snap=s(c(11001,68996,1),c(99999,68997,7));
 assert.throws(()=>view(snap,global(),[]),/hydration required/);
});
test('reject selector with a pointer absent from native global or mislabelled',()=>{
 const a=global(),snap=s(c(11001,68996,1));
 assert.throws(()=>view(snap,a,[r(11001,'forged')]),/original global/);
 assert.throws(()=>view(snap,a,[r(13001,'k')]),/original global/);
});
test('reject duplicated owned master among original native objects and duplicate opaque keys',()=>{
 const snap=s(c(11001,68996,1));
 assert.throws(()=>view(snap,[r(11001,'k'),r(11001,'k2')],[]),/ambiguous native/);
 assert.throws(()=>view(snap,[r(11001,'k'),r(13001,'k')],[]),/duplicated original/);
});
test('reject malformed/duplicated eligible source rather than silently presenting an invalid row',()=>{
 const snap=s(c(11001,68996,1)),a=global();
 assert.throws(()=>view(snap,a,[r(11001,'k'),r(11001,'k')]),/eligible scene/);
 assert.throws(()=>view(snap,a,[{masterId:11001,pointerKey:'missing'}]),/eligible scene/);
});
test('fail closed for absent verifier, incomplete owner count or absent leader',()=>{
 const a=global(),snap=s(c(11001,68996,1));
 assert.throws(()=>view({...snap,originalV05aVerifierPassed:false},a,[]),/authenticated/);
 assert.throws(()=>view({...snap,count:952},a,[]),/authenticated/);
 assert.throws(()=>view({...snap,party:[]},a,[]),/authenticated/);
});
test('result is immutable; backend/Scout/native save and actual UI remain untouched',()=>{
 const v=view(s(c(11001,68996,1)),global(),[]);
 assert.ok(Object.isFrozen(v));assert.ok(Object.isFrozen(v.inventory));
 assert.ok(Object.isFrozen(v.inventory[0]));assert.ok(Object.isFrozen(v.eligibleSelection));
 for(const f of ['sourceGlobalVectorModified','originalCharacterObjectsModified',
                  'nativeSaveModified','backendWritten','scoutEnabled','nativeUiInstalled',
                  'actualLevelRenderingInstalled','actualCountRenderingInstalled'])
   assert.equal(v[f],false,f);
});
