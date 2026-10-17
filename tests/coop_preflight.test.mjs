import assert from 'node:assert/strict';
import test from 'node:test';
import {readFileSync} from 'node:fs';
import {COOP_SOURCE_HASHES,parseCoopSelection,coopPreflight,readCoopSnapshot} from '../supabase/functions/saomd-api/coop_preflight.mjs';
const selection={quest_id:4750001,difficulty:2};
const fixture=()=>({sources:Object.entries(COOP_SOURCE_HASHES).map(([name,source_sha256])=>({name,source_sha256})),
 quest:{id:4750001,name:'Illfang the Kobold Lord',source_name:'quest',payload:{}},
 levels:[{quest_id:4750001,levels:[{quest_id:4750001,difficulty:2,enemy_level:30}]}],
 events:[{id:475001,quests:[{quest_id:4750001,event_id:475001}]}],
 conditions:[{quest_id:4750001,conditions:[{quest_id:4750001,condition_type:15,condition:50005,item_amount:1}]}],
 items:[],profile_rows:[{player_id:'00000000-0000-4000-8000-000000000001',
 player_code:'SAO-0A3A7E7FB70EE041F5A9',display_name:'Synthetic',diamonds:0,
 player_rank:1,rank_exp:0,favorite_character_id:11001,formation_revision:1,
 character_id:11001,native_id:123,level:1,copies:1,character_name:'Kirito',
 rarity:1,sprite_image:'1_kirito_11001',party_slot:1}]});
test('strict quest and difficulty selection rejects duplicated and inherited fields',()=>{
 assert.deepEqual(parseCoopSelection(new URL('https://x/?quest_id=4750001&difficulty=2')),selection);
 for(const query of ['quest_id=0&difficulty=2','quest_id=4750001&difficulty=0',
  'quest_id=4750001&difficulty=2&difficulty=3','quest_id=4750001&difficulty=2&toString=1',
  'quest_id=4750001&difficulty=256','quest_id=4750001e0&difficulty=2'])
  assert.throws(()=>parseCoopSelection(new URL('https://x/?'+query)));
});
test('missing Access Key is visible before connecting and grants nothing',()=>{
 const s=fixture(),before=structuredClone(s),r=coopPreflight(s,selection);
 assert.equal(r.entry.items_satisfied,false);
 assert.deepEqual(r.entry.requirements,[{item_id:50005,required:1,available:0,satisfied:false}]);
 assert.ok(r.blockers.includes('insufficient-entry-items'));
 assert.equal(r.connection_authorized,false);assert.equal(r.room_ticket,null);
 assert.equal(r.rewards_enabled,false);assert.equal(r.entry.items_consumed,false);
 assert.deepEqual(s,before);
});
test('sufficient items never turn an advisory read into room admission',()=>{
 const s=fixture();s.items=[{item_id:50005,amount:1}];
 const r=coopPreflight(s,selection);assert.equal(r.entry.items_satisfied,true);
 assert.equal(r.connection_authorized,false);assert.equal(s.items[0].amount,1);
 assert.ok(r.blockers.includes('native-room-initialization-unverified'));
});
test('known source with no entry-condition row supports genuinely free quests',()=>{
 const s=fixture();s.conditions=[];const r=coopPreflight(s,selection);
 assert.deepEqual(r.entry.requirements,[]);assert.equal(r.entry.items_satisfied,true);
});
test('catalog versions, missing records, ambiguous event membership and difficulty fail closed',()=>{
 for(const mutate of [s=>s.sources.pop(),s=>s.sources[0].source_sha256='a'.repeat(64),
  s=>s.quest=null,s=>s.levels=[],s=>s.levels[0].levels[0].difficulty=3,
  s=>s.events=[],s=>s.events.push(structuredClone(s.events[0])),
  s=>s.conditions.push(structuredClone(s.conditions[0]))]){
  const s=fixture();mutate(s);assert.throws(()=>coopPreflight(s,selection));
 }
});
test('unsupported conditions remain explicit blockers',()=>{
 const s=fixture();s.conditions[0].conditions=[{quest_id:4750001,condition_type:99}];
 const r=coopPreflight(s,selection);assert.deepEqual(r.entry.unsupported_condition_types,[99]);
 assert.ok(r.blockers.includes('unsupported-entry-condition'));assert.equal(r.connection_authorized,false);
});
test('malformed balances, duplicate conditions and unowned parties are rejected',()=>{
 for(const mutate of [s=>s.items=[{item_id:50005,amount:-1}],
  s=>s.items=[{item_id:50005,amount:2**53}],s=>s.profile_rows[0].party_slot=null,
  s=>s.profile_rows[0].player_code=null,
  s=>s.conditions[0].conditions.push({...s.conditions[0].conditions[0]})]){
  const s=fixture();mutate(s);assert.throws(()=>coopPreflight(s,selection));
 }
});
test('snapshot query binds authenticated identity and selection, and contains no mutations',async()=>{
 let captured;
 await readCoopSnapshot(async(strings,...values)=>{captured={strings,values};return [{snapshot:{}}];},
  '00000000-0000-4000-8000-000000000001',4750001);
 assert.ok(captured.values.includes(4750001));
 assert.equal(captured.values.filter(x=>x==='00000000-0000-4000-8000-000000000001').length,2);
 assert.doesNotMatch(captured.strings.join('?'),/\b(insert|update|delete|truncate|alter|drop)\b/i);
});
test('actual public database catalog validates with a synthetic owned profile only',()=>{
 const snapshot=JSON.parse(readFileSync(new URL('./fixtures/coop-public-catalog-4202021.json',import.meta.url)));
 // This read used an absent all-zero UUID: no live player information collected.
 assert.deepEqual(snapshot.profile_rows,[]);assert.deepEqual(snapshot.items,[]);
 assert.throws(()=>coopPreflight(snapshot,{quest_id:4202021,difficulty:2}),/Profile unavailable/);
 snapshot.profile_rows=fixture().profile_rows;
 const r=coopPreflight(snapshot,{quest_id:4202021,difficulty:2});
 assert.equal(r.selection.event_id,420201);assert.equal(r.level.enemy_level,30);
 assert.equal(r.entry.items_satisfied,true);assert.equal(r.connection_authorized,false);
});
