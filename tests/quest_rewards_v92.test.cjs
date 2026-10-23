const {test}=require('node:test');
const assert=require('node:assert/strict');
const {existingEarnedItemPlan,applyEarnedItemPlan}=require('../client/experimental/quest_rewards_v92.js');

test('absent zero keys are explicit omissions while a saved material uses its original object',()=>{
 const item={amount:1000},items=new Map([[2003,item]]),party={id:2,members:[20,8,10]},before=structuredClone(party);
 const {existing,missingZero}=existingEarnedItemPlan(new Map([[50001,0],[50002,0],[2003,25]]),items);
 assert.deepEqual(missingZero,[50001,50002]);assert.deepEqual([...existing],[[2003,25]]);
 applyEarnedItemPlan(existing,items,p=>p.amount,(p,n)=>{p.amount=n;});
 assert.strictEqual(items.get(2003),item);assert.equal(item.amount,25);assert.equal(items.size,1);assert.deepEqual(party,before);
});

test('a missing positive key rejects the entire plan before any existing material changes',()=>{
 const item={amount:1000},items=new Map([[2003,item]]);
 assert.throws(()=>existingEarnedItemPlan(new Map([[2003,25],[50001,1]]),items),/Positive earned item missing.*50001/);
 assert.equal(item.amount,1000);
});

test('a present key is reset to zero and failed quantity readback rolls all changes back',()=>{
 const items=new Map([[2003,{amount:1000}],[50001,{amount:1000}]]);
 const {existing,missingZero}=existingEarnedItemPlan(new Map([[2003,25],[50001,0]]),items);
 assert.deepEqual(missingZero,[]);let fail=true;
 assert.throws(()=>applyEarnedItemPlan(existing,items,p=>p.amount,(p,n)=>{if(p===items.get(50001)&&n===0&&fail){fail=false;return;}p.amount=n;}),/readback/);
 assert.deepEqual([...items.values()].map(p=>p.amount),[1000,1000]);
 applyEarnedItemPlan(existing,items,p=>p.amount,(p,n)=>{p.amount=n;});assert.deepEqual([...items.values()].map(p=>p.amount),[25,0]);
});
