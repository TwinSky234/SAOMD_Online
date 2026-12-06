import {test} from 'node:test';
import assert from 'node:assert/strict';
import {planR5PartyChange as party,planR5FavoriteChange as favorite} from '../client/r5_formation_action_plan.mjs';
const c=id=>({masterId:id});
const profile=(rev=1,...ids)=>({scope:'r5-validated-in-process-owned-snapshot',
 originalV05aVerifierPassed:true,build:555,formationRevision:rev,count:ids.length,
 entries:ids.map(c)});
test('starter Kirito initially can remain in Party with authenticated revision1',()=>{
 const p=party(profile(1,11001),1,[{slot:1,character_id:11001}]);
 assert.equal(p.path,'/v1/party');assert.equal(p.method,'PUT');
 assert.deepEqual(p.body,{expected_revision:1,slots:[{slot:1,character_id:11001}]});
 assert.equal(p.dispatchImplemented,false);assert.equal(p.backendWritten,false);
});
test('earned Asuna can REPLACE starter without forced Kirito, then select her Favourite',()=>{
 const s=profile(3,11001,12001);
 const p=party(s,3,[{slot:1,character_id:12001}]);
 assert.deepEqual(p.body.slots,[{slot:1,character_id:12001}]);
 const f=favorite(s,3,12001);assert.equal(f.body.character_id,12001);
 assert.equal(f.requiresFreshOwnedProfileAfterSuccess,true);
});
test('Favourite may be cleared explicitly (not forced Kirito)',()=>{
 assert.equal(favorite(profile(2,11001,12001),2,null).body.character_id,null);
});
test('reject stale revision; client must refresh before next action',()=>{
 assert.throws(()=>party(profile(2,11001,12001),1,[{slot:1,character_id:12001}]),/revision/);
 assert.throws(()=>favorite(profile(2,11001,12001),1,12001),/revision/);
});
test('cannot assign a character from somebody else/offline 952',()=>{
 assert.throws(()=>party(profile(1,11001),1,[{slot:1,character_id:12001}]),/unowned/);
 assert.throws(()=>favorite(profile(1,11001),1,12001),/actually owned/);
});
test('require unique party slot, unique character, and slot1',()=>{
 const s=profile(1,11001,12001);
 assert.throws(()=>party(s,1,[{slot:2,character_id:11001}]),/first slot/);
 assert.throws(()=>party(s,1,[{slot:1,character_id:11001},{slot:1,character_id:12001}]),/duplicate/);
 assert.throws(()=>party(s,1,[{slot:1,character_id:11001},{slot:2,character_id:11001}]),/duplicate/);
});
test('no implicit token or backend credential is created by a plan',()=>{
 const p=party(profile(1,11001),1,[{slot:1,character_id:11001}]);
 assert.equal(JSON.stringify(p).includes('Authorization'),false);
 assert.equal(JSON.stringify(p).includes('token'),false);
 assert.ok(Object.isFrozen(p));assert.ok(Object.isFrozen(p.body));
});
