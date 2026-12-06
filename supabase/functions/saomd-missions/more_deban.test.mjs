import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {gunzipSync} from 'node:zlib';
import {createHash} from 'node:crypto';
import test from 'node:test';
import {countMoreDebanDefeats,moreDebanMissions,readMoreDebanMissions} from './more_deban.mjs';

const start='2027-08-25T00:00:00Z',end='2027-09-01T00:00:00Z';
const april={id:'event-905601-20270825',event_id:905601,starts_at:start,ends_at:end};
const lesson={id:'event-906301-20270401',event_id:906301,starts_at:'2027-04-01T00:00:00Z',ends_at:'2027-04-08T00:00:00Z'};
const aprilQuests=[1004001,1004007,1005008,1005003,1006002,1006003,1007004,1007006,1008002,1008004,
 1009003,1009004,4001072,4001083,4001101,4001103,7026001,7027002,4027002,8008001];
const crystal=(reward_id,amount)=>({reward_type:1,reward_id,amount});
const aprilDefinitions=aprilQuests.map((quest,i)=>({id:905601+i,category:6004,required:0,type:47,condition:String(quest),
 rewards:[crystal(18002,10),crystal(30090,1)]}));
const lessonDefinitions=Array.from({length:14},(_,i)=>({id:906301+i,category:9063,required:0,type:i<8?47:65,
 condition:i<8?String(9063001+i):`${i<11?100035:80037},${[3,5,10][(i-8)%3]}`,
 rewards:i<4?[crystal(30120,i<2?2:3)]:i<8?[crystal(63501,i===7?3:1)]:[crystal(30120,(i-8)%3?2:1)]}));

test('April preserves all 20 original targets and one crystal plus ten tickets per mission',()=>{
 const rows=moreDebanMissions(april,aprilDefinitions,new Set(aprilQuests.slice(0,10)),new Map(),[
  {id:905601,kind:'normal',period:'event:'+april.id},{id:905602,kind:'normal',period:'old-window'},
 ]);
 assert.equal(rows.length,20);
 assert.equal(rows[0].row.status,2);
 assert.equal(rows[1].row.status,1);
 assert.equal(rows[9].row.status,1);
 assert.equal(rows[10].row.status,0);
 assert.deepEqual(rows[1].rewards,[crystal(18002,10),crystal(30090,1)]);
 assert.equal(rows[1].row.expire_date,Date.parse(end)/1000);
 assert.equal(rows.filter(x=>x.row.status>0).reduce((sum,x)=>sum+x.rewards[1].amount,0),10);
});

test('lesson clears earn the original first draw and matched defeats use independent goals',()=>{
 const rows=moreDebanMissions(lesson,lessonDefinitions,new Set([9063001,9063002,9063003,9063004]),new Map([[80037,3],[100035,5]]),[]);
 assert.equal(rows.slice(0,4).reduce((sum,x)=>sum+x.rewards[0].amount,0),10);
 assert.equal(rows[4].row.status,0);
 assert.deepEqual(rows.slice(-6).map(x=>x.row.status),[1,1,0,1,0,0]);
 assert.deepEqual(rows.slice(-6).map(x=>x.row.target_value),[3,5,10,3,5,10]);
});

test('original archived difficulty and exact enemy witness required, with no duplicates',()=>{
 const raw=JSON.parse(readFileSync(new URL('../saomd-gameplay/original-runtime.json',import.meta.url),'utf8'));
 const payload=gunzipSync(Buffer.from(raw.data,'base64'));
 assert.equal(createHash('sha256').update(payload).digest('hex'),'c8b49679e11b177b85d2d598111b24d879d14072102d8166122a22d20c7693d0');
 const exact=JSON.parse(payload).stages.flatMap(q=>q.stages.flatMap(stage=>{
  const matches=(stage.f009??[]).filter(row=>row.enemy_id===80037||row.enemy_id===100035);
  return matches.length?[{run_id:String(q.quest_id),quest_id:q.quest_id,difficulty:matches[0].difficulty,
   defeated:matches.map(row=>({stage_id:stage.id,enemy_id:row.local_enemy_id}))}]:[];
 }));
 assert.equal(exact.length,10);
 assert.deepEqual([...countMoreDebanDefeats(exact)],[[80037,10],[100035,10]]);
 const first=exact[0];
 assert.deepEqual([...countMoreDebanDefeats([first,first,{...first,run_id:'wrong-map',difficulty:1},
  {...first,run_id:'other',defeated:[{stage_id:1,enemy_id:80037}]},
 ])],[[80037,1],[100035,1]]);
 assert.deepEqual([...countMoreDebanDefeats([{...first,defeated:[{stage_id:first.quest_id*100+1,enemy_id:100035}]}])],[[80037,0],[100035,1]]);
});

test('client gating and competing editions leave the native list unchanged',async()=>{
 assert.deepEqual(await readMoreDebanMissions(()=>assert.fail('old clients must not fetch campaign'), 'player',new Date(start),61104,[]),[]);
 let count=0;
 const result=await readMoreDebanMissions((sql,...args)=>{
  assert.equal(++count,1);
  return [april,{...april,id:'conflicting-published-window'}];
 },'player',new Date(start),61105,[]);
 assert.deepEqual(result,[]);
 const broken=aprilDefinitions.slice();broken[0]={...broken[0],condition:'bogus'};
 assert.deepEqual(moreDebanMissions(april,broken,new Set(aprilQuests),new Map(),[]),[]);
});

test('read repository binds the correct owner, time window and exact stage proof',async()=>{
 const query=[];
 const calls=[[april],aprilDefinitions,[{run_id:'one',quest_id:1004001,difficulty:1,defeated:null}]];
 const rows=await readMoreDebanMissions((parts,...bind)=>{query.push({sql:parts.join('?'),bind});return calls.shift();},
  'synthetic-player',new Date(start),61105,[]);
 assert.equal(rows[0].row.status,1);
 assert.equal(rows[1].row.status,0);
 assert.ok(query[2].bind.includes('synthetic-player'));
 assert.ok(query[2].bind.includes(start));
 assert.ok(query[2].bind.includes(end));
 assert.match(query[2].sql, /identity,outcome.*success/);
 assert.match(query[2].sql, /g\.acknowledged_at is not null/);
});
