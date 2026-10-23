const {test}=require('node:test');
const assert=require('node:assert/strict');
const {earnedItemPlan,applyEarnedItemPlan,nativeClearEligible}=require('../client/experimental/quest_rewards_v89.js');
const hash='a'.repeat(64);
const sample=()=>({version:1,build:555,scope:'registered-earned-item-inventory',complete:true,native_user_id:'100000001',preparedForProcess:55,preparedAt:1000,validUntil:31000,item_source_sha256:hash,items:[{item_id:2003,amount:50},{item_id:50001,amount:2}]});
test('native item plan binds mapped user, process, master hash and fresh complete snapshot',()=>{
 const v=sample(),before=structuredClone(v),plan=earnedItemPlan(v,'100000001',55,2000,hash);
 assert.equal(plan.get(50001),2);assert.equal(plan.get(50002),0);assert.equal(plan.get(2003),50);assert.deepEqual(v,before);
 for(const overrides of [{native_user_id:'100000000'},{preparedForProcess:56},{preparedAt:3000},{validUntil:90000},{complete:false},{item_source_sha256:'b'.repeat(64)},{items:[{item_id:50001,amount:1},{item_id:50001,amount:3}]}])assert.throws(()=>earnedItemPlan({...v,...overrides},'100000001',55,2000,hash));
 assert.throws(()=>earnedItemPlan(v,'100000001',55,31001,hash));
});
test('delivery changes only requested existing item quantities, leaving formation and unrelated items exact',()=>{
 const formation={id:2,members:[20,8,10,0,0,0]},before=structuredClone(formation);
 const items=new Map([[50001,{amount:1000}],[2003,{amount:1000}],[13001,{amount:1000}]]);
 applyEarnedItemPlan(new Map([[50001,2],[2003,50]]),items,p=>p.amount,(p,n)=>{p.amount=n;});
 assert.equal(items.get(50001).amount,2);assert.equal(items.get(2003).amount,50);assert.equal(items.get(13001).amount,1000);assert.deepEqual(formation,before);
 assert.throws(()=>applyEarnedItemPlan(new Map([[50001,3],[50002,1]]),items,p=>p.amount,(p,n)=>{p.amount=n;}));assert.equal(items.get(50001).amount,2);
});
test('a failed native amount readback restores every original item amount',()=>{
 const a={amount:1000},b={amount:1000},items=new Map([[1,a],[2,b]]);let refused=false;
 assert.throws(()=>applyEarnedItemPlan(new Map([[1,2],[2,3]]),items,p=>p.amount,(p,n)=>{if(p===b&&n===3&&!refused){refused=true;return;}p.amount=n;}));
 assert.equal(a.amount,1000);assert.equal(b.amount,1000);
});
test('completion capture requires the original saved-stage and clear sequence for this quest',()=>{
 const run={quest_id:4202021,started_at:1000},proof={stage_id:420202101,saved:true,clear:true,savedAt:2000};
 assert.equal(nativeClearEligible(run,proof,3000),true);
 for(const p of [{...proof,clear:false},{...proof,saved:false},{...proof,stage_id:423302501},{...proof,savedAt:4000}])assert.equal(nativeClearEligible(run,p,3000),false);
 assert.equal(nativeClearEligible(run,proof,33000),false);
});
