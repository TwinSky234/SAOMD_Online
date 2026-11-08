import test from 'node:test';import assert from 'node:assert/strict';import fs from 'node:fs';
import {rankView,masterFor,settleRank,MASTER_SHA} from './rank_store.mjs';
import {beginRankState,advanceRank} from './reconstructed_rank.mjs';
const owner='11111111-1111-4111-8111-111111111111',run='22222222-2222-4222-8222-222222222222';
function store(){
 let data={player:{id:owner,player_code:'SAO-0123456789ABCDEF0123',rank:1,rank_exp:17},state:null,
  run:{quest_id:1001001,difficulty:1,receipt:null},fail:false,master:{source_sha256:MASTER_SHA,type:'Quest',payload:{levels:[{quest_id:1001001,difficulty:1,clear_rank_exp:45}]}}};
 const tx=async(strings,...v)=>{
  const q=strings.join('?').replace(/\s+/g,' ').trim();
  if(q.startsWith('select p.id'))return v[0]===owner?[structuredClone(data.player)]:[];
  if(q.startsWith('select quest_id,difficulty'))return v[0]===owner&&v[1]===run?[{quest_id:data.run.quest_id,difficulty:data.run.difficulty}]:[];
  if(q.startsWith('select m.payload'))return [structuredClone(data.master)];
  if(q.startsWith('select policy'))return data.state?[structuredClone(data.state)]:[];
  if(q.startsWith('select receipt'))return [{receipt:structuredClone(data.run.receipt)}];
  if(q.startsWith('insert into saomd.player_rank_policy')){data.state={policy:v[1],rank:v[2],exp_into_rank:v[3],total_new_exp:v[4],legacy_rank_exp:v[5]};return [];}
  if(q.startsWith('update saomd.player_progress')){data.player.rank=v[0];data.player.rank_exp=v[1];return [];}
  if(q.startsWith('update saomd.quest_rank_runs')){if(data.fail)throw Error('Simulated receipt failure');data.run.receipt=structuredClone(v[0]);return [];}
  throw Error('Unhandled SQL: '+q);
 };tx.json=x=>structuredClone(x);
 return {get data(){return data;},begin:async f=>{const before=structuredClone(data);try{return await f(tx);}catch(e){data=before;throw e;}}};
}
test('deployed curve modules match the authorized core; view preserves legacy EXP',()=>{
 for(const name of ['rank_awards.mjs','reconstructed_rank.mjs'])assert.deepEqual(fs.readFileSync(new URL(name,import.meta.url)),fs.readFileSync(new URL('../_shared/'+name,import.meta.url)));
 const state=advanceRank(beginRankState(1,17),93),view=rankView(state);
 assert.deepEqual(view,{policy:'private-rank-estimate-v1',rank:2,rank_exp:110,exp_into_rank:3,necessary_rank_point:180});
 assert.throws(()=>rankView({...state,legacy_rank_exp:2147483647}));
});
test('SQL adapter saves rank and immutable receipt once; replay returns current state',async()=>{
 const db=store(),completion={outcome:'success',duration_ms:20000};
 const first=await settleRank(db,owner,run,completion);assert.equal(first.current.rank_exp,62);assert.equal(first.receipt.awarded,45);
 const second=await settleRank(db,owner,run,completion);assert.equal(second.receipt.replayed,true);assert.equal(db.data.state.total_new_exp,45);
 await assert.rejects(settleRank(db,owner,run,{...completion,duration_ms:20001}));
 await assert.rejects(settleRank(db,'33333333-3333-4333-8333-333333333333',run,completion));
 assert.equal(db.data.player.rank_exp,62);
});
test('receipt failure rolls back both rank tables; failures preserve old progression',async()=>{
 const db=store();db.data.fail=true;await assert.rejects(settleRank(db,owner,run,{outcome:'success',duration_ms:20000}));
 assert.equal(db.data.state,null);assert.equal(db.data.player.rank_exp,17);assert.equal(db.data.run.receipt,null);
 db.data.fail=false;const receipt=await settleRank(db,owner,run,{outcome:'failed',duration_ms:10000});
 assert.equal(receipt.receipt.awarded,0);assert.equal(db.data.player.rank_exp,17);assert.equal(db.data.state,null);
});
test('master lookup rejects changed source, client EXP and ambiguous duplicate amounts',async()=>{
 const db=store();db.data.master.source_sha256='bad';await assert.rejects(settleRank(db,owner,run,{outcome:'success',duration_ms:1}));
 db.data.master.source_sha256=MASTER_SHA;db.data.master.payload.levels.push({quest_id:1001001,difficulty:1,clear_rank_exp:999});
 await assert.rejects(settleRank(db,owner,run,{outcome:'success',duration_ms:1}));assert.equal(db.data.state,null);
});
test('original lower-case Extra Quest battle tags can earn rank EXP',async()=>{
 const db=store();
 db.data.run.quest_id=4001091;
 db.data.master.type='quest';
 db.data.master.world_id=9001;
 db.data.master.payload.levels=[{quest_id:4001091,difficulty:1,clear_rank_exp:60}];
 const result=await settleRank(db,owner,run,{outcome:'success',duration_ms:15000});
 assert.equal(result.receipt.awarded,60);
 assert.equal(result.extra_quest,true);
 db.data.master.type='story';
 await assert.rejects(settleRank(db,owner,run,{outcome:'success',duration_ms:15000}),/Original battle master unavailable/);
});
