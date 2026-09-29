import {test} from 'node:test';
import assert from 'node:assert/strict';
import {R5_NATIVE_IDENTITY_DERIVATION as DERIVATION}
 from '../client/r5_native_identity_contract.mjs';
import {createR5NativeFormationCommitAdapter as connect}
 from '../client/r5_native_formation_commit_adapter.mjs';
const k=()=>({masterId:11001,backendOwnedId:68996,authoritativeLevel:1});
const a=()=>({masterId:12001,backendOwnedId:68997,authoritativeLevel:7});
const snap=(rev=3,leader=11001,favourite=11001)=>({
 scope:'r5-validated-in-process-owned-snapshot',build:555,
 originalV05aVerifierPassed:true,count:2,entries:[k(),a()],formationRevision:rev,
 party:[{slot:1,masterId:leader}],favoriteMasterId:favourite,
 nativeSaveModified:false,backendWritten:false,scoutEnabled:false,
 chargedDrawsEnabled:false
});
const native=()=>({scope:'r5-original-native-complete-identity-scan',
 build:555,complete:true,derivation:DERIVATION,count:3,
 rows:[
  {masterCharacterId:11001,localOwnedId:71,pointerKey:'k',pointerHandle:{}},
  {masterCharacterId:12001,localOwnedId:72,pointerKey:'a',pointerHandle:{}},
  {masterCharacterId:13001,localOwnedId:73,pointerKey:'unowned',pointerHandle:{}}
 ]});
const p=(epoch=13,rev=3,choice={slot:1,pointerKey:'a',localOwnedId:72})=>({
 kind:'explicit-native-party-confirm',epoch,revision:rev,slots:[choice]});
const f=(epoch=13,rev=3,choice={pointerKey:'a',localOwnedId:72})=>({
 kind:'explicit-native-favourite-confirm',epoch,revision:rev,choice});
