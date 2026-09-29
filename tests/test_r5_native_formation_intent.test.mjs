import {test} from 'node:test';
import assert from 'node:assert/strict';
import {R5_NATIVE_IDENTITY_DERIVATION as DERIVATION} from '../client/r5_native_identity_contract.mjs';
import {planR5NativePartyConfirmation as party,planR5NativeFavouriteConfirmation as favorite}
 from '../client/r5_native_formation_intent.mjs';
const owned=(master,backend,level)=>({masterId:master,backendOwnedId:backend,
 authoritativeLevel:level,rarity:1,copies:1,name:'original character',sprite_image:'original'});
const snapshot=(...entries)=>({scope:'r5-validated-in-process-owned-snapshot',build:555,
 originalV05aVerifierPassed:true,count:entries.length,entries,
 formationRevision:3,party:[{slot:1,masterId:entries[0].masterId}],
 favoriteMasterId:entries[0].masterId,nativeSaveModified:false,
 backendWritten:false,scoutEnabled:false,chargedDrawsEnabled:false});
const row=(local,master,key)=>({localOwnedId:local,masterCharacterId:master,
 pointerKey:key,pointerHandle:{key}});
const capture=(...rows)=>({scope:'r5-original-native-complete-identity-scan',
 build:555,complete:true,derivation:DERIVATION,count:rows.length,rows});
const k=()=>owned(11001,68996,1),a=()=>owned(12001,68997,7);
const cap=()=>capture(row(71,11001,'native-k'),row(72,12001,'native-a'),
 row(82,13001,'dummy-unowned'));
