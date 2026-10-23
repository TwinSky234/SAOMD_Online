import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {SOURCE_HASHES} from '../supabase/functions/saomd-quest-runs/contract.mjs';
import {questRunPreflight,createPreflightHandler,readQuestRunSnapshot} from '../supabase/functions/saomd-quest-runs/preflight.mjs';
const fixture=(amount=1)=>({sources:SOURCE_HASHES,quest:{id:4750001,payload:{type:'Quest',f005:3,reward_group_id:0}},levels:[{quest_id:4750001,difficulty:2,clear_gold:1908,clear_rank_exp:60,clear_character_exp:228}],conditions:[{quest_id:4750001,condition_type:15,condition:50005,item_amount:amount,condition_scope:5}],items:[{item_id:50005,amount:2}]});
test('preflight exposes original key quantity and fixed rewards without authorizing or consuming',()=>{
 const s=fixture(),before=structuredClone(s),v=questRunPreflight(s,{quest_id:4750001,difficulty:2});
 assert.deepEqual(s,before);assert.equal(v.entry[0].available,2);assert.equal(v.entry[0].master_amount,1);assert.equal(v.entry[0].quantity_satisfied,true);
 assert.equal(v.plan.rewards.gold,1908);assert.equal(v.connection_authorized,false);assert.equal(v.keys_consumed,false);assert.equal(v.rewards_granted,false);assert.equal(v.plan.ready,false);
 assert.ok(v.plan.blockers.includes('key-payer-or-consumption-unverified'));assert.ok(v.plan.blockers.includes('quest-drop-binding-unverified'));
 const dynamic=questRunPreflight(fixture(0),{quest_id:4750001,difficulty:2});assert.equal(dynamic.entry[0].quantity_satisfied,null);assert.equal(dynamic.plan.ready,false);
});
test('HTTP exposes only authenticated read-only preflight; start and complete have no route',async()=>{
 let reads=0;const handler=createPreflightHandler({authenticate:async token=>token==='a'.repeat(43)?'synthetic-user':null,snapshot:async(user,q)=>{assert.equal(user,'synthetic-user');assert.equal(q,4750001);reads++;return fixture();},health:async()=>{}});
 const url='https://example/saomd-quest-runs/preflight?quest_id=4750001&difficulty=2',headers={Authorization:'Bearer '+'a'.repeat(43)};
 assert.equal((await handler(new Request(url))).status,401);assert.equal((await handler(new Request(url,{headers}))).status,200);assert.equal(reads,1);
 for(const query of ['quest_id=4750001&difficulty=2&difficulty=3','quest_id=1e6&difficulty=2','quest_id=4750001&difficulty=2&player_id=foreign'])assert.equal((await handler(new Request('https://example/saomd-quest-runs/preflight?'+query,{headers}))).status,422);
 assert.equal((await handler(new Request(url,{headers,method:'POST',body:'{}'}))).status,405);
 for(const path of ['start','complete','enroll','prepare'])assert.equal((await handler(new Request('https://example/saomd-quest-runs/'+path,{headers,method:'POST',body:'{}'}))).status,404);
 assert.equal(reads,1);
});
test('snapshot SQL binds the authenticated account and has no mutations',async()=>{
 let got;await readQuestRunSnapshot(async(strings,...values)=>{got={strings,values};return [{snapshot:{}}];},'private-account',4750001);
 assert.ok(got.values.includes('private-account'));assert.ok(got.values.includes('4750001'));assert.doesNotMatch(got.strings.join('?'),/\b(insert|update|delete|alter|drop|truncate)\b/i);
});
test('live public Access Key master is parsed without collecting a live player or spending a key',()=>{
 const s=JSON.parse(readFileSync(new URL('./fixtures/quest-run-public-key-4750001.json',import.meta.url)));assert.deepEqual(s.items,[]);
 const v=questRunPreflight(s,{quest_id:4750001,difficulty:2});assert.equal(v.entry[0].item_id,50005);assert.equal(v.entry[0].available,0);assert.equal(v.entry[0].quantity_satisfied,false);assert.equal(v.plan.rewards.gold,1908);assert.equal(v.plan.ready,false);
});
