// Development quest-party directory. Currency, rewards and inventory are outside this contract.
export const NAMESPACE='saomd-p44869-private-dev-v1';
export const ROOM_LEASE_SECONDS=30;
export const JOIN_LEASE_SECONDS=15;
const UUID=/^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$/i;
const integer=(v,min,max)=>Number.isSafeInteger(v)&&v>=min&&v<=max;
function requireValue(ok,message){if(!ok)throw Error(message);}
export function parseCoopRequest(value){
 requireValue(value&&typeof value==='object'&&!Array.isArray(value),'Object required');
 requireValue(value.protocol===1&&value.client_build===555,'Unsupported client');
 const common=['protocol','client_build','action','session_id'];
 const fields={publish:['room_number','quest_id','difficulty'],search:['quest_id'],
  join:['room_number'],heartbeat:['room_number'],leave:['room_number'],close:['room_number']};
 requireValue(Object.hasOwn(fields,value.action),'Unknown action');
 const expected=[...common,...fields[value.action]];
 requireValue(Object.keys(value).length===expected.length&&expected.every(k=>Object.hasOwn(value,k)),'Unexpected fields');
 requireValue(typeof value.session_id==='string'&&UUID.test(value.session_id),'Invalid session');
 if(value.action!=='search')requireValue(typeof value.room_number==='string'&&/^[0-9]{5}$/.test(value.room_number),'Invalid room number');
 if(value.action==='publish'){
  requireValue(integer(value.quest_id,1,2147483647),'Invalid quest');
  requireValue(integer(value.difficulty,1,255),'Invalid difficulty');
 }
 if(value.action==='search')requireValue(integer(value.quest_id,0,2147483647),'Invalid quest filter');
 return Object.freeze({...value});
}
export function validateFreeQuest(quest,levels,conditions,difficulty){
 requireValue(quest&&integer(quest.id,1,2147483647),'Unknown quest');
 requireValue(Array.isArray(levels)&&levels.filter(x=>x.quest_id===quest.id&&x.difficulty===difficulty).length===1,'Unknown or ambiguous difficulty');
 // First room tests must not consume Access Keys or bypass unimplemented conditions.
 requireValue(Array.isArray(conditions)&&conditions.length===0,'Quest requires entry-condition integration');
 return {quest_id:quest.id,difficulty};
}
export function publicParty(row,now=Date.now()){
 requireValue(row&&row.phase==='open'&&new Date(row.expires_at).getTime()>now,'Party unavailable');
 requireValue(typeof row.room_number==='string'&&/^[0-9]{5}$/.test(row.room_number),'Invalid advertised number');
 requireValue(integer(row.native_user_id,100000000,2147483647),'Mapped host identity missing');
 requireValue(integer(row.quest_id,1,2147483647)&&integer(row.difficulty,1,255),'Invalid advertised quest');
 requireValue(integer(row.members,1,3),'Invalid player count');
 return Object.freeze({room_number:row.room_number,room_key:row.room_number,
  party_id:Number(row.room_number),host_user_id:String(row.native_user_id),
  quest_id:row.quest_id,difficulty:row.difficulty,members:row.members,max_players:3,
  namespace:NAMESPACE,region:'asia',expires_at:row.expires_at,
  battle_validated:false,rewards_enabled:false});
}
export function canReserve(room,members,playerId,sessionId,now){
 requireValue(room.phase==='open'&&new Date(room.expires_at).getTime()>now,'Party unavailable');
 requireValue(room.host_player_id!==playerId,'Host cannot join its own party');
 const active=members.filter(m=>new Date(m.expires_at).getTime()>now);
 const mine=active.find(m=>m.player_id===playerId);
 requireValue(!mine||mine.session_id===sessionId,'Account already active in another client');
 requireValue(1+active.filter(m=>m.player_id!==playerId).length<3,'Party full');
 return true;
}
