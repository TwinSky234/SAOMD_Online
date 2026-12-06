import assert from 'node:assert/strict';
import {test} from 'node:test';
import {validatePartyChange,validateFavoriteChange,requireOwnedMasters} from '../supabase/functions/saomd-api/formation_contract.mjs';
const initial = ()=>({expected_revision:1, slots:[{slot:1,character_id:11001}]});
const earned = ()=>({expected_revision:2, slots:[{slot:3,character_id:11001},{slot:1,character_id:12001}]});
test('registration default is one Kirito at party slot1',()=>{
 assert.deepEqual(validatePartyChange(initial()),{expectedRevision:1,party:[{slot:1,character_id:11001}],masters:[11001]});
});
test('an earned character can replace Kirito as leader, retaining him in inventory',()=>{
 const c=validatePartyChange(earned());
 assert.deepEqual(c.party,[{slot:1,character_id:12001},{slot:3,character_id:11001}]);
 assert.deepEqual(c.masters,[11001,12001]);
});
test('Kirito can be removed from active party while still owned',()=>{
 assert.deepEqual(validatePartyChange({expected_revision:3, slots:[{slot:1,character_id:12001}]}).party,
 [{slot:1,character_id:12001}]);
});
test('request must have an occupied slot1 and at most three slots',()=>{
 for(const slots of [[],[{slot:2,character_id:11001}],Array.from({length:4},(_,i)=>({slot:i+1,character_id:i+1}))])
 assert.throws(()=>validatePartyChange({expected_revision:1,slots}));
});
test('no duplicate party members or slots',()=>{
 assert.throws(()=>validatePartyChange({expected_revision:1,slots:[{slot:1,character_id:11001},{slot:2,character_id:11001}]}),/Duplicate/);
 assert.throws(()=>validatePartyChange({expected_revision:1,slots:[{slot:1,character_id:11001},{slot:1,character_id:12001}]}),/Duplicate/);
});
test('strictly rejects local-owned ID/backend-owned ID, unknown fields and bad revisions',()=>{
 assert.throws(()=>validatePartyChange({...initial(),backend_owned_id:68996}),/Unexpected/);
 assert.throws(()=>validatePartyChange({expected_revision:1,slots:[{slot:1,character_id:11001,local_owned_id:71}]}),/Unexpected/);
 for(const value of [null,0,-1,1.2,Number.MAX_SAFE_INTEGER,'1']) assert.throws(()=>validatePartyChange({...initial(),expected_revision:value}),/revision/);
 assert.throws(()=>validatePartyChange({expected_revision:1,slots:[{slot:1,character_id:0}]}),/character_id/);
});
test('favourite can be another truly owned master or deliberately cleared',()=>{
 assert.deepEqual(validateFavoriteChange({expected_revision:2,character_id:12001}),{expectedRevision:2,character_id:12001});
 assert.deepEqual(validateFavoriteChange({expected_revision:3,character_id:null}),{expectedRevision:3,character_id:null});
 assert.throws(()=>validateFavoriteChange({expected_revision:1}),/Missing/);
 assert.throws(()=>validateFavoriteChange({expected_revision:1,character_id:71,local_owned_id:71}),/Unexpected/);
});
test('database inventory ownership must match this player; DummyDriver is ignored',()=>{
 const owned=requireOwnedMasters([12001,11001],[{character_id:11001,native_id:68996},{character_id:12001,native_id:68997}]);
 assert.equal(owned.get(11001),68996);
 assert.equal(owned.get(12001),68997);
 assert.throws(()=>requireOwnedMasters([36011],[{character_id:11001,native_id:68996}]),/not owned/);
 assert.throws(()=>requireOwnedMasters([11001],[{character_id:11001,native_id:68996},{character_id:11001,native_id:68997}]),/Duplicate/);
});
