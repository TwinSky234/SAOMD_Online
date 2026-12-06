import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {dayWindow,parseRequest,missionRows,rewardRows} from '../supabase/functions/saomd-missions/contract.mjs';
const catalog=JSON.parse(readFileSync(new URL('../supabase/functions/saomd-missions/catalog.json',import.meta.url)));
const objectives=JSON.parse(readFileSync(new URL('../supabase/functions/saomd-missions/objectives.json',import.meta.url)));
const state=()=>({claimed:[],clears:[],chapters:{},playerRank:1,loginDays:1,scouted:0,questCount:0,supporterCount:0,chatCount:0});
const window=dayWindow(new Date('2026-10-31T15:59:59.999Z'));
test('daily reset is exactly midnight SGT, independent of host timezone',()=>{
 assert.equal(window.day,'2026-10-31');assert.equal(window.end,'2026-10-31T16:00:00.000Z');
 const next=dayWindow(new Date('2026-10-31T16:00:00.000Z'));assert.equal(next.day,'2026-11-01');assert.equal(next.start,window.end);
 assert.equal(Date.parse(next.end)-Date.parse(next.start),86400000);assert.throws(()=>dayWindow(new Date('invalid')));
});
test('original supported normal catalog is not replaced by the four dailies',()=>{
 assert.equal(catalog.normal.length,113);assert.equal(catalog.daily.length,4);
 assert.equal(new Set(catalog.normal.map(m=>m.master_mission_id)).size,113);
 for(const kind of ['normal','daily'])for(const mission of catalog[kind]){
  const rewards=rewardRows(catalog,kind,mission.master_mission_id);assert.ok(rewards.length);
  for(const reward of rewards)assert.ok(Number.isSafeInteger(reward.amount)&&reward.amount>0);
 }
 assert.equal(Object.keys(objectives).length,274);
 assert.deepEqual(objectives['100100101'].objectives,[[1,1,1,920101],[2,4,0,920101],[3,10,0,920101]]);
});
test('login, scout, rank and complete chapter evidence determine normal eligibility',()=>{
 const s=state();s.playerRank=255;s.loginDays=9999;s.scouted=9999;
 for(const m of catalog.normal)if(m.mission_type===10){const id=Number(m.clear_conditions);s.chapters[id]=[id*1000+1];s.clears.push(id*1000+1);}
 s.claimed=catalog.normal.map(m=>({kind:'normal',period:'once',id:m.master_mission_id}));
 const rows=missionRows(catalog,s,window);assert.equal(rows.normal.length,113);assert.ok(rows.normal.every(m=>m.status===2));
 const chapter=catalog.normal.find(m=>m.mission_type===10);s.claimed=[];
 const partial=missionRows(catalog,{...s,clears:[]},window);assert.equal(partial.normal.find(m=>m.id===chapter.master_mission_id)?.status,0);
});
test('three clears, supporter and chat must each be witnessed; all-daily follows them',()=>{
 const s=state();let rows=missionRows(catalog,s,window);assert.ok(rows.daily.every(m=>m.status===0));
 s.questCount=3;rows=missionRows(catalog,s,window);assert.equal(rows.daily.find(m=>m.id===3).status,1);assert.equal(rows.daily.find(m=>m.id===1).status,0);
 s.supporterCount=s.chatCount=1;rows=missionRows(catalog,s,window);assert.ok(rows.daily.every(m=>m.status===1));
 s.claimed=[{kind:'daily',period:window.day,id:3}];assert.equal(missionRows(catalog,s,window).daily.find(m=>m.id===3).status,2);
 const tomorrow=dayWindow(new Date(window.end));assert.equal(missionRows(catalog,state(),tomorrow).daily.find(m=>m.id===3).status,0);
});
test('gift claims retain exact visible IDs and cannot supply reward amounts',()=>{
 const request={version:1,build:555,operation:'claim',kind:'gifts',ids:[55],request_key:'a'.repeat(32)};
 assert.deepEqual(parseRequest(request).ids,[55]);assert.throws(()=>parseRequest({...request,diamonds:5}));
 assert.throws(()=>parseRequest({...request,ids:[55,55]}));assert.throws(()=>parseRequest({...request,ids:[0]}));
 assert.throws(()=>parseRequest({...request,kind:'wallet'}));
});
test('quest and chat event shapes remain separate; only three objective slots',()=>{
 const event={version:1,build:555,operation:'event',kind:'quest',quest_id:1001001,stage_id:100100101,has_supporter:false,witness_at:1793430000000,request_key:'b'.repeat(32)};
 assert.equal(parseRequest(event).kind,'quest');assert.throws(()=>parseRequest({...event,quest_id:1002001}));
 assert.throws(()=>parseRequest({...event,kind:'chat'}));assert.equal(parseRequest({...event,kind:'chat',quest_id:0,stage_id:0}).kind,'chat');
 const bonus={version:1,build:555,operation:'bonus',stage_id:100100101,slots:[1,2]};assert.deepEqual(parseRequest(bonus).slots,[1,2]);
 assert.throws(()=>parseRequest({...bonus,slots:[1,1]}));assert.throws(()=>parseRequest({...bonus,slots:[4]}));
});

test('follow, Guild and transfer Main missions use saved account activity',()=>{
 const s=state();
 let rows=missionRows(catalog,s,window).normal;
 for(const id of [201,8201,6004001])assert.equal(rows.find(m=>m.id===id).status,0);
 s.followCount=5;s.joinedGuild=true;s.issuedTransfer=true;
 rows=missionRows(catalog,s,window).normal;
 for(const id of [201,8201,6004001])assert.equal(rows.find(m=>m.id===id).status,1);
 assert.equal(rows.find(m=>m.id===202),undefined);
 s.claimed=[{kind:'normal',period:'once',id:201}];
 rows=missionRows(catalog,s,window).normal;
 assert.equal(rows.find(m=>m.id===201).status,2);
 assert.equal(rows.find(m=>m.id===202).status,1);
});
