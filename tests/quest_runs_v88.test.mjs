import {test,before,beforeEach,after} from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {pathToFileURL} from 'node:url';
import {compileQuestPlan,SOURCE_HASHES,validateFormationSnapshot} from '../supabase/functions/saomd-quest-runs/contract.mjs';
import {prepareRun,enrollRun,startRun,completeRun,cancelPreparedRun} from '../supabase/functions/saomd-quest-runs/repository.mjs';
const modulePath=process.env.SAOMD_PGLITE_MODULE;
if(!modulePath)throw Error('Set SAOMD_PGLITE_MODULE to the pinned local PGlite module');
const {PGlite}=await import(pathToFileURL(modulePath).href);
const host='00000000-0000-4000-8000-000000000001',guest='00000000-0000-4000-8000-000000000002',outsider='00000000-0000-4000-8000-000000000003';
const hs='00000000-0000-4000-8000-000000000101',gs='00000000-0000-4000-8000-000000000102';
const formation={id:2,members:[20,8,10,0,0,0]},selection={quest_id:4233025,difficulty:2};
let db;
const snapshot=()=>({sources:SOURCE_HASHES,quest:{id:4233025,payload:{type:'Quest',f005:3,reward_group_id:0}},levels:[{quest_id:4233025,difficulty:2,clear_gold:10,clear_rank_exp:5,clear_character_exp:7}],conditions:[]});
// This is explicit SYNTHETIC evidence for testing the repository, never a rollout rule.
const evidence={loot:{quest_id:4233025,difficulty:2,complete:true,evidence:'synthetic-test-only-not-original-data',items:[{item_id:1001,amount:2}]}};
const plan=()=>compileQuestPlan(snapshot(),selection,evidence);
const request=()=>({room_number:'12345',session_id:hs,request_key:'test_start_0001'});
const q=async(sql,args=[])=> (await db.query(sql,args)).rows;
async function balance(player,item=50005){return Number((await q('select amount from saomd.item_inventory where player_id=$1 and item_id=$2',[player,item]))[0]?.amount??0);}
async function prepared(manifest=plan()){
 const r=await prepareRun(db,host,request(),manifest);
 await enrollRun(db,host,r.run_id,hs,formation);await enrollRun(db,guest,r.run_id,gs,{...formation,id:1});return r.run_id;
}
before(async()=>{db=new PGlite();await db.exec('create role anon; create role authenticated;');});
after(async()=>{await db.close();});
beforeEach(async()=>{
 await db.exec(`drop schema if exists saomd cascade;create schema saomd;
 create table saomd.players(id uuid primary key,diamonds bigint not null default 100);
 create table saomd.quests(id bigint primary key);
 create table saomd.inventory(player_id uuid,native_id int,level int);
 create table saomd.player_party_slots(player_id uuid,slot int,native_id int);
 create table saomd.item_inventory(player_id uuid,item_id bigint,amount bigint check(amount>=0),updated_at timestamptz,primary key(player_id,item_id));
 create table saomd.coop_rooms(room_number text primary key,host_player_id uuid,session_id uuid,quest_id bigint,difficulty smallint,phase text,expires_at timestamptz);
 create table saomd.coop_members(room_number text,player_id uuid,session_id uuid,expires_at timestamptz);`);
 await db.exec(readFileSync(new URL('../supabase/experimental/quest_runs_v88.sql',import.meta.url),'utf8'));
 for(const player of [host,guest,outsider]){
  await q('insert into saomd.players(id) values($1)',[player]);
  await q('insert into saomd.inventory values($1,20,100),($1,8,90),($1,10,80)',[player]);
  await q('insert into saomd.player_party_slots values($1,1,20),($1,2,8),($1,3,10)',[player]);
  await q('insert into saomd.item_inventory values($1,50005,1,now())',[player]);
 }
 await q('insert into saomd.quests values($1)',[4233025]);
 await q("insert into saomd.coop_rooms values('12345',$1,$2,4233025,2,'open',now()+interval '1 hour')",[host,hs]);
 await q("insert into saomd.coop_members values('12345',$1,$2,now()+interval '1 hour')",[guest,gs]);
});
test('unknown key payer, zero-cost dynamic keys, unverified drops and catalog drift block admission',()=>{
 let s=snapshot();s.conditions=[{quest_id:4233025,condition_type:15,condition:50005,item_amount:1,condition_scope:5}];
 assert.ok(compileQuestPlan(s,selection,evidence).blockers.includes('key-payer-or-consumption-unverified'));
 s.conditions[0].item_amount=0;assert.ok(compileQuestPlan(s,selection,evidence).blockers.includes('dynamic-key-amount-unverified'));
 assert.ok(compileQuestPlan(snapshot(),selection).blockers.includes('quest-drop-binding-unverified'));
 s=snapshot();s.sources={};assert.ok(compileQuestPlan(s,selection,evidence).blockers.includes('catalog-provenance-unverified'));
 assert.throws(()=>validateFormationSnapshot({...formation,members:[999]}));
});
test('prepare retries are identical, another nonce cannot create a second active run, roster enrollment is owned',async()=>{
 const first=await prepareRun(db,host,request(),plan()),second=await prepareRun(db,host,request(),plan());assert.equal(first.run_id,second.run_id);assert.equal(second.replayed,true);
 await assert.rejects(()=>prepareRun(db,host,{...request(),request_key:'test_start_0002'},plan()));
 await assert.rejects(()=>prepareRun(db,host,{...request(),room_number:'99999'},plan()));
 await assert.rejects(()=>enrollRun(db,outsider,first.run_id,gs,formation));
 await assert.rejects(()=>enrollRun(db,guest,first.run_id,gs,{...formation,members:[999,0,0,0,0,0]}));
 await assert.rejects(()=>startRun(db,host,first.run_id,hs));
 assert.equal(await balance(host),1);assert.equal((await q('select * from saomd.quest_run_keys_v88')).length,0);
});
test('key transaction rolls back every payer if one is short, and start retries consume only once',async()=>{
 const s=snapshot();s.conditions=[{quest_id:4233025,condition_type:15,condition:50005,item_amount:1,condition_scope:5}];
 const p=compileQuestPlan(s,selection,{...evidence,keyRules:[{quest_id:4233025,item_id:50005,scope:5,amount:1,payer:'each',consume_at:'start',evidence:'synthetic-test-only'}]});
 const id=await prepared(p);await q('update saomd.item_inventory set amount=0 where player_id=$1',[guest]);
 await assert.rejects(()=>startRun(db,host,id,hs));assert.equal(await balance(host),1);assert.equal((await q('select * from saomd.quest_run_keys_v88')).length,0);
 await q('update saomd.item_inventory set amount=1 where player_id=$1',[guest]);
 const responses=await Promise.all([startRun(db,host,id,hs),startRun(db,host,id,hs)]);
 assert.equal(responses.filter(r=>r.replayed).length,1);assert.equal(await balance(host),0);assert.equal(await balance(guest),0);assert.equal((await q('select * from saomd.quest_run_keys_v88')).length,2);
});
test('completion retries never duplicate drops or clears, and no formation/wallet/character row changes',async()=>{
 const before=await q('select * from saomd.player_party_slots order by player_id,slot'),characters=await q('select * from saomd.inventory order by player_id,native_id');
 const id=await prepared();await startRun(db,host,id,hs);
 const completion={outcome:'success',duration_ms:60000};const both=await Promise.all([completeRun(db,host,id,hs,completion),completeRun(db,host,id,hs,completion)]);
 assert.equal(both.filter(v=>v.replayed).length,1);assert.equal(await balance(host,1001),2);
 assert.equal((await q('select clear_count from saomd.quest_run_progress_v88 where player_id=$1',[host]))[0].clear_count,1);
 assert.equal((await q('select * from saomd.quest_run_rewards_v88')).length,1);assert.equal(both[0].delivery_state,'pending-native');
 await assert.rejects(()=>completeRun(db,host,id,hs,{outcome:'success',duration_ms:1}));
 await assert.rejects(()=>completeRun(db,outsider,id,gs,completion));
 await assert.rejects(()=>completeRun(db,guest,id,hs,completion));
 await assert.rejects(()=>completeRun(db,guest,id,gs,{...completion,rewards:[{item_id:50005,amount:999}]}));
 await completeRun(db,guest,id,gs,{outcome:'give_up',duration_ms:45000});assert.equal(await balance(guest,1001),0);
 assert.equal((await q('select * from saomd.quest_run_progress_v88 where player_id=$1',[guest])).length,0);
 assert.equal((await q('select state from saomd.quest_runs_v88 where id=$1',[id]))[0].state,'finished');
 assert.deepEqual(await q('select * from saomd.player_party_slots order by player_id,slot'),before);assert.deepEqual(await q('select * from saomd.inventory order by player_id,native_id'),characters);
 assert.ok((await q('select diamonds from saomd.players')).every(p=>Number(p.diamonds)===100));
});
test('room reuse, expiry or a changed participant session cannot charge a prepared run',async()=>{
 for(const mutate of [()=>q("update saomd.coop_rooms set expires_at=now()-interval '1 second'"),()=>q("update saomd.coop_members set session_id=$1",[hs])]){
  const id=await prepared();await mutate();await assert.rejects(()=>startRun(db,host,id,hs));assert.equal(await balance(host),1);
  await q("update saomd.quest_runs_v88 set state='cancelled' where id=$1",[id]);
  await q("update saomd.coop_rooms set expires_at=now()+interval '1 hour'");await q('update saomd.coop_members set session_id=$1',[gs]);
  // Use a new idempotency key for the second isolated attempt.
  await q("delete from saomd.quest_run_members_v88 where run_id=$1",[id]);await q('delete from saomd.quest_runs_v88 where id=$1',[id]);
 }
});
test('cancelling an unused preparation frees the room without spending or refunding keys',async()=>{
 const id=await prepared();await assert.rejects(()=>cancelPreparedRun(db,guest,id,gs));
 assert.equal((await cancelPreparedRun(db,host,id,hs)).keys_consumed,false);assert.equal((await cancelPreparedRun(db,host,id,hs)).replayed,true);
 assert.equal(await balance(host),1);assert.equal(await balance(guest),1);
 await assert.rejects(()=>startRun(db,host,id,hs));
 const next=await prepareRun(db,host,{...request(),request_key:'replacement_0002'},plan());assert.notEqual(next.run_id,id);
});
