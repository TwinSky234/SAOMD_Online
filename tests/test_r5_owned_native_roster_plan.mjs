import test from 'node:test';
import assert from 'node:assert/strict';
import {planOwnedNativeRoster} from '../client/r5_owned_native_roster_plan.mjs';
const sample = () => ({scope:'r5-validated-in-process-owned-snapshot',
  originalV05aVerifierPassed:true,build:555,formationRevision:2,count:2,
  entries:[{masterId:11001,backendOwnedId:4,authoritativeLevel:1,rarity:1},
    {masterId:64002,backendOwnedId:9,authoritativeLevel:85,rarity:4}],
  party:[{slot:1,masterId:11001},{slot:2,masterId:64002}],
  favoriteMasterId:64002});
test('fresh starter only, Level 1, no offline dummy expansion',()=>{
 const s=sample(); s.entries=s.entries.slice(0,1);s.party=s.party.slice(0,1);
 s.favoriteMasterId=null;s.count=1;
 const p=planOwnedNativeRoster(s);
 assert.equal(p.expectedNativeCount,1);
 assert.deepEqual(p.entries.map(e=>[e.localId,e.masterId,e.level]),[[1,11001,1]]);
 assert.equal(p.nativeApplied,false);
});
test('progressed owned character retains authoritative level and party identity',()=>{
 const p=planOwnedNativeRoster(sample());
 assert.deepEqual(p.entries.map(e=>[e.localId,e.masterId,e.level]),
   [[1,11001,1],[2,64002,85]]);
 assert.deepEqual(p.party,[{slot:1,localId:1},{slot:2,localId:2}]);
 assert.equal(p.favoriteLocalId,2);
 assert.ok(Object.isFrozen(p.entries));
});
test('reject unverified, duplicate, inconsistent, or unowned references',()=>{
 const mutate=[
 s=>{s.originalV05aVerifierPassed=false},
 s=>{s.entries[1].masterId=11001},
 s=>{s.entries[1].backendOwnedId=4},
 s=>{s.count=952},
 s=>{s.party[1].masterId=99999},
 s=>{s.favoriteMasterId=99999},
 s=>{s.party[0].slot=2},
 s=>{s.entries[0].authoritativeLevel=0},
 s=>{s.entries[1].authoritativeLevel=70.5},
 s=>{s.entries[0].masterId=33333},
 s=>{s.entries[1].backendOwnedId=0x80000000}
 ];
 for(const fn of mutate){const s=sample();fn(s);
  assert.throws(()=>planOwnedNativeRoster(s),/rejected/);}
});

test('local identities stable under profile inventory reorder and later Scout ownership',()=>{
 const s=sample(), normal=planOwnedNativeRoster(s);
 s.entries.reverse();
 const changed=planOwnedNativeRoster(s);
 const idFor=(p,id)=>p.entries.find(e=>e.masterId===id).localId;
 assert.equal(idFor(normal,11001),idFor(changed,11001));
 assert.equal(idFor(normal,64002),idFor(changed,64002));
 s.entries.push({masterId:64003,backendOwnedId:12,authoritativeLevel:1,rarity:4});
 s.count=3;
 const grown=planOwnedNativeRoster(s);
 assert.equal(idFor(grown,64002),2);
 assert.equal(idFor(grown,64003),3);
 assert.equal(grown.expectedNativeCount,3);
});
