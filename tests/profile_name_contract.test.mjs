import assert from 'node:assert/strict';
import {test} from 'node:test';
import {validateProfileName,profileNameDecision} from '../supabase/functions/saomd-api/profile_name_contract.mjs';
const request=(display_name='Asuna',expected_name='Adventurer')=>({protocol:1,build:555,display_name,expected_name});
test('name request preserves exact Unicode and spaces without normalization',()=>{
 for(const value of ['Kirito','アスナ','A 😀',' e\u0301 '])assert.equal(validateProfileName(request(value)).displayName,value);
});
test('reject invalid, oversized, malformed Unicode and account/formation fields',()=>{
 for(const value of ['', '  ', '\0name','A\nB','A\u0080B','\ud800','😀'.repeat(33),null,1])assert.throws(()=>validateProfileName(request(value)));
 for(const change of [{build:609},{protocol:true},{player_id:'other'},{formation:1},{expected_name:null}])assert.throws(()=>validateProfileName({...request(),...change}));
 assert.throws(()=>validateProfileName([]));assert.throws(()=>validateProfileName(null));
 assert.equal(validateProfileName(request('😀'.repeat(32))).displayName,'😀'.repeat(32));
});
test('lost response confirms exact saved name and a conflicting rename never replays',()=>{
 const change=validateProfileName(request());assert.equal(profileNameDecision('Adventurer',change),'update');
 assert.equal(profileNameDecision('Asuna',change),'confirmed');assert.throws(()=>profileNameDecision('Sinon',change));
});
