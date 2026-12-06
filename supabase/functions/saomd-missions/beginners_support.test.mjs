import assert from 'node:assert/strict';
import test from 'node:test';
import {beginnersSupportMissions,readBeginnersSupportMissions} from './beginners_support.mjs';

const window = {starts_at:'2027-01-06T00:00:00Z',ends_at:'2027-01-20T00:00:00Z'};
const proof = [
 [182,1002,1,'2',0,944631,2],
 [183,1002,1,'4',182,944731,4],
 [184,1002,1,'5',183,944731,4],
 [905005,1003,47,'9050005',0,943505,5],
 [905011,1003,47,'9050010',0,943505,5],
].map(([id,category,type,condition,required,group,amount])=>({
 id,category,type,condition,required,group,rewards:[{reward_type:1,reward_id:30085,amount}],
}));
const claim = (id,period='once')=>({id,kind:'normal',period});

test('both original mastery completions independently grant five Beginners Support crystals',()=>{
 const cleared = new Set([9050005,9050010,9050009]);
 const rows = beginnersSupportMissions(window,proof,1,cleared,[]);
 const ready = rows.filter(m=>m.row.status===1);
 assert.deepEqual(ready.map(m=>m.row.id),[905005,905011]);
 assert.equal(ready.reduce((total,m)=>total+m.rewards[0].amount,0),10);
 assert.ok(ready.every(m=>m.period==='once' && m.row.expire_date===1800403200));
 assert.equal(beginnersSupportMissions(window,proof,1,new Set([9050009]),[]).filter(m=>m.row.status===1).length,0);
});

test('the day 2, 4, and 5 rewards unlock in the original order and cannot be repeated',()=>{
 let rows = beginnersSupportMissions(window,proof,5,new Set(),[]);
 assert.deepEqual(rows.map(m=>m.row.id),[182,905005,905011]);
 assert.equal(rows[0].row.status,1);
 rows = beginnersSupportMissions(window,proof,3,new Set(),[claim(182,'previous-window')]);
 assert.deepEqual(rows.slice(0,2).map(m=>[m.row.id,m.row.status,m.row.progress]),[[182,2,2],[183,0,3]]);
 rows = beginnersSupportMissions(window,proof,5,new Set(),[claim(182),claim(183)]);
 assert.deepEqual(rows.slice(0,3).map(m=>[m.row.id,m.row.status,m.rewards[0].amount]),[[182,2,2],[183,2,4],[184,1,4]]);
});

test('preview mission claims and January claims have independent eligibility',()=>{
 const id = 'preview-61106-dojo';
 const cleared = new Set([9050005]);
 const testClaim = claim(905005,'preview:'+id);
 const januaryClaim = claim(905005);
 const mission = (active,claims) => beginnersSupportMissions(active,proof,1,cleared,claims)
   .find(row=>row.row.id===905005);
 assert.equal(mission(window,[testClaim]).row.status,1);
 assert.equal(mission({...window,id},[januaryClaim]).row.status,1);
 assert.equal(mission({...window,id},[testClaim]).row.status,2);
 assert.equal(mission({...window,id},[]).period,'preview:'+id);
});

test('incorrect archive currency, prerequisites, or group fails closed',()=>{
 for(const corrupt of [
  [...proof.slice(0,-1)],
  [...proof.slice(0,-1),{...proof.at(-1),group:944731}],
  [...proof.slice(0,1),{...proof[1],required:0},...proof.slice(2)],
  [...proof.slice(0,-1),{...proof.at(-1),rewards:[{reward_type:1,reward_id:30099,amount:5}]}],
 ]) assert.deepEqual(beginnersSupportMissions(window,corrupt,5,new Set([9050005]),[]),[]);
});

test('loading is scoped to the published window, owner and exact successful quests',async()=>{
 const player = 'test-player', now = new Date('2027-01-09T15:00:00Z');
 const calls = [];
 const tx = async(strings,...values)=>{
  const query=strings.join('?');
  calls.push(query);
  if(query.includes('from saomd.ios_content_packs p')){
   assert.match(query,/p.original_content_id=905001 and p.kind='scout'/);
   assert.match(query,/p.id='beginners-support-dojo-20270106'/);
   assert.match(query,/a.player_id=\?/);
   assert.match(query,/p.starts_at<=\? and p.ends_at>\?/);
   assert.equal(values[1],player);
   assert.equal(values[3],61106);
   assert.equal(values[4],now);
   return [window];
  }
  if(query.includes('from saomd.master_records')){
   assert.deepEqual(values[2],['182','183','184','905005','905011']);
   return proof;
  }
  if(query.includes('from saomd.login_bonus_days')){
   assert.match(query,/campaign_id=1/);
   assert.deepEqual(values,[player,window.starts_at,now]);
   return [{n:4}];
  }
  if(query.includes('from saomd.quest_rank_runs')){
   assert.match(query,/identity,outcome.*success/);
   assert.match(query,/r.difficulty=1/);
   assert.match(query,/r.receipt->>'player_id'=r.player_id::text/);
   assert.match(query,/r.receipt->>'run_id'=r.run_id::text/);
   assert.deepEqual(values,[player,[9050005,9050010],window.starts_at,window.ends_at,now]);
   return [{quest_id:9050005}];
  }
  assert.fail(query);
 };
 const older = await readBeginnersSupportMissions(tx,player,now,61105,[]);
 assert.deepEqual(older,[]);
 assert.equal(calls.length,0);
 const rows = await readBeginnersSupportMissions(tx,player,now,61106,[claim(182)]);
 assert.deepEqual(rows.filter(m=>m.row.status===1).map(m=>m.row.id),[183,905005]);
 assert.deepEqual(await readBeginnersSupportMissions(async()=>[],player,now,61106,[]),[]);
});
