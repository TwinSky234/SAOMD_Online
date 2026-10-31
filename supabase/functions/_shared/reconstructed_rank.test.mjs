import test from 'node:test';
import assert from 'node:assert/strict';
import {rankCost,beginRankState,advanceRank,MAX_RANK,RANK_POLICY} from './reconstructed_rank.mjs';
import {settleRunRank} from './rank_awards.mjs';
const player='11111111-1111-4111-8111-111111111111',run='22222222-2222-4222-8222-222222222222';
const master={source:'original-quest-level',sha256:'a7753d5314997ad4e50b5e1bd8b439c3b840f8ef5d93707e9acdb148bbc685bc',quest_id:1001001,difficulty:1,rank_exp:45};
const complete={outcome:'success',duration_ms:20000};
function store(){
 const db={players:{[player]:{rank:1,rank_exp:17}},states:{},receipts:{},started:true,fail:false};
 return {db,async transaction(work){const staged=structuredClone(db);const key=(p,r)=>p+':'+r;
  const value=await work({lockPlayer:async p=>staged.players[p],hasStartedRun:async()=>staged.started,readRankState:async p=>staged.states[p],readRankReceipt:async(p,r)=>staged.receipts[key(p,r)],writeRankState:async(p,s)=>{staged.states[p]=s;},insertRankReceipt:async(p,r,s)=>{if(staged.fail)throw Error('disk');staged.receipts[key(p,r)]=s;}});
  Object.assign(db,staged);return value;
 }};
}
test('all 254 transitions, exact boundaries, overflow and cap',()=>{
 let previous=0,total=0;for(let r=1;r<MAX_RANK;++r){const cost=rankCost(r);assert.ok(cost>previous);previous=cost;total+=cost;
  const state=beginRankState(r,777);assert.equal(advanceRank(state,cost-1).rank,r);const next=advanceRank(state,cost);assert.equal(next.rank,r+1);assert.equal(next.exp_into_rank,0);assert.equal(next.legacy_rank_exp,777);
 }
 assert.equal(advanceRank(beginRankState(1,0),total).rank,255);assert.equal(rankCost(255),null);
 assert.equal(advanceRank(beginRankState(255,9),999).exp_into_rank,0);
 assert.throws(()=>advanceRank({...beginRankState(1,0),total_new_exp:Number.MAX_SAFE_INTEGER},1));
 for(const x of [-1,NaN,0.5,Infinity,true])assert.throws(()=>advanceRank(beginRankState(1,0),x));
});
test('same run retry vs a genuine second clear',async()=>{
 const s=store();const first=await settleRunRank(s,player,run,complete,master);assert.equal(first.awarded,45);assert.equal(first.rank_after,1);
 const again=await settleRunRank(s,player,run,complete,master);assert.equal(again.replayed,true);assert.equal(s.db.states[player].total_new_exp,45);
 const second=await settleRunRank(s,player,'33333333-3333-4333-8333-333333333333',complete,master);assert.equal(second.rank_after,2);assert.equal(s.db.states[player].legacy_rank_exp,17);
 await assert.rejects(settleRunRank(s,player,run,{...complete,duration_ms:1},master));
 await assert.rejects(settleRunRank(s,player,run,complete,{...master,rank_exp:999}));
});
test('failures, membership, client amount, existing rank and rollback',async()=>{
 for(const outcome of ['failed','give_up']){const s=store();const r=await settleRunRank(s,player,run,{outcome,duration_ms:0},master);assert.equal(r.awarded,0);assert.deepEqual(s.db.states,{});}
 const s=store();s.db.started=false;await assert.rejects(settleRunRank(s,player,run,complete,master));s.db.started=true;
 await assert.rejects(settleRunRank(s,player,run,{...complete,rank_exp:999},master));
 s.db.fail=true;await assert.rejects(settleRunRank(s,player,run,complete,master));assert.deepEqual(s.db.states,{});assert.deepEqual(s.db.receipts,{});
 s.db.fail=false;s.db.players[player]={rank:255,rank_exp:12345};const r=await settleRunRank(s,player,run,complete,master);assert.equal(r.rank_after,255);assert.equal(s.db.states[player].legacy_rank_exp,12345);
 assert.equal(s.db.states[player].policy,RANK_POLICY);
});
