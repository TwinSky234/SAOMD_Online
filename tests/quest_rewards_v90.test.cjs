const {test}=require('node:test');
const assert=require('node:assert/strict');
const {createTownItemRefreshQueue}=require('../client/experimental/quest_rewards_v90.js');
test('late inventory readiness retries on original callbacks and stops after native acknowledgement',()=>{
 let time=1000,ready=false,attempts=0,delivered=0;const errors=[];
 const q=createTownItemRefreshQueue(()=>time,()=>{attempts++;if(!ready)throw Error('Inventory not ready');delivered++;q.acknowledge();},r=>errors.push(r));
 assert.equal(q.pump(),false);q.arm();assert.equal(q.pump(),false);assert.equal(q.pending(),true);
 time+=100;assert.equal(q.pump(),false);assert.equal(attempts,1);
 time+=500;assert.equal(q.pump(),false);assert.equal(errors.length,1);
 ready=true;time+=500;assert.equal(q.pump(),true);assert.equal(delivered,1);assert.equal(q.pending(),false);
 time+=10000;assert.equal(q.pump(),false);assert.equal(delivered,1);
});
test('reentrant native callbacks cannot start a second refresh; each later Town can arm once again',()=>{
 let time=0,calls=0,q;q=createTownItemRefreshQueue(()=>time,()=>{calls++;assert.equal(q.pump(),false);q.acknowledge();},()=>{});
 q.arm();q.pump();assert.equal(calls,1);q.arm();q.pump();assert.equal(calls,2);assert.equal(q.pending(),false);
});