function fixture({next=snap(4,12001,11001),writeResponse={ok:true},previous=snap()}={}){
 let frame={epoch:13,snapshot:previous},installation=9,refreshes=0,writes=[];
 let response=writeResponse,waitForPut=null;
 const adapter=connect({
  getVerifiedFrame:()=>frame,
  getCompleteNativeCapture:()=>native(),
  getInstallationSessionEpoch:()=>installation,
  authorizedPut:async request=>{
   writes.push(request);
   if(waitForPut)await waitForPut;
   return response;
  },
  refreshAndVerify:async stableInstallationEpoch=>{
   assert.equal(stableInstallationEpoch,installation);
   refreshes++;
   // The original v0.5a verifier ALWAYS advances its own generation while
   // the installation/login session stays stable across this successful PUT.
   frame={epoch:frame.epoch+1,snapshot:next};
   return frame.snapshot;
  }
 });
 return {adapter,writes,get frame(){return frame;},get refreshes(){return refreshes;},
  setNext:v=>{next=v;},setResponse:v=>{response=v;},
  setInstallation:v=>{installation=v;},setWait:v=>{waitForPut=v;},
  setFrame:v=>{frame=v;}
 };
}
test('construction and preview do not write backend/save or force Kirito into Party',()=>{
 const h=fixture(),adapter=h.adapter;
 assert.equal(h.writes.length,0);
 const plan=adapter.previewNativePartyConfirmation(p());
 assert.equal(plan.body.slots[0].character_id,12001);
 assert.equal(plan.backendWritten,false);
 assert.equal(h.writes.length,0);
 assert.equal(adapter.status().actualAndroidClickHookInstalled,false);
 assert.equal(adapter.status().sourceTransportPortsConnected,true);
});
test('explicit native Asuna Party confirmation goes through ONE authenticated revisioned PUT and freshly verified profile',async()=>{
 const h=fixture(),result=await h.adapter.submitNativePartyConfirmation(p());
 assert.equal(result.committed,true);assert.equal(h.writes.length,1);
 assert.equal(h.writes[0].method,'PUT');assert.equal(h.writes[0].path,'/v1/party');
 assert.deepEqual(h.writes[0].body,{expected_revision:3,
  slots:[{slot:1,character_id:12001}]});
 assert.equal(h.writes[0].expectedSessionEpoch,9);
 assert.equal(h.refreshes,1);
 assert.equal(h.frame.epoch,14,'original verifier generation changes across refresh');
 assert.equal(result.currentFormationRevision,4);
 assert.equal(result.snapshot.party[0].masterId,12001);
 assert.equal(result.snapshot.entries.some(e=>e.masterId===11001),true,
  'Kirito stays owned after Asuna replaces him in Party');
 assert.equal(result.nativeSaveModified,false);assert.equal(result.scoutEnabled,false);
});
test('Favourite can change to earned Asuna using native local72, master12001 only in request',async()=>{
 const h=fixture({next:snap(4,11001,12001)});
 const result=await h.adapter.submitNativeFavouriteConfirmation(f());
 assert.equal(result.committed,true);
 assert.equal(h.writes.length,1);
 assert.deepEqual(h.writes[0].body,{expected_revision:3,character_id:12001});
 assert.equal(h.writes[0].path,'/v1/favorite');
 assert.equal(JSON.stringify(h.writes[0]).includes('pointerKey'),false);
 assert.equal(result.snapshot.favoriteMasterId,12001);
});
test('explicitly clearing Favourite never reassigns starter automatically',async()=>{
 const h=fixture({next:snap(4,11001,null)});
 const result=await h.adapter.submitNativeFavouriteConfirmation(f(13,3,null));
 assert.equal(result.committed,true);
 assert.equal(h.writes[0].body.character_id,null);
 assert.equal(result.snapshot.favoriteMasterId,null);
});
test('unowned generated DummyDriver or local/master ID confusion is refused BEFORE backend write',async()=>{
 const h=fixture();
 await assert.rejects(h.adapter.submitNativePartyConfirmation(p(13,3,
  {slot:1,pointerKey:'unowned',localOwnedId:73})),/not match this account/);
 await assert.rejects(h.adapter.submitNativePartyConfirmation(p(13,3,
  {slot:1,pointerKey:'a',localOwnedId:12001})),/not match this account/);
 assert.equal(h.writes.length,0);assert.equal(h.refreshes,0);
});
test('stale original verification epoch or formation revision rejects explicit UI confirmation',async()=>{
 const h=fixture();
 await assert.rejects(h.adapter.submitNativePartyConfirmation(p(12,3)),/stale/);
 await assert.rejects(h.adapter.submitNativeFavouriteConfirmation(f(13,2)),/stale/);
 assert.equal(h.writes.length,0);
});
test('older original native UI confirmation never writes after a same-installation profile refresh',async()=>{
 const h=fixture();
 h.setFrame({epoch:14,snapshot:snap(4,11001,11001)});
 await assert.rejects(h.adapter.submitNativePartyConfirmation(p(13,3)),/stale/);
 assert.equal(h.writes.length,0);
});
test('server-rejected or uncertain transaction NEVER auto-retries; must re-read current authoritative profile',async()=>{
 const h=fixture({writeResponse:{ok:false},next:snap(3)});
 await assert.rejects(h.adapter.submitNativePartyConfirmation(p()),/not confirmed/);
 assert.equal(h.writes.length,1);assert.equal(h.adapter.status().recoveryRequired,true);
 await assert.rejects(h.adapter.submitNativePartyConfirmation(p()),/recovery/);
 assert.equal(h.writes.length,1);
 assert.equal((await h.adapter.recoverFromUncertainOutcome()).recoveryRequired,false);
 assert.equal(h.refreshes,1);assert.equal(h.writes.length,1);
});
test('post-PUT refetch mismatch blocks confirmation instead of displaying Asuna Party falsely',async()=>{
 const h=fixture({next:snap(4,11001,11001)});
 await assert.rejects(h.adapter.submitNativePartyConfirmation(p()),/differs/);
 assert.equal(h.adapter.status().recoveryRequired,true);
});
test('changing login INSTALLATION session while async backend request is in flight is rejected',async()=>{
 const h=fixture();
 let unblock;h.setWait(new Promise(resolve=>{unblock=resolve;}));
 const pending=h.adapter.submitNativePartyConfirmation(p());
 await Promise.resolve();h.setInstallation(10);unblock();
 await assert.rejects(pending,/session changed/);
 assert.equal(h.writes.length,1);
 assert.equal(h.adapter.status().recoveryRequired,true);
});
test('another native confirmation cannot dispatch while a previous authorized write is in flight',async()=>{
 const h=fixture();
 let unblock;h.setWait(new Promise(resolve=>{unblock=resolve;}));
 const pending=h.adapter.submitNativePartyConfirmation(p());
 await Promise.resolve();
 await assert.rejects(h.adapter.submitNativeFavouriteConfirmation(f()),/active|remains/);
 unblock();await pending;assert.equal(h.writes.length,1);
});
