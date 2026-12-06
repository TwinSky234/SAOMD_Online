import test from 'node:test';import assert from 'node:assert/strict';import fs from 'node:fs';
import {rankView,masterFor,settleRank,MASTER_SHA} from './rank_store.mjs';
import {beginRankState,advanceRank} from './reconstructed_rank.mjs';
import {requireShadowyCastleCheckpoint,shadowyCastleProgress,validShadowyCastleStage} from './shadowy_castle.mjs';
const owner='11111111-1111-4111-8111-111111111111',run='22222222-2222-4222-8222-222222222222';
function store(){
 let data={player:{id:owner,player_code:'SAO-0123456789ABCDEF0123',rank:1,rank_exp:17},state:null,
  run:{quest_id:1001001,difficulty:1,receipt:null},fail:false,completed:[],gifts:{},missingRewards:false,
  master:{source_sha256:MASTER_SHA,type:'Quest',payload:{levels:[{quest_id:1001001,difficulty:1,clear_rank_exp:45}]}}};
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
  if(q.startsWith('select distinct quest_id::int as quest_id')) {
   const quests=data.completed.concat(data.run.receipt?.identity?.outcome==='success'?[data.run.quest_id]:[]);
   return quests.map(quest_id=>({quest_id}));
  }
  if(q.startsWith("select (m->>'quantity')"))return [{floor:10,master_reward_group_id:8480101}];
  if(q.startsWith('select c.content_id'))return data.missingRewards?[]:Array.from({length:7},(_,i)=>
   ({content_id:848010100+i,reward_type:4,reward_id:100+i,amount:2}));
  if(q.startsWith('insert into saomd.gifts')){data.gifts[v[1]]??=v.slice(2);return [];}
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
test('Shadowy Castle preserves ordered checkpoint gates through floor 100',async()=>{
 const completed=new Set();
 const active=[{event_id:480101}];
 const tx=async()=>[...completed].map(quest_id=>({quest_id}));
 await assert.rejects(requireShadowyCastleCheckpoint(tx,owner,4801001,1,61020,active));
 await assert.rejects(requireShadowyCastleCheckpoint(tx,owner,4801001,1,61021,[]));
 await assert.rejects(requireShadowyCastleCheckpoint(tx,owner,4801001,2,61021,active));
 await assert.rejects(requireShadowyCastleCheckpoint(tx,owner,4801002,1,61021,active));
 completed.add(4801002);
 assert.equal(shadowyCastleProgress(completed).dungeon_max_floor,0);
 completed.clear();
 for(let i=0;i<40;i++){
  const quest=4801001+i;
  await requireShadowyCastleCheckpoint(tx,owner,quest,1,61021,active);
  if(i<39)await assert.rejects(requireShadowyCastleCheckpoint(tx,owner,quest+1,1,61021,active));
  assert.ok(validShadowyCastleStage(quest,quest*100+1,'failed'));
  assert.ok(!validShadowyCastleStage(quest,quest*100+1,'success'));
  assert.ok(validShadowyCastleStage(quest,quest*100+(i%2?2:3),'success'));
  completed.add(quest);
  const floor=Math.floor((i+1)/2)*5+(i%2===0?3:0);
  assert.deepEqual(shadowyCastleProgress(completed),{event_id:480101,dungeon_max_floor:floor,
   dungeon_next_quest_key:floor%20===0?0:quest+1});
 }
});
test('Shadowy Castle receipt and milestone gifts commit together and a retry cannot duplicate rewards',async()=>{
 const db=store(),quest=4801004;
 db.data.run.quest_id=quest;
 db.data.completed=[4801001,4801002,4801003];
 db.data.master.world_id=9001;
 db.data.master.payload.levels=[{quest_id:quest,difficulty:1,clear_rank_exp:60}];
 const completion={outcome:'success',duration_ms:15000};
 await assert.rejects(settleRank(db,owner,run,completion,quest*100+1),/Invalid final stage/);
 db.data.missingRewards=true;
 await assert.rejects(settleRank(db,owner,run,completion,quest*100+2),/milestone rewards are unavailable/);
 assert.equal(db.data.run.receipt,null);
 assert.equal(db.data.player.rank_exp,17);
 assert.deepEqual(db.data.gifts,{});
 db.data.missingRewards=false;
 const result=await settleRank(db,owner,run,completion,quest*100+2);
 assert.deepEqual(result.floor_status,{event_id:480101,dungeon_max_floor:10,dungeon_next_quest_key:4801005,
  floor_reward:[{floor:10,master_reward_group_id:8480101}]});
 assert.equal(Object.keys(db.data.gifts).length,7);
 const replay=await settleRank(db,owner,run,completion,quest*100+2);
 assert.equal(replay.receipt.replayed,true);
 assert.deepEqual(replay.floor_status.floor_reward,[]);
 assert.equal(Object.keys(db.data.gifts).length,7);
 assert.equal(db.data.state.total_new_exp,60);
});
