import assert from 'node:assert/strict';
import {test} from 'node:test';
import {mayMergeOfflineRoster, ownedProfileFromRows} from '../supabase/functions/saomd-api/owned_profile_contract.mjs';

const starter=()=>({player_id:'5f81231a-1111-4444-8888-822248423537',
  player_code:'SAO-0A3A7E7FB70EE041F5A9',display_name:'Adventurer',
  diamonds:0,player_rank:1,rank_exp:0,favorite_character_id:11001,formation_revision:1,
  character_id:11001,native_id:68996,level:1,copies:1,
  character_name:'Kirito',rarity:1,sprite_image:'1_kirito_11001',party_slot:1});

test('starter is rank 1, one owned Kirito and matching party leader',()=>{
 const output=ownedProfileFromRows([starter()]);
 assert.equal(output.player.rank,1); assert.equal(output.player.rank_exp,0);
 assert.equal(output.inventory.length,1);assert.equal(output.inventory[0].character_id,11001);
 assert.deepEqual(output.party,[{slot:1,character_id:11001,backend_owned_id:68996}]);
 assert.equal(output.complete,true);assert.equal(output.player.diamonds,0);
 assert.equal(output.formation_revision,1);
 assert.equal(output.id_namespace,'backend-owned-ids-not-native-save-ids');
 assert.ok(!JSON.stringify(output).includes('token'));
});
test('other backend account cannot be read as a registered owner',()=>{
 assert.throws(()=>ownedProfileFromRows([{...starter(),player_code:null}]),/Registration required/);
});
test('a missing inventory or party leader must fail closed',()=>{
 assert.throws(()=>ownedProfileFromRows([{...starter(),character_id:null}]),/master character ID/);
 assert.throws(()=>ownedProfileFromRows([{...starter(),party_slot:null}]),/leader/);
});
test('favorite character must be owned',()=>{
 assert.throws(()=>ownedProfileFromRows([{...starter(),favorite_character_id:999999}]),/not owned/);
});
test('duplicates, invalid ranks and inconsistent player rows are rejected',()=>{
 assert.throws(()=>ownedProfileFromRows([starter(),starter()]),/Duplicate ownership/);
 assert.throws(()=>ownedProfileFromRows([{...starter(),player_rank:256}]),/rank/);
 assert.throws(()=>ownedProfileFromRows([starter(),{...starter(),character_id:11002,native_id:68997,party_slot:2,rank_exp:5}]),/Inconsistent/);
});
test('two owned members with distinct party slots are supported',()=>{
 const rows=[starter(),{...starter(),character_id:11002,native_id:68997,
  character_name:'Asuna',sprite_image:'2_asuna',party_slot:2}];
 const o=ownedProfileFromRows(rows);
 assert.equal(o.inventory.length,2);assert.equal(o.party.length,2);
});
test('the 952-row legacy offline-import route rejects new registered users',()=>{
 assert.equal(mayMergeOfflineRoster(null),true);
 assert.equal(mayMergeOfflineRoster('SAO-0A3A7E7FB70EE041F5A9'),false);
 assert.equal(mayMergeOfflineRoster(undefined),false);
});

test('player may replace starter Kirito in slot 1 and choose another owned favourite',()=>{
 const rows=[
  {...starter(),party_slot:null,favorite_character_id:12001},
  {...starter(),character_id:12001,native_id:68997,level:7,
   character_name:'Another owned member',rarity:2,sprite_image:'owned_12001',
   party_slot:1,favorite_character_id:12001}
 ];
 const p=ownedProfileFromRows(rows);
 assert.equal(p.inventory.length,2);
 assert.deepEqual(p.party,[{slot:1,character_id:12001,backend_owned_id:68997}]);
 assert.equal(p.favorite_character_id,12001);
 assert.ok(p.inventory.some(i=>i.character_id===11001&&i.level===1));
 assert.ok(p.inventory.some(i=>i.character_id===12001&&i.level===7));
 assert.equal(p.complete,true);
});

test('formed snapshot must have a consistent safe revision across joined rows',()=>{
 assert.throws(()=>ownedProfileFromRows([{...starter(),formation_revision:0}]),/formation revision/);
 assert.throws(()=>ownedProfileFromRows([starter(),{...starter(),character_id:12001,native_id:68997,
  character_name:'Another',sprite_image:'owned_12001',party_slot:2,formation_revision:2}]),/Inconsistent/);
});
