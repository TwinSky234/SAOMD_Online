import {test} from 'node:test';
import assert from 'node:assert/strict';
import {previewRegisteredOwnedUiProjection as project} from '../client/registered_owned_ui_projection.mjs';
const playerId='8327544b-108a-4d22-9707-3c94e04260da';
const playerCode='SAO-0A3A7E7FB70EE041F5A9';
const receipt={playerId,playerCode};
const server=()=>({
  version:1,build:555,scope:'registered-owned-profile',complete:true,
  player:{id:playerId,player_code:playerCode,display_name:'Adventurer',rank:1,
    rank_exp:0,diamonds:0},formation_revision:1,
  favorite_character_id:11001,
  inventory:[{character_id:11001,backend_owned_id:68996,name:'Kirito',
    rarity:1,sprite_image:'1_kirito_11001',level:1,copies:1}],
  party:[{slot:1,character_id:11001,backend_owned_id:68996}]
});
const local=()=>({version:1,build:555,scope:'client-character-identities-and-levels',
  complete:true,count:3,characters:[
    {id:1,master_character_id:36011,level:100},
    {id:71,master_character_id:11001,level:70},
    {id:72,master_character_id:12001,level:80},
  ]});
const earned=()=>({character_id:12001,backend_owned_id:68997,name:'Asuna',
  rarity:2,sprite_image:'2_asuna',level:7,copies:1});

