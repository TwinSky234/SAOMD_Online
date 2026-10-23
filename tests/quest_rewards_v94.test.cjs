const {test}=require('node:test'),assert=require('node:assert/strict');
const {deliverConstructedEarnedItems}=require('../client/experimental/quest_rewards_v94.js');
function fixture(){
 const original={id:50004,amount:1000},items=new Map([[50004,original]]),created=[],destroyed=[];
 let installed=items,stageDisposed=[];
 const ops={masterExists:id=>[2003,50001,50002,50003,50004,50005].includes(id),id:p=>p.id,read:p=>p.amount,write:(p,n)=>{p.amount=n;},
 create:(id,amount)=>{const p={id,amount};created.push(p);return p;},destroy:p=>destroyed.push(p),stage:m=>new Map(m),
 commit:m=>{installed=m;},disposeStage:(s,committed)=>stageDisposed.push(committed)};
 return {original,items,created,destroyed,ops,get installed(){return installed;},stageDisposed};
}
test('construct missing positive material and zero keys, retaining original object and formation',()=>{
 const f=fixture(),party={id:2,members:[20,8,10,0,0,0]},before=structuredClone(party),plan=new Map([[2003,25],[50001,0],[50002,0],[50003,0],[50004,0],[50005,0]]);
 const result=deliverConstructedEarnedItems(plan,f.items,f.ops);
 assert.deepEqual(result.created,[2003,50001,50002,50003,50005]);assert.strictEqual(f.installed.get(50004),f.original);
 assert.deepEqual([...f.installed].map(([id,p])=>[id,p.amount]),[[50004,0],[2003,25],[50001,0],[50002,0],[50003,0],[50005,0]]);
 assert.equal(f.destroyed.length,0);assert.deepEqual(f.stageDisposed,[true]);assert.deepEqual(party,before);
 deliverConstructedEarnedItems(plan,f.installed,f.ops);assert.equal(f.created.length,5);
});
test('unverified master rejects before any allocation or mutation',()=>{
 const f=fixture();assert.throws(()=>deliverConstructedEarnedItems(new Map([[50004,0],[99999,1]]),f.items,f.ops),/master/);
 assert.equal(f.original.amount,1000);assert.equal(f.created.length,0);
});
for(const failure of ['stage','commit','readback'])test(failure+' failure frees unowned new objects and keeps installed list and existing amounts',()=>{
 const f=fixture(),plan=new Map([[2003,25],[50004,0]]);
 if(failure==='stage'||failure==='commit')f.ops[failure]=()=>{throw Error('test failure');};
 else{const write=f.ops.write;let fail=true;f.ops.write=(p,n)=>{if(p===f.original&&n===0&&fail){fail=false;return;}write(p,n);};}
 assert.throws(()=>deliverConstructedEarnedItems(plan,f.items,f.ops));assert.strictEqual(f.installed,f.items);assert.equal(f.original.amount,1000);
 assert.deepEqual(f.destroyed,f.created);assert.equal(new Set(f.destroyed).size,f.created.length);
});
test('invalid constructor output is destroyed without publishing or changing existing quantities',()=>{
 const f=fixture(),create=f.ops.create;f.ops.create=(id,n)=>create(id,n+1);
 assert.throws(()=>deliverConstructedEarnedItems(new Map([[2003,25]]),f.items,f.ops),/readback/);
 assert.deepEqual(f.destroyed,f.created);assert.strictEqual(f.installed,f.items);
});
