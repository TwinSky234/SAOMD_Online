import assert from 'node:assert/strict';
import test from 'node:test';
import {directoryAction} from './repository.mjs';

const host='2b68bd16-cc8b-418a-92eb-e5a59df2a256';
const guest='d88d7b36-84f2-4d1b-82b4-990d9cf1931d';
const session='095729d9-4154-487e-b3de-a02ae75d1031';
const guestSession='9054cbaa-ce13-411e-bfd4-35dad4003a48';
const quest=4901001;
const publish={action:'publish',room_number:'34015',session_id:session,quest_id:quest,difficulty:2,native_difficulty:1};
const join={action:'join',room_number:'34015',session_id:guestSession};

function repository({room=false,rankingEligible=true,questID=quest}={}){
 const queries=[];
 const advertisement={
  phase:'open',expires_at:new Date(Date.now()+60_000),room_number:'34015',quest_id:questID,
  host_player_id:host,session_id:session,native_user_id:123456789,display_name:'Host',
  members:1,difficulty:2,native_difficulty:1,guild_castle_window_id:null,guild_castle_guild_id:null,
 };
 const sql=(parts,...parameters)=>{
  const query=parts.join('?');
  if(query.includes('select rule.quest_id,rule.quest_difficulty'))return {query,parameters};
  queries.push({query,parameters});
  if(query.includes('from saomd.quests q'))return [{
   id:questID,levels:[{quest_id:questID,difficulty:2}],conditions:[],
  }];
  if(query.includes('select * from saomd.coop_rooms'))return room?[advertisement]:[];
  if(query.includes('select h.guild_id')){
   const [scope,leader,visitor,requestedQuest,difficulty,recruiting,departure]=parameters;
   assert.match(scope.query,/having count\(\*\)=1/);
   assert.ok(scope.parameters.includes(61104));
   assert.equal(leader,host);
   assert.ok(visitor===host||visitor===guest);
   assert.equal(requestedQuest,questID);
   assert.equal(difficulty,2);
   assert.equal(recruiting,true);
   assert.equal(departure,session);
   return rankingEligible?[{guild_id:100}]:[];
  }
  if(query.includes('select r.*,i.native_user_id'))return [advertisement];
  return [];
 };
 sql.begin=async work=>work(sql);
 const wrote=()=>queries.some(record=>/insert into saomd.coop_(rooms|members)/.test(record.query));
 return {sql,wrote,queries};
}

test('mode-4 publish rejects older clients, mismatched difficulty, and missing guild eligibility',async()=>{
 const gated=repository();
 await assert.rejects(()=>directoryAction(gated.sql,host,publish,61103),/client or difficulty/);
 await assert.rejects(()=>directoryAction(gated.sql,host,{...publish,native_difficulty:2},61104),/client or difficulty/);
 assert.equal(gated.wrote(),false);
 const ineligible=repository({rankingEligible:false});
 await assert.rejects(()=>directoryAction(ineligible.sql,host,publish,61104),/room unavailable/);
 assert.equal(ineligible.wrote(),false);
 const eligible=repository();
 const result=await directoryAction(eligible.sql,host,publish,61104);
 assert.equal(result.party.quest_id,quest);
 assert.equal(eligible.wrote(),true);
});

test('a direct room number cannot bypass the event or same-guild join check',async()=>{
 const ineligible=repository({room:true,rankingEligible:false});
 await assert.rejects(()=>directoryAction(ineligible.sql,guest,join,61104),/room unavailable/);
 assert.equal(ineligible.wrote(),false);
 const old=repository({room:true});
 await assert.rejects(()=>directoryAction(old.sql,guest,join,61103),/client or difficulty/);
 assert.equal(old.wrote(),false);
 const eligible=repository({room:true});
 assert.equal((await directoryAction(eligible.sql,guest,join,61104)).reservation,true);
 assert.equal(eligible.wrote(),true);
});

test('Guild Only search includes the guild ranking branch and still checks castle eligibility',async()=>{
 const route=repository({room:true});
 await directoryAction(route.sql,guest,{action:'search',guild_only:true,quest_id:quest},61104);
 const [{query,parameters:[scope]}]=route.queries;
 assert.match(scope.query,/status='published'/);
 assert.match(scope.query,/quest_difficulty=2/);
 assert.match(query,/guild_castle_room_eligibility/);
 assert.match(query,/join saomd\.guild_members g using\(guild_id\)/);
 assert.match(query,/from active_guild_quests q where \(q\.quest_id,q\.quest_difficulty\)=\(r\.quest_id,r\.difficulty\)/);
 assert.match(query,/from saomd\.guild_coop_departures/);
});

test('older clients can still publish an ordinary room',async()=>{
 const ordinary=4001091;
 const route=repository({questID:ordinary});
 const result=await directoryAction(route.sql,host,{...publish,quest_id:ordinary},61103);
 assert.equal(result.party.quest_id,ordinary);
 assert.equal(route.wrote(),true);
 assert.equal(route.queries.some(record=>record.query.includes('select h.guild_id')),false);
});
