import test from 'node:test';
import assert from 'node:assert/strict';
import {resolveK2SingleStarter} from '../client/r5_k2_verified_starter_gate.mjs';

function frame(overrides={}){
 const s={
  scope:'r5-validated-in-process-owned-snapshot',
  originalV05aVerifierPassed:true,build:555,count:1,formationRevision:1,
  entries:[{masterId:11001,rarity:1,authoritativeLevel:1,backendOwnedId:17,copies:1}],
  party:[{slot:1,masterId:11001}],favoriteMasterId:11001
 };
 const snapshot={...s,...overrides};
 return {epoch:1,snapshot};
}
test('original-v0.5a singleton 1star Kirito Level1 and Party1 alone authorize native Level1',()=>{
 const source=frame();
 const chosen=resolveK2SingleStarter(source);
 assert.ok(chosen);
 assert.equal(chosen.level,1);
 assert.equal(chosen.masterId,11001);
 assert.equal(chosen.epoch,source.epoch);
 assert.strictEqual(chosen.snapshot,source.snapshot,'same identity checked again before actual setter');
 assert.ok(Object.isFrozen(chosen));
 assert.equal(chosen.originalV05aVerifierRequired,true);
});
test('missing original verification, duplicate 952 DummyDriver rows, wrong Party and stale bootstrap fail closed',()=>{
 for(const value of [
  null,{},frame({originalV05aVerifierPassed:false}),
  frame({scope:'dummy-offline-roster'}),frame({build:554}),frame({count:952}),
  frame({entries:[]}),frame({entries:[{masterId:11001,rarity:1,authoritativeLevel:1,
    backendOwnedId:17,copies:1},{masterId:11002,rarity:1,authoritativeLevel:1,
    backendOwnedId:18,copies:1}]}),
  frame({entries:[{masterId:11001,rarity:1,authoritativeLevel:70,backendOwnedId:17,copies:1}]}),
  frame({entries:[{masterId:11001,rarity:1,authoritativeLevel:2,backendOwnedId:17,copies:1}]}),
  frame({entries:[{masterId:11002,rarity:1,authoritativeLevel:1,backendOwnedId:17,copies:1}]}),
  frame({entries:[{masterId:11001,rarity:4,authoritativeLevel:1,backendOwnedId:17,copies:1}]}),
  frame({party:[{slot:1,masterId:11002}]}),
  frame({party:[{slot:2,masterId:11001}]}),
  frame({party:[]}),frame({formationRevision:0})
 ])assert.equal(resolveK2SingleStarter(value),null);
 const stale=frame();stale.epoch=0;assert.equal(resolveK2SingleStarter(stale),null);
});
test('backend-owned identity/copies must be valid and non-progressed account only',()=>{
 assert.equal(resolveK2SingleStarter(frame({entries:[{masterId:11001,rarity:1,
  authoritativeLevel:1,backendOwnedId:0,copies:1}]})),null);
 assert.equal(resolveK2SingleStarter(frame({entries:[{masterId:11001,rarity:1,
  authoritativeLevel:1,backendOwnedId:17,copies:0}]})),null);
});
