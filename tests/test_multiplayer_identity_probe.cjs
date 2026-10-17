'use strict';
const {test}=require('node:test'),assert=require('node:assert/strict');
const {validateMultiplayerMapping}=require('../client/multiplayer_identity_probe.js');
const good={ready:true,version:1,build:555,scope:'registered-multiplayer-identity',complete:true,
  player_id:'11111111-1111-4111-8111-111111111111',player_code:'SAO-'+'A'.repeat(20),native_user_id:'100000000'};
test('accept fresh mapping using complete exact contract',()=>assert.equal(validateMultiplayerMapping(good),good));
test('reject incomplete, stale version, malformed account or unsafe numeric mapping',()=>{
  for(const x of [null,{...good,ready:false},{...good,complete:false},{...good,build:554},
    {...good,scope:'offline'}, {...good,player_id:'1'}, {...good,player_code:'other'},
    ...['1','0','2147483648','100000000.0',100000000].map(native_user_id=>({...good,native_user_id}))])
    assert.throws(()=>validateMultiplayerMapping(x));
});