const frame=(...entries)=>({epoch:7,snapshot:snapshot(...entries)});
const event=(type,key,value)=>({kind:type,epoch:7,revision:3,[key]:value});
const choice=(slot,localOwnedId,pointerKey)=>({slot,localOwnedId,pointerKey});
test('starter native original local71 maps ONLY to actual server master11001',()=>{
 const f=frame(k()),p=party(f,cap(),event('explicit-native-party-confirm','slots',
 [choice(1,71,'native-k')]),()=>f);
 assert.equal(p.path,'/v1/party');assert.equal(p.method,'PUT');
 assert.deepEqual(p.body,{expected_revision:3,slots:[{slot:1,character_id:11001}]});
 assert.equal(p.nativeInputWasTranslatedToCatalogueMaster,true);
 assert.equal(p.authorizedPutDispatched,false);assert.equal(p.backendWritten,false);
 assert.equal(p.nativeSaveModified,false);assert.equal(p.actualAndroidButtonHookInstalled,false);
 assert.doesNotMatch(JSON.stringify(p),/native-k|native-a|68996|71/);
});
test('later legitimately earned Asuna can replace Kirito in Party1 without losing inventory ownership',()=>{
 const f=frame(k(),a());
 const p=party(f,cap(),event('explicit-native-party-confirm','slots',
  [choice(1,72,'native-a')]),()=>f);
 assert.deepEqual(p.body.slots,[{slot:1,character_id:12001}]);
 assert.equal(f.snapshot.entries.length,2);
 assert.ok(f.snapshot.entries.some(row=>row.masterId===11001));
});
test('Party may explicitly retain starter Kirito in another slot while Asuna becomes leader',()=>{
 const f=frame(k(),a()),p=party(f,cap(),event('explicit-native-party-confirm','slots',
  [choice(2,71,'native-k'),choice(1,72,'native-a')]),()=>f);
 assert.deepEqual(p.body.slots,[{slot:1,character_id:12001},{slot:2,character_id:11001}]);
});
test('native Favourite changes to earned character using authenticated master, never local ID72',()=>{
 const f=frame(k(),a());
 const p=favorite(f,cap(),event('explicit-native-favourite-confirm','choice',
  {pointerKey:'native-a',localOwnedId:72}),()=>f);
 assert.equal(p.path,'/v1/favorite');
 assert.deepEqual(p.body,{expected_revision:3,character_id:12001});
 assert.equal(p.authorizedPutDispatched,false);
});
test('native Favourite can be explicitly cleared without resetting to default Kirito',()=>{
 const f=frame(k());
 const p=favorite(f,cap(),event('explicit-native-favourite-confirm','choice',null),()=>f);
 assert.equal(p.body.character_id,null);
 assert.equal(p.requiresFreshOwnedProfileAfterSuccess,true);
});
test('offline DummyDriver character pointer is not an account-owned character',()=>{
 const f=frame(k());
 assert.throws(()=>party(f,cap(),event('explicit-native-party-confirm','slots',
  [choice(1,82,'dummy-unowned')]),()=>f),/does not match this account/);
 assert.throws(()=>favorite(f,cap(),event('explicit-native-favourite-confirm','choice',
  {pointerKey:'dummy-unowned',localOwnedId:82}),()=>f),/does not match this account/);
});
test('forged master or backend item IDs in an event cannot impersonate original local ID',()=>{
 const f=frame(k(),a());
 assert.throws(()=>party(f,cap(),event('explicit-native-party-confirm','slots',
  [{slot:1,localOwnedId:11001,pointerKey:'native-k'}]),()=>f),/does not match this account/);
 assert.throws(()=>favorite(f,cap(),event('explicit-native-favourite-confirm','choice',
  {pointerKey:'native-k',localOwnedId:68996}),()=>f),/does not match this account/);
 assert.throws(()=>favorite(f,cap(),event('explicit-native-favourite-confirm','choice',
  {pointerKey:'native-k',localOwnedId:71,character_id:12001}),()=>f),/malformed/);
});
test('stale epoch or formation revision cannot become a backend PUT plan',()=>{
 const f=frame(k());
 assert.throws(()=>party(f,cap(),{...event('explicit-native-party-confirm','slots',
  [choice(1,71,'native-k')]),epoch:6},()=>f),/stale/);
 assert.throws(()=>party(f,cap(),{...event('explicit-native-party-confirm','slots',
  [choice(1,71,'native-k')]),revision:2},()=>f),/stale/);
 assert.throws(()=>favorite(f,cap(),event('explicit-native-favourite-confirm','choice',null),
  ()=>({...f,epoch:8})),/account changed/);
});
test('backend identity changing DURING native-choice translation aborts before any dispatch',()=>{
 const f=frame(k(),a());let current=f;
 const second={epoch:8,snapshot:snapshot(k())};
 const selected={slot:1,localOwnedId:72,
  get pointerKey(){current=second;return 'native-a';}};
 assert.throws(()=>party(f,cap(),event('explicit-native-party-confirm','slots',
  [selected]),()=>current),/account changed while translating/);
});
test('duplicate selected Party member, slot and missing slot1 fail closed',()=>{
 const f=frame(k(),a());
 for(const slots of [
  [choice(1,71,'native-k'),choice(2,71,'native-k')],
  [choice(1,71,'native-k'),choice(1,72,'native-a')],
  [choice(2,71,'native-k')]])
  assert.throws(()=>party(f,cap(),event('explicit-native-party-confirm','slots',slots),
   ()=>f),/duplicate|first (?:member|slot)/i);
});
test('incomplete original native scan or missing earned native model requires hydration',()=>{
 const f=frame(k(),a()),bad=capture(row(71,11001,'native-k'));
 assert.throws(()=>party(f,bad,event('explicit-native-party-confirm','slots',
  [choice(1,71,'native-k')]),()=>f),/hydration required/);
 assert.throws(()=>party(f,{...cap(),complete:false},
  event('explicit-native-party-confirm','slots',[choice(1,71,'native-k')]),()=>f),/provenance/);
});
test('startup creates no request; confirmation carries no credential or actual networking capability',()=>{
 const f=frame(k(),a());const before=JSON.stringify(f.snapshot);
 const p=party(f,cap(),event('explicit-native-party-confirm','slots',
  [choice(1,72,'native-a')]),()=>f);
 assert.equal(JSON.stringify(f.snapshot),before);
 assert.equal(p.requiresTrustedCurrentSessionTransport,true);
 assert.equal(p.scoutEnabled,false);
 assert.equal(p.body.slots[0].character_id,12001);
 assert.ok(Object.isFrozen(p));assert.ok(Object.isFrozen(p.body));
 assert.equal(JSON.stringify(p).includes('Bearer'),false);
});
