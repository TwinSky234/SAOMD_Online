import {test} from 'node:test';
import assert from 'node:assert/strict';
import {previewRegisteredOwnedRoster} from '../client/registered_owned_roster_policy.mjs';

const playerId='8327544b-108a-4d22-9707-3c94e04260da';
const playerCode='SAO-0A3A7E7FB70EE041F5A9';
const server=()=>({
  version:1,build:555,scope:'registered-owned-profile',complete:true,
  player:{id:playerId,player_code:playerCode,display_name:'Adventurer',rank:1,
    rank_exp:0,diamonds:0},
  formation_revision:1,
  favorite_character_id:11001,
  inventory:[{character_id:11001,backend_owned_id:68996,
    name:'Kirito',rarity:1,sprite_image:'1_kirito_11001',level:1,copies:1}],
  party:[{slot:1,character_id:11001,backend_owned_id:68996}],
});
const local=()=>({
  version:1,build:555,scope:'client-character-identities-and-levels',
  complete:true,count:3,gameApiDiamonds:0,characters:[
    {id:1,master_character_id:36011,level:100},
    {id:71,master_character_id:11001,level:70},
    {id:72,master_character_id:12001,level:80},
  ],
});
const opts=()=>({playerId,playerCode});
test('one server-owned Kirito maps by master ID, never imports other offline entries',()=>{
  const p=previewRegisteredOwnedRoster(server(),local(),opts());
  assert.equal(p.backendOwnedCount,1);
  assert.equal(p.localDummyDriverCount,3);
  assert.equal(p.ignoredUnownedLocalCount,2);
  assert.deepEqual(p.mapped,[{character_id:11001,backend_owned_id:68996,
    local_owned_id:71,desired_level:1,dummy_generated_level:70,copies:1}]);
  assert.deepEqual(p.party,[{slot:1,character_id:11001,backend_owned_id:68996,local_owned_id:71}]);
  assert.equal(p.favorite_character_id,11001);
  assert.equal(p.player_rank,1);
  assert.equal(p.formation_revision,1);
  assert.equal(p.allOwnedMapped,true);
  assert.equal(p.nativeMutationAllowed,false);
  assert.equal(p.backendMergeAllowed,false);
  assert.equal(p.scoutEnabled,false);
  assert.ok(!JSON.stringify(p).includes(playerId));
  assert.ok(!JSON.stringify(p).includes('token'));
});
test('cannot reconcile a different player UUID or public code',()=>{
  assert.throws(()=>previewRegisteredOwnedRoster(server(),local(),{playerId:'9f91a54d-108a-4d22-9707-3c94e04260da',playerCode}),/receipt mismatch/);
  assert.throws(()=>previewRegisteredOwnedRoster(server(),local(),{playerId,playerCode:'SAO-FFFFFFFFFFFFFFFFFFFF'}),/receipt mismatch/);
});
test('incomplete server or native snapshots fail closed',()=>{
  assert.throws(()=>previewRegisteredOwnedRoster({...server(),complete:false},local(),opts()),/Incomplete authenticated/);
  assert.throws(()=>previewRegisteredOwnedRoster(server(),{...local(),count:2},opts()),/Incomplete local/);
  assert.throws(()=>previewRegisteredOwnedRoster({...server(),inventory:[]},local(),opts()),/Missing or unbounded/);
});
test('server rank 256 is rejected; rank and character level remain independent',()=>{
  assert.throws(()=>previewRegisteredOwnedRoster({...server(),player:{...server().player,rank:256}},local(),opts()),/player rank/);
  assert.equal(previewRegisteredOwnedRoster(server(),local(),opts()).mapped[0].desired_level,1);
});
test('backend may own a character missing from DummyDriver, but preview cannot commit it',()=>{
  const p=previewRegisteredOwnedRoster(server(),{...local(),count:1,characters:local().characters.slice(0,1)},opts());
  assert.equal(p.allOwnedMapped,false);
  assert.deepEqual(p.missing,[{character_id:11001,backend_owned_id:68996,desired_level:1}]);
  assert.equal(p.party[0].local_owned_id,null);
});
test('duplicate local masters or local IDs are rejected',()=>{
  const l=local();
  l.characters[2].master_character_id=11001;
  assert.throws(()=>previewRegisteredOwnedRoster(server(),l,opts()),/Ambiguous local mapping/);
  l.characters[2].master_character_id=12001;l.characters[2].id=71;
  assert.throws(()=>previewRegisteredOwnedRoster(server(),l,opts()),/Ambiguous local mapping/);
});
test('unowned or inconsistent first party slot is rejected',()=>{
  const s=server();s.party=[{slot:1,character_id:99999,backend_owned_id:68997}];
  assert.throws(()=>previewRegisteredOwnedRoster(s,local(),opts()),/Party must contain/);
  s.party=[{slot:1,character_id:11001,backend_owned_id:68997}];
  assert.throws(()=>previewRegisteredOwnedRoster(s,local(),opts()),/Party owned-ID/);
  s.party=[{slot:2,character_id:11001,backend_owned_id:68996}];
  assert.throws(()=>previewRegisteredOwnedRoster(s,local(),opts()),/first party member/);
});
test('unowned favourite rejected and no fallback from DummyDriver is used',()=>{
  const s=server();s.favorite_character_id=36011;
  assert.throws(()=>previewRegisteredOwnedRoster(s,local(),opts()),/Favourite is not owned/);
});

test('starter Kirito is not locked into party or favourite after another owned character arrives',()=>{
  const s=server();
  // Backend now legitimately owns both starter Kirito and another earned member.
  s.inventory.push({character_id:12001,backend_owned_id:68997,
    name:'Another owned member',rarity:2,sprite_image:'owned_12001',level:7,copies:1});
  s.party=[{slot:1,character_id:12001,backend_owned_id:68997}];
  s.favorite_character_id=12001;
  const p=previewRegisteredOwnedRoster(s,local(),opts());
  assert.equal(p.backendOwnedCount,2);
  assert.deepEqual(p.party,[{slot:1,character_id:12001,backend_owned_id:68997,local_owned_id:72}]);
  assert.equal(p.favorite_character_id,12001);
  assert.ok(p.mapped.some(m=>m.character_id===11001&&m.local_owned_id===71));
  assert.ok(p.mapped.some(m=>m.character_id===12001&&m.local_owned_id===72&&m.desired_level===7));
  assert.equal(p.ignoredUnownedLocalCount,1);
  assert.equal(p.allOwnedMapped,true);
  assert.equal(p.nativeMutationAllowed,false);
});

test('missing or unsafe formation version fails native preview closed',()=>{
 assert.throws(()=>previewRegisteredOwnedRoster({...server(),formation_revision:undefined},local(),opts()),/formation revision/);
 assert.throws(()=>previewRegisteredOwnedRoster({...server(),formation_revision:9007199254740991},local(),opts()),/formation revision/);
});
