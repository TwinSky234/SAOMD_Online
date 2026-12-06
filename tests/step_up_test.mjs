import {test} from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {stepPlan,slotPool,quote} from '../supabase/functions/saomd-api/step_up.mjs';
const pool=[{character_id:1,rarity:4},{character_id:2,rarity:6},{character_id:3,rarity:6}];
const step=(cost, guarantee=null)=>({cost,count:11,weights:{1:90,2:5,3:5},guarantee});
const rules=()=>({revision:1,provenance:'personal',sources:['synthetic test fixture, not historical rates'],side_options:[{count:1,cost:25}],repeat_from:3,steps:[step(125),step(250),step(200),step(250),step(250,{count:1,ids:[2,3]})]});
test('step price, persistent sequence and repeat cycle are explicit',()=>{
 const r=rules();assert.deepEqual(Array.from({length:9},(_,n)=>{let p=stepPlan(r,n,pool);return [p.step,p.cost,p.sequence]}),[[1,125,1],[2,250,2],[3,200,3],[4,250,4],[5,250,5],[3,200,6],[4,250,7],[5,250,8],[3,200,9]]);
 r.repeat_from=null;assert.equal(stepPlan(r,5,pool),null);assert.equal(quote(null).available,false);
});
test('guarantee replaces final slot instead of adding an extra draw',()=>{
 const p=stepPlan(rules(),4,pool);assert.equal(p.count,11);assert.equal(slotPool(p,9).length,3);
 assert.deepEqual(slotPool(p,10).map(r=>r.character_id),[2,3]);
 assert.deepEqual(quote(p).guaranteed_rates.map(r=>r.probability),[.5,.5]);
 assert.deepEqual(quote(p).side_options,[{count:1,cost:25}]);
});
test('reject unknown guarantees, missing costs, inferred pools and unsafe weights',()=>{
 for(const mutate of [r=>delete r.steps[0].cost,r=>r.steps[0].weights={},r=>r.steps[0].weights[99]=1,r=>r.steps[0].weights[1]=0,r=>r.steps[0].guarantee={count:1,ids:[99]},r=>delete r.repeat_from,r=>r.steps[4].guarantee={count:12,ids:[2]},r=>r.sources=[]]){
  const r=rules();mutate(r);assert.throws(()=>stepPlan(r,0,pool));
 }
});

test('normal side option is explicit and rejects duplicate counts',()=>{
 const r=rules();assert.deepEqual(stepPlan(r,0,pool).side_options,[{count:1,cost:25}]);
 r.side_options.push({count:1,cost:10});assert.throws(()=>stepPlan(r,0,pool));
});

test('published broad pilot is roster compatible with exact costs, rarity totals and terminal repeat',()=>{
 const contract=JSON.parse(readFileSync(new URL('../catalog/step_up_pilot/promised_sword_21181_personal_v2.json',import.meta.url)));
 const masters=new Set(JSON.parse(readFileSync(new URL('../client/client555_roster.json',import.meta.url))).masters);
 assert.equal(contract.historical_claim,false);assert.equal(contract.pool.length,591);
 assert.ok(contract.pool.every(r=>masters.has(r.id)));
 const base=contract.pool.map(r=>({...r,character_id:r.id}));
 const plans=Array.from({length:7},(_,n)=>stepPlan(contract.step_rules,n,base));
 assert.deepEqual(plans.map(p=>p.cost),[125,250,200,250,250,250,250]);
 assert.deepEqual(plans.map(p=>p.step),[1,2,3,4,5,6,6]);
 for(const [i,rate] of [[0,300000],[2,450000],[5,600000]]){
  assert.equal(plans[i].pool.reduce((n,r)=>n+r.weight,0),10000000);
  assert.equal(plans[i].pool.filter(r=>r.rarity===6).reduce((n,r)=>n+r.weight,0),rate);
 }
 assert.equal(slotPool(plans[4],9).length,591);
 assert.deepEqual(slotPool(plans[4],10).map(r=>r.character_id),[16005,26006]);
});
