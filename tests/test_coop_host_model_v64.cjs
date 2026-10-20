const test=require('node:test'),assert=require('node:assert/strict');
const {coopNativeHostModel}=require('../client/quest_coop_directory.js');
test('host native model keeps native ownership and the real five-digit room key',()=>{
 for(const wire of ['100000000','100000001']){
  const identity={local_native_user_id:'1',native_user_id:wire};
  const m=coopNativeHostModel('01234',4202021,1,identity);
  assert.equal(m.id,1234);assert.equal(m.room_key,'01234');assert.equal(m.status,1);
  assert.equal(m.user_id,1);assert.equal(m.user_slot1,1);assert.equal(m.user_slot2,0);assert.equal(m.user_slot3,0);
  assert.equal(m.quest_key,4202021);assert.equal(m.quest_level,1);assert.equal(identity.native_user_id,wire);
 }
});
test('host model rejects unverified identifiers and malformed selection',()=>{
 const id={local_native_user_id:'1',native_user_id:'100000000'};
 for(const args of [['1234',1,1,id],['01234',0,1,id],['01234',1,0,id],['01234',1,1,{...id,native_user_id:'1'}],['01234',1,1,null]])
  assert.throws(()=>coopNativeHostModel(...args));
});
