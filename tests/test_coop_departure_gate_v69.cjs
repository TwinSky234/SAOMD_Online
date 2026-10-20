const test=require('node:test'),assert=require('node:assert/strict');
const {coopDepartureAckAllowed}=require('../client/quest_coop_directory.js');
function room(){return {caller:0xca0798,offlineNoop:true,sdkState:15,gameState:5,host:1,mode:1,status:3,startPhase:0,
 questId:4202021,nativeDifficulty:1,modelQuest:4202021,modelDifficulty:1,number:'01234',modelId:1234,modelOwner:'1',localId:'1',localActor:1,
 actors:[{uid:'1',actor:1},{uid:'100000000',actor:2}],slots:[{uid:'1',ready:0},{uid:'100000000',ready:1},{uid:'0',ready:0}]};}
test('development departure accepts only a ready admitted two/three-player free-quest host',()=>{
 assert.equal(coopDepartureAckAllowed(room()),true);
 const v=room();v.actors.push({uid:'100000002',actor:3});v.slots[2]={uid:'100000002',ready:1};assert.equal(coopDepartureAckAllowed(v),true);
 v.slots[2].ready=0;assert.equal(coopDepartureAckAllowed(v),false);
});
test('reject foreign/stale/unready rooms and unsupported entries without overriding original admission',()=>{
 for(const change of [{caller:0},{offlineNoop:false},{sdkState:14},{gameState:9},{host:0},{mode:0},{status:1},{startPhase:1},
  {questId:4202022},{nativeDifficulty:2},{modelQuest:1},{modelDifficulty:2},{number:'1234'},{modelId:1},{modelOwner:'100000000'},
  {localId:'100000000'},{localActor:2},{actors:[{uid:'1',actor:1}]},
  {actors:[{uid:'1',actor:1},{uid:'100000000',actor:1}]},
  {actors:[{uid:'1',actor:1},{uid:'1',actor:2}]},
  {actors:[{uid:'1',actor:1},{uid:'999',actor:2}]}])assert.equal(coopDepartureAckAllowed({...room(),...change}),false,JSON.stringify(change));
 const v=room();v.slots[1].ready=0;assert.equal(coopDepartureAckAllowed(v),false);
 v.slots[1]={uid:'100000001',ready:1};assert.equal(coopDepartureAckAllowed(v),false);
 v.slots[1]={uid:'1',ready:1};assert.equal(coopDepartureAckAllowed(v),false);
});