test('starter-only preview shows one authenticated Kirito at SERVER level1, not DummyDriver level70',()=>{
 const p=project(server(),local(),receipt);
 assert.equal(p.status,'complete-preview');assert.equal(p.fullProjectionAvailable,true);
 assert.equal(p.entries.length,1);assert.equal(p.entries[0].master_character_id,11001);
 assert.equal(p.entries[0].local_dummy_id_candidate,71);
 assert.equal(p.entries[0].display_level,1);assert.equal(p.entries[0].party_slot,1);
 assert.equal(p.entries[0].is_favorite,true);
 assert.equal(p.serverOwnedCount,1);assert.equal(p.dummyGeneratedCount,3);
 assert.equal(p.excludedUnownedDummyCount,2);
});
test('genuinely earned character can replace Kirito as leader and favorite, but Kirito remains owned',()=>{
 const s=server();s.inventory.push(earned());
 s.party=[{slot:1,character_id:12001,backend_owned_id:68997}];
 s.favorite_character_id=12001;s.formation_revision=2;
 const p=project(s,local(),receipt);
 assert.equal(p.fullProjectionAvailable,true);assert.equal(p.entries.length,2);
 assert.deepEqual(p.entries.map(e=>e.master_character_id),[11001,12001]);
 assert.equal(p.entries[0].party_slot,null);assert.equal(p.entries[0].is_favorite,false);
 assert.equal(p.entries[1].party_slot,1);assert.equal(p.entries[1].is_favorite,true);
 assert.equal(p.entries[1].display_level,7);
 assert.equal(p.formation_revision,2);assert.equal(p.excludedUnownedDummyCount,1);
});
test('favorite can be cleared; Party does not inherit old favorite',()=>{
 const s=server();s.favorite_character_id=null;
 const p=project(s,local(),receipt);
 assert.equal(p.favorite_master_character_id,null);assert.equal(p.entries[0].is_favorite,false);
 assert.equal(p.party[0].slot,1);
});
test('missing earned master blocks entire projection; no partial one-Kirito authoritative output',()=>{
 const s=server();s.inventory.push(earned());
 const l=local();l.characters=l.characters.slice(0,2);l.count=2;
 const p=project(s,l,receipt);
 assert.equal(p.status,'blocked-missing-native-model');
 assert.equal(p.fullProjectionAvailable,false);assert.deepEqual(p.entries,[]);
 assert.deepEqual(p.party,[]);assert.deepEqual(p.missingOwnedMasters,[12001]);
 assert.equal(p.nativeMutationAllowed,false);
});
test('wrong registration identity or public code fails closed',()=>{
 assert.throws(()=>project(server(),local(),{playerId:'0d6b9d81-1111-4444-8888-822248423537',playerCode}),/receipt mismatch/);
 assert.throws(()=>project(server(),local(),{playerId,playerCode:'SAO-FFFFFFFFFFFFFFFFFFFF'}),/receipt mismatch/);
});
test('incomplete server or local snapshot fails closed',()=>{
 assert.throws(()=>project({...server(),complete:false},local(),receipt),/Incomplete authenticated/);
 assert.throws(()=>project(server(),{...local(),count:952},receipt),/Incomplete local/);
});
test('duplicate local native IDs or masters are rejected before any display suggestion',()=>{
 const l=local();l.characters[2].id=71;
 assert.throws(()=>project(server(),l,receipt),/Ambiguous local mapping/);
 const m=local();m.characters[2].master_character_id=11001;
 assert.throws(()=>project(server(),m,receipt),/Ambiguous local mapping/);
});
test('server ownership duplicates, bad rank, unowned party and out-of-revision fail closed',()=>{
 const s=server();s.inventory.push({...earned(),character_id:11001});
 assert.throws(()=>project(s,local(),receipt),/Duplicate server ownership/);
 assert.throws(()=>project({...server(),player:{...server().player,rank:256}},local(),receipt),/player rank/);
 assert.throws(()=>project({...server(),formation_revision:0},local(),receipt),/formation revision/);
 const x=server();x.party=[{slot:1,character_id:99999,backend_owned_id:68997}];
 assert.throws(()=>project(x,local(),receipt),/distinct owned/);
});
test('missing metadata never silently produces a partial projection',()=>{
 const s=server();s.inventory[0].name='';
 assert.throws(()=>project(s,local(),receipt),/display metadata/);
 const r=server();r.inventory[0].rarity=7;
 assert.throws(()=>project(r,local(),receipt),/display metadata/);
});
test('input server and local objects never mutated by a preview',()=>{
 const s=server(),l=local(),a=JSON.stringify(s),b=JSON.stringify(l);
 project(s,l,receipt);assert.equal(JSON.stringify(s),a);assert.equal(JSON.stringify(l),b);
});
test('no native/backend writes, raw pointers, secrets, or false claims of installed UI functionality',()=>{
 const p=project(server(),local(),receipt);
 for(const key of ['nativeMutationAllowed','globalGameApiVectorMutationAllowed',
   'nativeSaveModified','backendMergeAllowed','scoutEnabled','chargedDrawsEnabled'])
   assert.equal(p[key],false);
 const out=JSON.stringify(p);
 assert.ok(!out.includes(playerId));assert.ok(!out.includes(playerCode));
 assert.ok(!out.includes('token'));assert.ok(!out.includes('0x'));
 assert.equal(p.scope,'registered-owned-ui-projection-preview');
 assert.match(p.note,/not wired into installed v0.5a/);
});
test('Party can contain three distinct owned members and favourite can be another owned member',()=>{
 const s=server();s.inventory.push(earned(),{character_id:13001,backend_owned_id:68998,
  name:'Third member',rarity:3,sprite_image:'3_char',level:9,copies:1});
 s.party=[{slot:1,character_id:12001,backend_owned_id:68997},
  {slot:2,character_id:13001,backend_owned_id:68998},
  {slot:3,character_id:11001,backend_owned_id:68996}];
 s.favorite_character_id=13001;
 const l=local();l.characters.push({id:73,master_character_id:13001,level:100});l.count=4;
 const p=project(s,l,receipt);
 assert.equal(p.entries.length,3);assert.deepEqual(p.party.map(r=>r.master_character_id),[12001,13001,11001]);
 assert.equal(p.entries[2].display_level,9);assert.equal(p.entries[2].is_favorite,true);
});

test('the original-size 952 DummyDriver roster yields one proposed owned entry, without deleting anything',()=>{
 const s=server();
 const l=local();
 l.characters=[{id:71,master_character_id:11001,level:70}];
 for(let i=1;i<=951;i++){
   const id=i>=71?i+1:i;
   l.characters.push({id,master_character_id:300000+i,level:100});
 }
 l.count=l.characters.length;
 const before=JSON.stringify(l);
 const p=project(s,l,receipt);
 assert.equal(l.count,952);assert.equal(p.dummyGeneratedCount,952);
 assert.equal(p.serverOwnedCount,1);assert.equal(p.excludedUnownedDummyCount,951);
 assert.deepEqual(p.entries.map(e=>e.master_character_id),[11001]);
 assert.equal(p.entries[0].display_level,1);
 assert.equal(JSON.stringify(l),before);
 assert.equal(p.globalGameApiVectorMutationAllowed,false);
});
