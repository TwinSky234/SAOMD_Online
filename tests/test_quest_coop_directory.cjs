const test=require('node:test'),assert=require('node:assert/strict');
const {validateCoopDirectoryResult,installQuestCoopDirectory,coopStartDecision}=require('../client/quest_coop_directory.js');
function response(){return {ok:true,nonce:99,action:'join',version:1,build:555,scope:'development-quest-party-directory',party:{room_number:'01234',room_key:'01234',party_id:1234,host_user_id:'100000001',quest_id:4202021,difficulty:2,native_difficulty:1,members:2,max_players:3,namespace:'saomd-p44869-private-dev-v1',region:'asia',host_name:'Player',expires_at:new Date(Date.now()+30000).toISOString()}};}
test('reject stale, mismatched, malformed and cross-namespace join metadata',()=>{
 assert.equal(validateCoopDirectoryResult(response(),99,'join').party.room_number,'01234');
 for(const change of [{host_user_id:'1'},{namespace:'town-dev-v4'},{expires_at:'invalid'},{expires_at:new Date(0).toISOString()},{room_key:'different'},{native_difficulty:0},{members:4}]){
  const r=response();Object.assign(r.party,change);assert.throws(()=>validateCoopDirectoryResult(r,99,'join'));
 }
 assert.throws(()=>validateCoopDirectoryResult(response(),100,'join'));
 assert.throws(()=>validateCoopDirectoryResult(response(),99,'search'));
});
test('native build guards reject a changed handler before any replacement',()=>{
 let replacements=0;const game={name:'libcocos2dcpp.so',size:40330504,base:{add(){return {readU32:()=>0};}}};
 const env={Process:{arch:'arm64'},Interceptor:{replace(){replacements++;}}};
 assert.throws(()=>installQuestCoopDirectory(game,env));assert.equal(replacements,0);
});
test('pending, failed and mismatched joins never fall back to creating a new party',()=>{
 const intent={number:'44413',questId:4202021,ready:false,failed:false};
 const native={number:'44413',questId:4202021,mode:0};
 assert.equal(coopStartDecision(intent,native),'wait');
 assert.equal(coopStartDecision({...intent,failed:true},native),'cancel');
 const ready={...intent,ready:true};
 assert.equal(coopStartDecision(ready,native),'join');
 for(const changed of [{number:'68843'},{questId:4022008},{mode:1}])assert.equal(coopStartDecision(ready,{...native,...changed}),'wait');
 assert.equal(coopStartDecision(null,null),'create');
});
