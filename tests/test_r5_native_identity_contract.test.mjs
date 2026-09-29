import assert from 'node:assert/strict';
import {test} from 'node:test';
import {bindR5NativeIdentities as bind,R5_NATIVE_IDENTITY_DERIVATION as DERIVATION}
 from '../client/r5_native_identity_contract.mjs';
const c=(master,owned=68996,level=1)=>({masterId:master,backendOwnedId:owned,authoritativeLevel:level});
const snapshot=(...entries)=>({scope:'r5-validated-in-process-owned-snapshot',build:555,
 originalV05aVerifierPassed:true,count:entries.length,formationRevision:1,entries,
 nativeSaveModified:false,backendWritten:false,scoutEnabled:false});
const row=(local,master,key)=>({localOwnedId:local,masterCharacterId:master,
 pointerKey:key,pointerHandle:{key}});
const scan=(...rows)=>({scope:'r5-original-native-complete-identity-scan',build:555,
 complete:true,derivation:DERIVATION,count:rows.length,rows});
test('Kirito native LOCAL id71 resolves to MASTER11001 and SERVER level1',()=>{
 const r=bind(snapshot(c(11001)),scan(row(71,11001,'kirito'),row(72,12001,'other')));
 assert.equal(r.ownedCount,1);assert.equal(r.originalNativeCount,2);
 assert.equal(r.ownedNativeRows[0].localOwnedId,71);
 assert.equal(r.ownedNativeRows[0].masterId,11001);
 assert.equal(r.ownedNativeRows[0].backendOwnedId,68996);
 assert.equal(r.ownedNativeRows[0].authoritativeLevel,1);
 assert.equal(r.excludedUnownedCount,1);
});
test('cannot use local-owned ID71 AS master11001',()=>{
 assert.throws(()=>bind(snapshot(c(11001)),scan(row(71,71,'kirito'))),/hydration required/);
});
test('complete 952 generated identities map ONE starter without claiming ownership of others',()=>{
 const rows=[row(71,11001,'kirito')];
 for(let i=1;i<=951;i++)rows.push(row(i>=71?i+71:i,200000+i,'unowned'+i));
 const r=bind(snapshot(c(11001)),scan(...rows));
 assert.equal(r.originalNativeCount,952);assert.equal(r.ownedCount,1);
 assert.equal(r.excludedUnownedCount,951);
});
test('legitimate second earned master maps to distinct local ID and server level',()=>{
 const r=bind(snapshot(c(11001),c(12001,68997,7)),
   scan(row(71,11001,'k'),row(73,12001,'a')));
 assert.deepEqual(r.ownedNativeRows.map(x=>x.localOwnedId),[71,73]);
 assert.deepEqual(r.ownedNativeRows.map(x=>x.authoritativeLevel),[1,7]);
});
test('missing newly earned master REQUIRES hydration, never silently hidden',()=>{
 assert.throws(()=>bind(snapshot(c(11001),c(99999,68997,7)),
  scan(row(71,11001,'k'))),/hydration required/);
});
test('reject duplicate local IDs, duplicate masters, duplicate pointers',()=>{
 for(const rows of [
  [row(71,11001,'k'),row(71,12001,'a')],
  [row(71,11001,'k'),row(72,11001,'a')],
  [row(71,11001,'k'),row(72,12001,'k')]])
  assert.throws(()=>bind(snapshot(c(11001)),scan(...rows)),/invalid or duplicate/);
});
test('reject missing or forged identity-derivation provenance',()=>{
 const original=scan(row(71,11001,'k'));
 assert.throws(()=>bind(snapshot(c(11001)),{...original,derivation:'master=object+0x10'}),/provenance/);
 assert.throws(()=>bind(snapshot(c(11001)),{...original,complete:false}),/provenance/);
});
test('do not confuse backend-owned ID68996 with native local ID71',()=>{
 const r=bind(snapshot(c(11001)),scan(row(71,11001,'k')));
 assert.notEqual(r.ownedNativeRows[0].backendOwnedId,r.ownedNativeRows[0].localOwnedId);
});
test('nothing alters original memory, save, backend, or Scout',()=>{
 const source=scan(row(71,11001,'k')),prior=JSON.stringify(source);
 const r=bind(snapshot(c(11001)),source);
 assert.equal(JSON.stringify(source),prior);
 for(const flag of ['sourceGlobalVectorModified','originalCharacterObjectsModified',
  'nativeSaveModified','backendWritten','scoutEnabled','nativeLevelRenderingInstalled'])
  assert.equal(r[flag],false);
 assert.ok(Object.isFrozen(r));assert.ok(Object.isFrozen(r.ownedNativeRows[0]));
});
