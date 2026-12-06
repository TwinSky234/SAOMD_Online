import {test} from 'node:test';
import assert from 'node:assert/strict';
import {createR5FormationController} from '../client/r5_formation_controller.mjs';
const snap=(rev=1,leader=11001,favourite=11001)=>({
 scope:'r5-validated-in-process-owned-snapshot',build:555,
 originalV05aVerifierPassed:true,count:2,
 entries:[{masterId:11001},{masterId:12001}],
 party:[{slot:1,masterId:leader}],favoriteMasterId:favourite,
 formationRevision:rev,nativeSaveModified:false,backendWritten:false,scoutEnabled:false});
const harness=(before=snap(),after=snap(2,12001,11001))=>{
 let current=before,epoch=1,writes=[];
 let response={ok:true},pending;
 const port={getSessionEpoch:()=>epoch,getVerifiedSnapshot:()=>current,
   authorizedPut:async req=>{writes.push(req);if(pending)await pending;return response;},
   refreshAndVerify:async()=>{current=after;return after;}};
 return {ctl:createR5FormationController(port),writes,
  setResponse:r=>{response=r;},setPending:p=>{pending=p;},setEpoch:e=>{epoch=e;},
  setCurrent:s=>{current=s;},getCurrent:()=>current};
};
test('no request happens on controller construction; Kirito is not forced on boot',()=>{
 const h=harness();assert.equal(h.writes.length,0);
 assert.deepEqual(h.ctl.status(),{busy:false,recoveryRequired:false,nativeUiWired:false});
});
test('explicit Party change sends exactly one revisioned PUT and verifies refreshed selection',async()=>{
 const h=harness();const r=await h.ctl.submitExplicitPartyChoice([{slot:1,character_id:12001}]);
 assert.equal(h.writes.length,1);assert.equal(h.writes[0].method,'PUT');
 assert.equal(h.writes[0].path,'/v1/party');
 assert.deepEqual(h.writes[0].body,{expected_revision:1,slots:[{slot:1,character_id:12001}]});
 assert.equal(r.committed,true);assert.equal(r.snapshot.party[0].masterId,12001);
 assert.equal(r.nativeSaveModified,false);
});
test('explicit Favourite can be cleared; never reinstates starter',async()=>{
 const h=harness(snap(),snap(2,11001,null));
 const r=await h.ctl.submitExplicitFavouriteChoice(null);
 assert.equal(h.writes.length,1);assert.equal(h.writes[0].path,'/v1/favorite');
 assert.deepEqual(h.writes[0].body,{expected_revision:1,character_id:null});
 assert.equal(r.snapshot.favoriteMasterId,null);
});
test('unowned Party choice is rejected before any write',async()=>{
 const h=harness();await assert.rejects(h.ctl.submitExplicitPartyChoice([
  {slot:1,character_id:987654}]),/unowned/);assert.equal(h.writes.length,0);
 assert.equal(h.ctl.status().recoveryRequired,false);
});
test('no blind retry after uncertain request outcome; recovery required',async()=>{
 const h=harness();h.setResponse({ok:false});
 await assert.rejects(h.ctl.submitExplicitPartyChoice([{slot:1,character_id:12001}]),/not confirmed/);
 assert.equal(h.writes.length,1);assert.equal(h.ctl.status().recoveryRequired,true);
 await assert.rejects(h.ctl.submitExplicitPartyChoice([{slot:1,character_id:12001}]),/refresh required/);
 assert.equal(h.writes.length,1);
});
test('only a NEW authenticated current-session refresh permits recovery reset',async()=>{
 const h=harness();h.setResponse({ok:false});
 await assert.rejects(h.ctl.submitExplicitFavouriteChoice(12001),/not confirmed/);
 assert.equal(h.ctl.status().recoveryRequired,true);
 assert.equal((await h.ctl.recoverFromUncertainOutcome()).recoveryRequired,false);
 assert.equal(h.writes.length,1); // no retry of an uncertain original write
});
test('another Party action cannot start while one is in flight',async()=>{
 const h=harness();let unblock;
 h.setPending(new Promise(resolve=>{unblock=resolve;}));
 const initial=h.ctl.submitExplicitPartyChoice([{slot:1,character_id:12001}]);
 await assert.rejects(h.ctl.submitExplicitFavouriteChoice(12001),/remains active/);
 unblock();await initial;assert.equal(h.writes.length,1);
});
test('different session epoch between plan and response refuses stale commit',async()=>{
 const h=harness();h.setPending(Promise.resolve().then(()=>h.setEpoch(2)));
 await assert.rejects(h.ctl.submitExplicitPartyChoice([{slot:1,character_id:12001}]),/session changed/);
 assert.equal(h.ctl.status().recoveryRequired,true);
});
test('server success without corroborating fresh Party is NOT presented as committed',async()=>{
 const h=harness(snap(),snap(2,11001,11001));
 await assert.rejects(h.ctl.submitExplicitPartyChoice([{slot:1,character_id:12001}]),/differs/);
 assert.equal(h.ctl.status().recoveryRequired,true);
});
test('stale re-read does not confirm a mutation',async()=>{
 const h=harness(snap(),snap());
 await assert.rejects(h.ctl.submitExplicitPartyChoice([{slot:1,character_id:12001}]),/refresh is stale/);
});

test('a server success without publishing freshly verified snapshot cannot enable another edit',async()=>{
 const old=snap(),next=snap(2,12001,11001);
 const ctl=createR5FormationController({getSessionEpoch:()=>1,
   getVerifiedSnapshot:()=>old,authorizedPut:async()=>({ok:true}),
   refreshAndVerify:async()=>next});
 await assert.rejects(ctl.submitExplicitPartyChoice([{slot:1,character_id:12001}]),/refresh is stale/);
 assert.equal(ctl.status().recoveryRequired,true);
});
