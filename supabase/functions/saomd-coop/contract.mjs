// Development quest-party directory. Currency, rewards and inventory are outside this contract.
export const NAMESPACE='saomd-p44869-private-dev-v1';
// iOS renews every 30 seconds from its Photon frame callback. Give it
// two missed renewals and time for the next request to reach the directory.
export const ROOM_LEASE_SECONDS=95;
export const JOIN_LEASE_SECONDS=95;
const UUID=/^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$/i;
const integer=(v,min,max)=>Number.isSafeInteger(v)&&v>=min&&v<=max;
function requireValue(ok,message){if(!ok)throw Error(message);}
export function parseCoopRequest(value){
 requireValue(value&&typeof value==='object'&&!Array.isArray(value),'Object required');
 requireValue(value.protocol===1&&value.client_build===555,'Unsupported client');
 const common=['protocol','client_build','action','session_id'];
 const fields={publish:['room_number','quest_id','difficulty','native_difficulty'],search:['quest_id'],
  join:['room_number'],heartbeat:['room_number'],leave:['room_number'],close:['room_number']};
 requireValue(Object.hasOwn(fields,value.action),'Unknown action');
 const expected=[...common,...fields[value.action]];
 if(value.action==='search'&&value.guild_only===true)expected.push('guild_only');
 if(value.action==='search'&&value.friends_only===true)expected.push('friends_only');
 requireValue(!(value.guild_only&&value.friends_only),'Select one room filter');
 if(['publish','join'].includes(value.action)&&value.castle_support===true)expected.push('castle_support');
 requireValue(Object.keys(value).length===expected.length&&expected.every(k=>Object.hasOwn(value,k)),'Unexpected fields');
 requireValue(typeof value.session_id==='string'&&UUID.test(value.session_id),'Invalid session');
 if(value.action!=='search')requireValue(typeof value.room_number==='string'&&/^[0-9]{5}$/.test(value.room_number),'Invalid room number');
 if(value.action==='publish'){
  requireValue(integer(value.quest_id,1,2147483647),'Invalid quest');
  requireValue(integer(value.difficulty,1,255),'Invalid difficulty');
  requireValue(integer(value.native_difficulty,1,255),'Invalid native difficulty');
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
 requireValue(integer(row.native_difficulty,1,255),'Invalid native difficulty');
 requireValue(integer(row.members,1,3),'Invalid player count');
 return Object.freeze({room_number:row.room_number,room_key:row.room_number,
  party_id:Number(row.room_number),host_user_id:String(row.native_user_id),
  quest_id:row.quest_id,difficulty:row.difficulty,members:row.members,max_players:3,
  native_difficulty:row.native_difficulty,
  host_name:typeof row.display_name==='string'?row.display_name.slice(0,64):'Player',
  namespace:NAMESPACE,region:'asia',expires_at:row.expires_at,
  battle_validated:false,rewards_enabled:false});
}
export function nativePartyModel(party){
 requireValue(integer(party.native_difficulty,1,255),'Native difficulty missing');
 return {id:party.party_id,user_id:Number(party.host_user_id),room_name:party.host_name,
  room_key:party.room_key,status:1,quest_key:party.quest_id,quest_level:party.native_difficulty,
  assets_version:'',user_slot1:Number(party.host_user_id),user_slot2:0,user_slot3:0,
  user_slot1_lock:1,user_slot2_lock:0,user_slot3_lock:0,comment:''};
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
