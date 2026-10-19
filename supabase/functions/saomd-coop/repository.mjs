import {validateFreeQuest,publicParty,canReserve,ROOM_LEASE_SECONDS,JOIN_LEASE_SECONDS} from './contract.mjs';
// This directory tracks client-reported development rooms. Photon remains the
// transport authority; a reservation is not evidence of successful game joining.
export async function freeQuest(sql,questId,difficulty){
 const rows=await sql`select q.id,
  (select coalesce(jsonb_agg(level),'[]'::jsonb) from saomd.master_records r
   cross join lateral jsonb_array_elements(r.payload->'levels') level
   where r.source_name='quest_level' and r.collection='items' and r.record_key=${String(questId)}) as levels,
  (select coalesce(jsonb_agg(entry),'[]'::jsonb) from saomd.master_records r
   cross join lateral jsonb_array_elements(r.payload->'conditions') entry
   where r.source_name='quest_condition' and r.collection='quest_conditions' and r.record_key=${String(questId)}) as conditions
  from saomd.quests q where q.id=${questId}`;
 if(rows.length!==1)throw Error('Unknown quest');
 return validateFreeQuest(rows[0],rows[0].levels,rows[0].conditions,difficulty);
}
async function view(sql,number){
 const rows=await sql`select r.*,i.native_user_id,p.display_name,
  1+(select count(*)::int from saomd.coop_members m where m.room_number=r.room_number and m.expires_at>now()) as members
  from saomd.coop_rooms r join saomd.multiplayer_identities i on i.player_id=r.host_player_id
  join saomd.players p on p.id=r.host_player_id
  where r.room_number=${number}`;
 if(rows.length!==1)throw Error('Party unavailable');
 return publicParty(rows[0]);
}
export async function directoryAction(sql,playerId,request){
 const {action,room_number:number,session_id:session}=request;
 if(action==='search'){
  const rows=await sql`select r.*,i.native_user_id,p.display_name,
   1+(select count(*)::int from saomd.coop_members m where m.room_number=r.room_number and m.expires_at>now()) as members
   from saomd.coop_rooms r join saomd.multiplayer_identities i on i.player_id=r.host_player_id
   join saomd.players p on p.id=r.host_player_id
   where r.phase='open' and r.expires_at>now() and r.host_player_id<>${playerId}
   and (${request.quest_id}::bigint=0 or r.quest_id=${request.quest_id})
   order by r.updated_at desc limit 32`;
  return {parties:rows.filter(r=>r.members<3).map(r=>publicParty(r)),reservation:false};
 }
 if(action==='publish')await freeQuest(sql,request.quest_id,request.difficulty);
 return sql.begin(async tx=>{
  // Serialize all advertisements for a number, including its initially absent row.
  await tx`select pg_advisory_xact_lock(555,${Number(number)}::int)`;
  const rows=await tx`select * from saomd.coop_rooms where room_number=${number} for update`;
  const room=rows[0],now=Date.now();
  if(action==='publish'){
   const same=room&&room.host_player_id===playerId&&room.session_id===session;
   if(room&&new Date(room.expires_at).getTime()>now&&!same)throw Error('Party number already active');
   if(same&&(room.phase!=='open'||room.quest_id!==request.quest_id||room.difficulty!==request.difficulty||room.native_difficulty!==request.native_difficulty))throw Error('Party quest changed');
   if(room&&!same){await tx`delete from saomd.coop_members where room_number=${number}`;}
   await tx`insert into saomd.coop_rooms(room_number,host_player_id,session_id,quest_id,difficulty,native_difficulty,phase,expires_at)
    values(${number},${playerId},${session},${request.quest_id},${request.difficulty},${request.native_difficulty},'open',now()+${ROOM_LEASE_SECONDS}*interval '1 second')
    on conflict(room_number) do update set host_player_id=excluded.host_player_id,session_id=excluded.session_id,
     quest_id=excluded.quest_id,difficulty=excluded.difficulty,native_difficulty=excluded.native_difficulty,phase='open',expires_at=excluded.expires_at,updated_at=now()`;
   return {party:await view(tx,number),reservation:false};
  }
  if(!room||room.phase!=='open'||new Date(room.expires_at).getTime()<=now)throw Error('Party unavailable');
  const host=room.host_player_id===playerId&&room.session_id===session;
  if(action==='close'||action==='leave'){
   if(host){await tx`update saomd.coop_rooms set phase='closed',expires_at=now(),updated_at=now() where room_number=${number}`;}
   else if(action==='leave'){await tx`delete from saomd.coop_members where room_number=${number} and player_id=${playerId} and session_id=${session}`;}
   else throw Error('Host session required');
   return {left:true,reservation:false};
  }
  if(host){
   if(action!=='heartbeat')throw Error('Host cannot join its own party');
   await tx`update saomd.coop_rooms set expires_at=now()+${ROOM_LEASE_SECONDS}*interval '1 second',updated_at=now() where room_number=${number}`;
   return {party:await view(tx,number),reservation:false};
  }
  const members=await tx`select player_id,session_id,expires_at from saomd.coop_members where room_number=${number}`;
  canReserve(room,members,playerId,session,now);
  if(action==='heartbeat'&&!members.some(m=>m.player_id===playerId&&m.session_id===session&&new Date(m.expires_at).getTime()>now))throw Error('Reservation expired');
  await freeQuest(tx,room.quest_id,room.difficulty);
  await tx`delete from saomd.coop_members where room_number=${number} and expires_at<=now()`;
  await tx`insert into saomd.coop_members(room_number,player_id,session_id,expires_at)
   values(${number},${playerId},${session},now()+${JOIN_LEASE_SECONDS}*interval '1 second')
   on conflict(room_number,player_id) do update set session_id=excluded.session_id,expires_at=excluded.expires_at`;
  return {party:await view(tx,number),reservation:true};
 });
}
