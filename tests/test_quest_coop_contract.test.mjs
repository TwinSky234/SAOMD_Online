import test from 'node:test';
import assert from 'node:assert/strict';
import {parseCoopRequest,validateFreeQuest,publicParty,nativePartyModel,canReserve} from '../supabase/functions/saomd-coop/contract.mjs';
const session='11111111-2222-4333-8444-555555555555';
const request={protocol:1,client_build:555,session_id:session,action:'join',room_number:'01234'};
test('join preserves five-digit number and rejects client identity, price, quest or capacity injection',()=>{
 assert.equal(parseCoopRequest(request).room_number,'01234');
 for(const change of [{player_id:'other'},{diamonds:500},{quest_id:1},{max_players:99},{room_number:'1234'},{room_number:'../12'},{session_id:'bad'},{client_build:240}])
  assert.throws(()=>parseCoopRequest({...request,...change}));
 assert.throws(()=>parseCoopRequest({...request,action:'__proto__'}));
});
test('initial test admission requires one exact catalog difficulty and no entry conditions',()=>{
 const q={id:4202021},levels=[{quest_id:q.id,difficulty:2}];
 assert.deepEqual(validateFreeQuest(q,levels,[],2),{quest_id:q.id,difficulty:2});
 assert.throws(()=>validateFreeQuest(q,levels,[],1));
 assert.throws(()=>validateFreeQuest(q,[...levels,...levels],[],2));
 assert.throws(()=>validateFreeQuest(q,levels,[{condition_type:15,condition:99}],2));
 assert.throws(()=>validateFreeQuest(q,levels,[{condition_type:1}],2));
});
const now=1700000000000,expiry=new Date(now+30000).toISOString();
const room={room_number:'01234',phase:'open',expires_at:expiry,host_player_id:'host',native_user_id:100000001,quest_id:4202021,difficulty:2,native_difficulty:1,members:1};
test('only live open rooms expose a mapped host and verified quest; no battle or reward claim',()=>{
 assert.equal(publicParty(room,now).party_id,1234);
 assert.equal(publicParty(room,now).rewards_enabled,false);
 assert.equal(publicParty(room,now).battle_validated,false);
 for(const change of [{phase:'closed'},{expires_at:new Date(now).toISOString()},{native_user_id:0},{members:4}])assert.throws(()=>publicParty({...room,...change},now));
});
test('native difficulty remains distinct from catalog difficulty and host wire ID is preserved',()=>{
 const p=publicParty(room,now),model=nativePartyModel(p);
 assert.equal(model.quest_level,1);assert.equal(p.difficulty,2);
 assert.equal(model.user_slot1,100000001);assert.equal(model.user_id,100000001);
 assert.equal(model.room_key,'01234');assert.equal(model.quest_key,4202021);
 assert.throws(()=>parseCoopRequest({protocol:1,client_build:555,session_id:session,action:'publish',room_number:'01234',quest_id:4202021,difficulty:2}));
});
test('reservation bounds include host, reject duplicate-account clients and expire stale members',()=>{
 const m=(id,s=session,expiryAt=expiry)=>({player_id:id,session_id:s,expires_at:expiryAt});
 assert(canReserve(room,[],'guest',session,now));
 assert(canReserve(room,[m('guest'),m('other')],'guest',session,now));
 assert.throws(()=>canReserve(room,[m('a'),m('b')],'guest',session,now));
 assert.throws(()=>canReserve(room,[m('guest','different')],'guest',session,now));
 assert.throws(()=>canReserve(room,[],'host',session,now));
 assert(canReserve(room,[m('a'),m('b',session,new Date(now-1).toISOString())],'guest',session,now));
});
