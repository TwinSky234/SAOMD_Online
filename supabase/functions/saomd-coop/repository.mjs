import {validateFreeQuest,publicParty,canReserve,ROOM_LEASE_SECONDS,JOIN_LEASE_SECONDS} from './contract.mjs';
// This directory tracks client-reported development rooms. Photon remains the
// transport authority; a reservation is not evidence of successful game joining.
const guildRankingBuild=61104;
const firstGuildRankingQuest=4901001;
const lastGuildRankingQuest=4916004;
const originalEventMaster='99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873';
const originalScoreMaster='fa368c850e43757d488e033c8ff93b5b4b86f27790f2660253c04ed63f5ce10b';

// Reserve the archived quest range even on older builds or between seasons.
// Only the exact signed season and difficulty below can admit a ranking room.
const guildRankingQuest=quest=>quest>=firstGuildRankingQuest&&quest<=lastGuildRankingQuest;

function activeGuildRankingQuests(sql,build){
 return sql`select rule.quest_id,rule.quest_difficulty
   from saomd.ios_content_packs p
   join saomd.master_records e on e.source_name='event' and e.collection='items'
    and e.record_key=p.original_content_id::text and e.payload->>'type'='4' and e.payload->>'is_ranking'='1'
   join saomd.asset_sources ea on ea.name=e.source_name and ea.source_sha256=${originalEventMaster}
   join saomd.master_records s on s.source_name='event_quest_score' and s.collection='items' and s.record_key=e.record_key
   join saomd.asset_sources sa on sa.name=s.source_name and sa.source_sha256=${originalScoreMaster}
   cross join lateral jsonb_to_recordset(s.payload->'quest_scores') rule(event_id bigint,quest_id bigint,quest_difficulty smallint)
   where ${build}::integer>=${guildRankingBuild}::integer and ${build} between p.min_client_build and p.max_client_build
    and p.kind='ranking' and p.source_sha256=${originalScoreMaster} and p.enabled and p.dependencies_verified
    and p.status='published' and p.starts_at<=statement_timestamp() and p.ends_at>statement_timestamp()
    and p.original_content_id between 490101 and 491601 and p.original_content_id%100=1
    and rule.event_id=p.original_content_id and rule.quest_difficulty=2
    and not exists(select 1 from saomd.ios_content_packs newer where newer.id=p.id and newer.revision>p.revision)
   group by rule.quest_id,rule.quest_difficulty having count(*)=1`;
}

