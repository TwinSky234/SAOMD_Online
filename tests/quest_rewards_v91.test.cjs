const {test}=require('node:test');
const assert=require('node:assert/strict');
const {earnedItemPlan,applyEarnedItemPlan,createTownItemRefreshQueue}=require('../client/experimental/quest_rewards_v91.js');
test('cached original objects retain identity while exact saved keys and material quantities are applied',()=>{
 const snapshot={version:1,build:555,scope:'registered-earned-item-inventory',complete:true,native_user_id:'100000001',preparedForProcess:10,preparedAt:1000,validUntil:31000,item_source_sha256:'a'.repeat(64),items:[{item_id:2003,amount:25},{item_id:50001,amount:3}]};
 const plan=earnedItemPlan(snapshot,'100000001',10,2000,'a'.repeat(64)),items=new Map([...plan.keys(),13001].map(id=>[id,{id,amount:1000}])),objects=[...items.values()];
 const party={id:2,members:[20,8,10,0,0,0]},before=structuredClone(party);
 applyEarnedItemPlan(plan,items,p=>p.amount,(p,n)=>{p.amount=n;});
 assert.deepEqual([...items.values()],objects);assert.equal(items.get(50001).amount,3);assert.equal(items.get(50002).amount,0);assert.equal(items.get(2003).amount,25);assert.equal(items.get(13001).amount,1000);assert.deepEqual(party,before);
 for(const [i,p]of [...items.values()].entries())assert.strictEqual(p,objects[i]);
});
test('an unpopulated native cache stays pending and writes nothing until every target object exists',()=>{
 let time=1000,writes=0,items=new Map(),q;const plan=new Map([[50001,2],[50002,0]]);
 q=createTownItemRefreshQueue(()=>time,()=>{applyEarnedItemPlan(plan,items,p=>p.amount,(p,n)=>{writes++;p.amount=n;});q.acknowledge();},()=>{});
 q.arm();assert.equal(q.pump(),false);assert.equal(writes,0);assert.equal(q.pending(),true);
 items=new Map([[50001,{amount:1000}],[50002,{amount:1000}]]);time+=500;q.pump();assert.equal(q.pending(),false);assert.equal(writes,2);
});
