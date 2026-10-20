const test=require('node:test'),assert=require('node:assert/strict');
const {validateCoopPeerTeam,coopOnlineProfile}=require('../client/experimental/coop_peer_profile_v65.js');
function team(){return {version:1,uid:'100000001',characters:[{id:20,masterId:226010,level:100},{id:4,masterId:143003,level:90},null]};}
test('online peer profile preserves remote identity and all three formation positions',()=>{
 const p=coopOnlineProfile(team());
 assert.equal(p.info.id,100000001);assert.equal(p.character.id,20);assert.equal(p.character.master_character_id,226010);
 assert.equal(p.character.level,100);assert.equal(p.character.user_id,100000001);
 assert.deepEqual(p.sub_character,[{slot_id:2,character:{id:4,user_id:100000001,master_character_id:143003,level:90},equipment:[]}]);
 const t=team();t.characters[2]={id:6,masterId:11001,level:80};assert.equal(coopOnlineProfile(t).sub_character[1].slot_id,3);
});
test('peer metadata rejects malformed, duplicate, empty-leader and foreign identity fields',()=>{
 for(const change of [{uid:'1'},{uid:'2147483648'},{version:2},{characters:[]},{characters:[null,null,null]},
  {characters:[team().characters[0],team().characters[0],null]},
  {characters:[{id:1,masterId:0,level:1},null,null]},
  {characters:[{id:1,masterId:11001,level:1001},null,null]}])assert.throws(()=>validateCoopPeerTeam({...team(),...change}));
 const t=team();t.secret='not copied';assert.equal('secret'in validateCoopPeerTeam(t),false);assert.equal(Object.isFrozen(validateCoopPeerTeam(t).characters),true);
});