async function requireGuildRankingRoom(sql,build,quest,difficulty,nativeDifficulty,host,guest,session,recruiting){
 if(build<guildRankingBuild||difficulty!==2||nativeDifficulty!==1)throw Error('Guild Ranking client or difficulty unavailable');
 const [eligible]=await sql`with active_guild_quests as (${activeGuildRankingQuests(sql,build)})
  select h.guild_id from active_guild_quests q
  join saomd.guild_members h on h.player_id=${host}
  join saomd.guild_members g on g.player_id=${guest} and g.guild_id=h.guild_id
  where (q.quest_id,q.quest_difficulty)=(${quest},${difficulty})
   and (not ${recruiting} or not exists(
    select 1 from saomd.guild_coop_departures d where d.session_id=${session}))
  for share of h,g`;
 if(!eligible)throw Error('Guild Ranking room unavailable');
}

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
async function castleScope(sql,playerId,questId){
 const [castle]=await sql`select event_id from saomd.guild_castle_floors where quest_id=${questId}`;
 if(!castle)return null;
 const [eligible]=await sql`select * from saomd.guild_castle_room_eligibility(${playerId},${questId})`;
 if(!eligible)throw Error('Guild castle checkpoint unavailable');
 return eligible;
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
export async function directoryAction(sql,playerId,request,build=0){
 const {action,room_number:number,session_id:session}=request;
 if(action==='search'){
  const rows=await sql`with active_guild_quests as (${activeGuildRankingQuests(sql,build)})
   select r.*,i.native_user_id,p.display_name,
   1+(select count(*)::int from saomd.coop_members m where m.room_number=r.room_number and m.expires_at>now()) as members
   from saomd.coop_rooms r join saomd.multiplayer_identities i on i.player_id=r.host_player_id
   join saomd.players p on p.id=r.host_player_id
   where r.phase='open' and r.expires_at>now() and r.host_player_id<>${playerId}
   and (${request.quest_id}::bigint=0 or r.quest_id=${request.quest_id})
   and (not ${request.friends_only===true} or exists (
    select 1 from saomd.player_follows sent join saomd.player_follows received
      on received.player_id=sent.followed_player_id and received.followed_player_id=sent.player_id
    where sent.player_id=${playerId} and sent.followed_player_id=r.host_player_id))
   and case when r.guild_castle_window_id is not null then
       (${request.guild_only===true} or ${request.friends_only===true} or ${request.quest_id}>0)
       and not exists (select 1 from saomd.guild_coop_departures d where d.session_id=r.session_id)
       and exists (select 1 from saomd.guild_castle_room_eligibility(${playerId},r.quest_id) e
         where e.window_id=r.guild_castle_window_id and e.guild_id=r.guild_castle_guild_id)
       and exists (select 1 from saomd.guild_castle_room_eligibility(r.host_player_id,r.quest_id) e
         where e.window_id=r.guild_castle_window_id and e.guild_id=r.guild_castle_guild_id)
     when r.quest_id between ${firstGuildRankingQuest} and ${lastGuildRankingQuest} then
       (${request.guild_only===true} or ${request.friends_only===true} or ${request.quest_id}>0)
       and r.native_difficulty=1
       and exists (select 1 from active_guild_quests q where (q.quest_id,q.quest_difficulty)=(r.quest_id,r.difficulty))
       and exists (select 1 from saomd.guild_members h join saomd.guild_members g using(guild_id)
         where h.player_id=r.host_player_id and g.player_id=${playerId})
       and not exists (select 1 from saomd.guild_coop_departures d where d.session_id=r.session_id)
     else not ${request.guild_only===true}
     end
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
   const scope=await castleScope(tx,playerId,request.quest_id);
   if(scope&&(request.difficulty!==2||request.native_difficulty!==1||request.castle_support!==true))throw Error('Guild castle difficulty or client unavailable');
   if(guildRankingQuest(request.quest_id))await requireGuildRankingRoom(tx,build,request.quest_id,request.difficulty,
    request.native_difficulty,playerId,playerId,session,true);
   const same=room&&room.host_player_id===playerId&&room.session_id===session;
   if(room&&new Date(room.expires_at).getTime()>now&&!same)throw Error('Party number already active');
   if(same&&(room.phase!=='open'||room.quest_id!==request.quest_id||room.difficulty!==request.difficulty||room.native_difficulty!==request.native_difficulty||room.guild_castle_window_id!==(scope?.window_id??null)||room.guild_castle_guild_id!==(scope?.guild_id??null)))throw Error('Party quest changed');
   if(room&&!same){await tx`delete from saomd.coop_members where room_number=${number}`;}
   await tx`insert into saomd.coop_rooms(room_number,host_player_id,session_id,quest_id,difficulty,native_difficulty,phase,expires_at,guild_castle_window_id,guild_castle_guild_id)
    values(${number},${playerId},${session},${request.quest_id},${request.difficulty},${request.native_difficulty},'open',now()+${ROOM_LEASE_SECONDS}*interval '1 second',${scope?.window_id??null},${scope?.guild_id??null})
    on conflict(room_number) do update set host_player_id=excluded.host_player_id,session_id=excluded.session_id,
     quest_id=excluded.quest_id,difficulty=excluded.difficulty,native_difficulty=excluded.native_difficulty,phase='open',expires_at=excluded.expires_at,updated_at=now(),
     guild_castle_window_id=excluded.guild_castle_window_id,guild_castle_guild_id=excluded.guild_castle_guild_id`;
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
  if(room.guild_castle_window_id!==null&&action==='join'){
   if(request.castle_support!==true)throw Error('Guild castle client unavailable');
   const [departure]=await tx`select 1 from saomd.guild_coop_departures where session_id=${room.session_id}`;
   const eligible=await castleScope(tx,playerId,room.quest_id);
   const leader=await castleScope(tx,room.host_player_id,room.quest_id);
   if(departure||eligible?.window_id!==room.guild_castle_window_id||eligible.guild_id!==room.guild_castle_guild_id||
      leader?.window_id!==room.guild_castle_window_id||leader.guild_id!==room.guild_castle_guild_id)throw Error('Guild castle room unavailable');
  }
  if(guildRankingQuest(room.quest_id))await requireGuildRankingRoom(tx,build,room.quest_id,room.difficulty,
   room.native_difficulty,room.host_player_id,playerId,room.session_id,action==='join');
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
