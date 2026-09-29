import {test} from 'node:test';
import assert from 'node:assert/strict';
import {planR5OwnedScene} from '../client/r5_owned_scene_contract.mjs';
const playerId='8327544b-108a-4d22-9707-3c94e04260da';
const playerCode='SAO-1234567890ABCDEF1234';
const receipt={playerId,playerCode};
const server=()=>({
  version:1,build:555,scope:'registered-owned-profile',complete:true,
  player:{id:playerId,player_code:playerCode,display_name:'Adventurer',rank:1,rank_exp:0,diamonds:0},
  formation_revision:1,favorite_character_id:11001,
  inventory:[{character_id:11001,backend_owned_id:68996,name:'Kirito',rarity:1,
    sprite_image:'1_kirito_11001',level:1,copies:1}],
  party:[{slot:1,character_id:11001,backend_owned_id:68996}],
});
const local=()=>({version:1,build:555,scope:'client-character-identities-and-levels',
  complete:true,count:3,characters:[
    {id:1,master_character_id:36011,level:100},
    {id:71,master_character_id:11001,level:70},
    {id:72,master_character_id:12001,level:80},
  ]});

test('R5 starter-only candidate is one Kirito using SERVER level1',()=>{
 const result=planR5OwnedScene(server(),local(),receipt);
 assert.equal(result.expectedVisibleCount,1);
 assert.deepEqual(result.visible.map(r=>r.master_character_id),[11001]);
 assert.equal(result.visible[0].authoritative_display_level,1);
 assert.equal(result.visible[0].rarity,1);
 assert.equal(result.visible[0].party_slot,1);
 assert.equal(result.visible[0].is_favorite,true);
 assert.equal(result.excludedOfflineDummyCount,2);
 assert.equal(result.androidUiImplemented,false);
});
test('original size 952 generated DummyDriver objects yield just Kirito candidate',()=>{
 const l=local();l.characters=[l.characters[1]];
 for(let i=1;i<=951;i++)l.characters.push({id:i>=71?i+1:i,master_character_id:300000+i,level:100});
 l.count=l.characters.length;
 const output=planR5OwnedScene(server(),l,receipt);
 assert.equal(l.count,952);assert.equal(output.expectedVisibleCount,1);
 assert.equal(output.excludedOfflineDummyCount,951);
});
test('earned character changes Party and Favourite without forced starter reset',()=>{
 const s=server();s.inventory.push({character_id:12001,backend_owned_id:68997,name:'Asuna',
   rarity:4,sprite_image:'asuna_original',level:7,copies:1});
 s.party=[{slot:1,character_id:12001,backend_owned_id:68997}];
 s.favorite_character_id=12001;s.formation_revision=2;
 const result=planR5OwnedScene(s,local(),receipt);
 assert.equal(result.expectedVisibleCount,2);
 assert.deepEqual(result.visible.map(r=>r.master_character_id),[11001,12001]);
 assert.equal(result.visible[0].party_slot,null);
 assert.equal(result.visible[0].is_favorite,false);
 assert.equal(result.visible[1].party_slot,1);
 assert.equal(result.visible[1].is_favorite,true);
 assert.equal(result.authoritativeFormationRevision,2);
});
test('genuinely earned master with no native object blocks whole projection',()=>{
 const s=server();s.inventory.push({character_id:99999,backend_owned_id:68997,name:'Earned',
  rarity:3,sprite_image:'some_image',level:7,copies:1});
 assert.throws(()=>planR5OwnedScene(s,local(),receipt),/incomplete server-to-native owned projection/);
});
test('wrong authentication receipt fails closed',()=>{
 assert.throws(()=>planR5OwnedScene(server(),local(),{
   playerId:'8327544b-108a-4d22-9707-3c94e04260da',playerCode:'SAO-FFFFFFFFFFFFFFFFFFFF'
 }),/receipt mismatch/);
});
test('native generated level is not presented as authoritative backend owned level',()=>{
 const p=planR5OwnedScene(server(),local(),receipt);
 assert.equal(p.visible[0].authoritative_display_level,1);
 assert.ok(!Object.hasOwn(p.visible[0],'dummy_generated_level'));
 assert.ok(!Object.hasOwn(p.visible[0],'token'));
});
test('never mutates source profile or offline observation',()=>{
 const s=server(),l=local(),a=JSON.stringify(s),b=JSON.stringify(l);
 planR5OwnedScene(s,l,receipt);
 assert.equal(JSON.stringify(s),a);assert.equal(JSON.stringify(l),b);
});
test('no native write or false claim of installed implementation',()=>{
 const p=planR5OwnedScene(server(),local(),receipt);
 for(const k of ['androidUiImplemented','nativeGameObjectHydrated','sharedGlobalRosterModified',
                  'nativeSaveModified','backendWritten','scoutEnabled','nativeReceiverLifetimeVerified'])
    assert.equal(p[k],false);
 assert.equal(p.nativeReceiverRva,'0x11abc4c');
 assert.ok(Object.isFrozen(p));assert.ok(Object.isFrozen(p.visible));
 assert.ok(Object.isFrozen(p.visible[0]));
});
