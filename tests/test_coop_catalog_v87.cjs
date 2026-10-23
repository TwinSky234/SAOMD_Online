const test=require('node:test'),assert=require('node:assert/strict');
const {createCoopCatalogPolicy}=require('../client/experimental/coop_catalog_policy_v87.js');
const catalog=require('../client/experimental/coop_catalog_v87.json'),policy=createCoopCatalogPolicy(catalog);
const {coopDepartureAckAllowed}=require('../client/experimental/quest_coop_directory_v87.js');
function room(q,d){return {caller:0xca0798,offlineNoop:true,sdkState:15,gameState:5,host:1,mode:1,status:3,startPhase:0,questId:q,nativeDifficulty:1,catalogDifficulty:d,modelQuest:q,modelDifficulty:1,number:'01234',modelId:1234,modelOwner:'1',localId:'1',localActor:1,actors:[{uid:'1',actor:1},{uid:'100000000',actor:2}],slots:[{uid:'1',ready:0},{uid:'100000000',ready:1},{uid:'0',ready:0}]};}
test('all catalog-approved selections retain the original admitted/ready roster requirements',()=>{
 assert.equal(policy.size,4935);
 for(const [id,levels]of catalog.approved)for(const d of levels){assert.equal(coopDepartureAckAllowed(room(id,d),policy),true);const v=room(id,d);v.slots[1].ready=0;assert.equal(coopDepartureAckAllowed(v,policy),false);}
});
test('unknown, item-gated, story and mismatched levels are rejected',()=>{
 for(const id of [0,1,4750001,1001001,2147483647])assert.equal(coopDepartureAckAllowed(room(id,1),policy),false);
 assert.equal(coopDepartureAckAllowed(room(4202021,255),policy),false);assert.equal(coopDepartureAckAllowed(room(4202021,2)),false);
 for(const patch of [{caller:0},{sdkState:1},{status:1},{modelQuest:1},{modelDifficulty:2},{modelOwner:'100000001'},{startPhase:1}])assert.equal(coopDepartureAckAllowed({...room(4202021,2),...patch},policy),false);
});
test('one or three players are acknowledged only after original admission, never to force a minimum',()=>{
 const v=room(4202021,2);v.actors.pop();v.slots[1]={uid:'0',ready:0};assert.equal(coopDepartureAckAllowed(v,policy),true);
 v.status=1;assert.equal(coopDepartureAckAllowed(v,policy),false);v.status=3;
 v.actors.push({uid:'100000000',actor:2},{uid:'100000002',actor:3});v.slots[1]={uid:'100000000',ready:1};v.slots[2]={uid:'100000002',ready:1};assert.equal(coopDepartureAckAllowed(v,policy),true);
 v.actors[2].actor=2;assert.equal(coopDepartureAckAllowed(v,policy),false);
});
test('catalog rejects duplicate/ambiguous records and invalid difficulties',()=>{
 for(const approved of [[[1,[1]],[1,[2]]],[[1,[1,1]]],[[1,[0]]],[[0,[1]]]])assert.throws(()=>createCoopCatalogPolicy({...catalog,approved}));
});
