export const guildCastleBuild=61045;
export const guildCastleStage='1895554c9729b061b7bedba90caaf11e25646511efde7fca5138efbf1064e39b';
export const castleEvent=event=>event===450101||event===450201;
export const castleQuest=quest=>Number.isInteger(quest)&&castleEvent(Math.floor((quest-1)/1000)*100+1)&&quest%1000>=1&&quest%1000<=15;
export const castleFloors=[0,2,4,5,7,9,10,12,14,15,17,19,20,22,24,25];
const uuid=/^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$/;
const rankThresholds=[0,200,400,600,800,1000,1250,1500,1750,2000];
const proof=floor=>10*floor;
const integer=(x,min,max)=>Number.isSafeInteger(x)&&x>=min&&x<=max;
export class GuildCastleError extends Error {
 constructor(status,message){super(message);this.status=status;}
}
const check=(ok,message)=>{if(!ok)throw new GuildCastleError(409,message);};
export function validGuildCastleStage(quest,stage,outcome) {
 if(!castleQuest(quest)||!Number.isSafeInteger(stage))return false;
 const i=quest%1000;
 const count=castleFloors[i]-castleFloors[i-1];
 const number=stage-quest*100;
 return number>=1&&number<=count&&(outcome!=='success'||number===count);
}
export async function sendCastleInvite(db, player, input) {
 if(!castleEvent(input.master_event_id)||!integer(input.user_id,100000000,2147483647)||
    typeof input.room_number!=='string'||!/^\d{5}$/.test(input.room_number)||!uuid.test(input.session_id??''))
   throw new GuildCastleError(422,'Invalid castle invitation');
 return db.begin(async tx=>{
   const [room]=await tx`select r.room_number,r.session_id,target.player_id as recipient
     from saomd.coop_rooms r
     join saomd.guild_castle_floors f on f.quest_id=r.quest_id
     join saomd.multiplayer_identities target on target.native_user_id=${input.user_id}
     join lateral saomd.guild_castle_room_eligibility(${player},r.quest_id) host
       on host.window_id=r.guild_castle_window_id and host.guild_id=r.guild_castle_guild_id
     join lateral saomd.guild_castle_room_eligibility(target.player_id,r.quest_id) guest
       on guest.window_id=host.window_id and guest.guild_id=host.guild_id
     where r.room_number=${input.room_number} and r.session_id=${input.session_id}
       and r.host_player_id=${player} and r.phase='open' and r.expires_at>now()
       and f.event_id=${input.master_event_id} and target.player_id<>r.host_player_id
       and not exists(select 1 from saomd.guild_coop_departures d where d.session_id=r.session_id)
       and not exists(select 1 from saomd.coop_members m where m.room_number=r.room_number
         and m.player_id=target.player_id and m.expires_at>now())
       and (select count(*) from saomd.coop_members m where m.room_number=r.room_number and m.expires_at>now())<2
     for update of r`;
   check(room,'That guildmate cannot join this castle room');
   await tx`insert into saomd.guild_castle_room_invites(room_number,room_session_id,recipient_id)
     values(${room.room_number},${room.session_id},${room.recipient})
     on conflict(room_number,recipient_id) do update
       set room_session_id=excluded.room_session_id,sent_at=now()
       where saomd.guild_castle_room_invites.room_session_id<>excluded.room_session_id
          or saomd.guild_castle_room_invites.sent_at<now()-interval '2 minutes'`;
   return {};
 });
}
export function readCastleInvites(db, player) {
 return db`select r.room_number,r.session_id,f.event_id,p.display_name as host_name,
    extract(epoch from least(r.expires_at,n.sent_at+interval '2 minutes'))::int as expires_at
   from saomd.guild_castle_room_invites n join saomd.coop_rooms r
     on r.room_number=n.room_number and r.session_id=n.room_session_id
   join saomd.players p on p.id=r.host_player_id
   join saomd.guild_castle_floors f on f.quest_id=r.quest_id
   join lateral saomd.guild_castle_room_eligibility(${player},r.quest_id) guest
     on guest.window_id=r.guild_castle_window_id and guest.guild_id=r.guild_castle_guild_id
   join lateral saomd.guild_castle_room_eligibility(r.host_player_id,r.quest_id) host
     on host.window_id=guest.window_id and host.guild_id=guest.guild_id
   where n.recipient_id=${player} and n.sent_at>now()-interval '2 minutes'
     and r.phase='open' and r.expires_at>now()
     and not exists(select 1 from saomd.guild_coop_departures d where d.session_id=r.session_id)
     and not exists(select 1 from saomd.coop_members m where m.room_number=r.room_number
       and m.player_id=${player} and m.expires_at>now())
     and (select count(*) from saomd.coop_members m where m.room_number=r.room_number and m.expires_at>now())<2
   order by n.sent_at desc limit 5`;
}
export async function readCastleStatuses(db,player,build) {
 if(!Number.isInteger(build)||build<guildCastleBuild)return [];
 const active=await db`select w.id,w.event_id,w.ends_at,m.guild_id,e.payload as event,i.native_user_id,
   coalesce(p.cleared_checkpoint,0)::int as checkpoint,coalesce(p.best_checkpoint,0)::int as best,
   p.locked_loadout,p.active_session_id,p.last_approved_at
   from saomd.guild_castle_windows w join saomd.guild_members m on m.player_id=${player}
   join saomd.multiplayer_identities i on i.player_id=m.player_id
   join saomd.master_records e on e.source_name='event' and e.collection='items' and e.record_key=w.event_id::text
   left join saomd.guild_castle_progress p on p.window_id=w.id and p.player_id=m.player_id
   where now()>=w.starts_at and now()<w.ends_at and w.stage_sha256=${guildCastleStage}
    and (p.guild_id is null or p.guild_id=m.guild_id) order by w.event_id`;
 const status=[];
 for(const row of active){
  const checkpoint=Number(row.checkpoint),gate=checkpoint<6?1:2;
  const team=await db`select i.native_user_id as user_id,coalesce(p.best_checkpoint,0)::int as best
   from saomd.guild_members m join saomd.multiplayer_identities i on i.player_id=m.player_id
   left join saomd.guild_castle_progress p on p.window_id=${row.id} and p.guild_id=m.guild_id and p.player_id=m.player_id
   where m.guild_id=${row.guild_id} order by i.native_user_id`;
  const used=await db`select character_id from saomd.guild_castle_sorties
   where window_id=${row.id} and player_id=${player} and gate=${gate} order by character_id`;
  const guildPoints=team.reduce((sum,member)=>sum+proof(castleFloors[member.best]),0);
  const floor=castleFloors[checkpoint];
  status.push({event_id:row.event_id,seconds_left:Math.min(604800,Math.max(1,Math.ceil((new Date(row.ends_at)-Date.now())/1000))),
   banner:row.event.banner_image,top:row.event.top_image,checkpoint,
   dungeon_max_floor:castleFloors[row.best], current_floor:floor,
   dungeon_next_quest_key:checkpoint<15?(row.event_id-1)*10+checkpoint+1:0,
   guild_dungeon_rank:rankThresholds.filter(n=>n<=guildPoints).length,
   guild_member_status:team.map(m=>({user_id:m.user_id,dungeon_max_floor:castleFloors[m.best],dungeon_point:proof(castleFloors[m.best])})),
   dungeon_party_member:(row.locked_loadout??[]).map(x=>x.character_id),
   departed_characters:used.map(c=>c.character_id),gate,
   locked_loadout:row.locked_loadout??[],
   active_departure:!!row.active_session_id});
 }
 return status;
}
export async function prepareCastleLoadout(db,player,input) {
 if(typeof input.room_number!=='string'||!/^\d{5}$/.test(input.room_number)||!uuid.test(input.session_id??'')||
   !Array.isArray(input.loadout)||!integer(input.loadout.length,1,3)||
   !input.loadout.every(x=>x&&Object.keys(x).sort().join(',')==='character_id,equipment'&&integer(x.character_id,1,2147483647)&&
     Array.isArray(x.equipment)&&x.equipment.length===3&&x.equipment.every(n=>integer(n,0,2147483647)))||
   new Set(input.loadout.map(x=>x.character_id)).size!==input.loadout.length)
   throw new GuildCastleError(422,'Invalid guild castle loadout');
 return db.begin(async tx=>{
  const [room]=await tx`select r.session_id,r.host_player_id,r.guild_castle_window_id as window_id,r.quest_id,
    exists (select 1 from saomd.guild_coop_departures d where d.session_id=r.session_id) as departed
   from saomd.coop_rooms r where r.room_number=${input.room_number} and r.phase='open' and r.expires_at>now()
    and r.guild_castle_window_id is not null
    and exists (select 1 from saomd.guild_castle_room_eligibility(${player},r.quest_id) e where e.window_id=r.guild_castle_window_id and e.guild_id=r.guild_castle_guild_id)
    and (r.host_player_id=${player} and r.session_id=${input.session_id} or exists(
      select 1 from saomd.coop_members m where m.room_number=r.room_number and m.player_id=${player}
       and m.session_id=${input.session_id} and m.expires_at>now()))
   for update of r`;
  check(room,'Guild castle room changed');
  if(room.departed){
   const [prior]=await tx`select 1 from saomd.guild_castle_room_loadouts
    where local_session_id=${input.session_id} and room_session_id=${room.session_id} and player_id=${player}
     and loadout=${tx.json(input.loadout)}`;
   check(prior,'Guild castle departure is already locked');
   return {ready:true};
  }
  const ids=input.loadout.map(x=>x.character_id);
  const owned=await tx`select native_id from saomd.inventory where player_id=${player} and native_id in ${tx(ids)}`;
  check(owned.length===ids.length,'Guild castle characters must be owned');
  const [state]=await tx`select locked_loadout,active_session_id from saomd.guild_castle_progress
   where window_id=${room.window_id} and player_id=${player}`;
  check(!state?.active_session_id,'Previous guild departure is still pending');
  if(state?.locked_loadout) {
   const compare=(a,b)=>a.length===b.length&&a.every((x,i)=>x.character_id===b[i].character_id&&x.equipment.every((id,j)=>id===b[i].equipment[j]));
   check(compare(state.locked_loadout,input.loadout),'Use the locked characters and equipment until the teleport gate');
  }
  await tx`insert into saomd.guild_castle_room_loadouts(local_session_id,room_session_id,player_id,loadout)
   values(${input.session_id},${room.session_id},${player},${tx.json(input.loadout)})
   on conflict(local_session_id) do update set loadout=excluded.loadout,prepared_at=now()
   where saomd.guild_castle_room_loadouts.player_id=excluded.player_id
     and saomd.guild_castle_room_loadouts.room_session_id=excluded.room_session_id`;
  return {ready:true};
 });
}
export async function requireCastleDeparture(tx,player,quest,difficulty,build,localSession) {
 check(build>=guildCastleBuild&&difficulty===2&&typeof localSession==='string'&&uuid.test(localSession),'An approved guild departure is required');
 const [row]=await tx`select d.session_id from saomd.guild_coop_departures d
   join saomd.guild_coop_participants a using(session_id)
   join saomd.guild_castle_windows w on w.id=d.guild_castle_window_id
   join saomd.guild_castle_progress p on p.window_id=w.id and p.player_id=a.player_id and p.active_session_id=d.session_id
   join saomd.guild_members m on m.player_id=p.player_id and m.guild_id=p.guild_id
   where a.player_id=${player} and a.local_session_id=${localSession} and d.quest_id=${quest}
    and d.difficulty=${difficulty} and w.stage_sha256=${guildCastleStage}
    and d.departed_at>=w.starts_at and d.departed_at<w.ends_at and d.departed_at>now()-interval '12 hours'`;
 check(row,'Guild departure expired or the checkpoint changed');
 return row.session_id;
}
export async function resetGuildCastle(db,player,event) {
 if(!castleEvent(event))throw new GuildCastleError(422,'Unknown guild castle');
 return db.begin(async tx=>{
  const [row]=await tx`select p.*,w.id as window_id from saomd.guild_castle_progress p
   join saomd.guild_castle_windows w on w.id=p.window_id
   join saomd.guild_members m on m.player_id=p.player_id and m.guild_id=p.guild_id
   where p.player_id=${player} and w.event_id=${event} and w.stage_sha256=${guildCastleStage} and now()<w.ends_at
    and now()>=w.starts_at for update of p`;
  if(row) {
   check(!row.active_session_id||new Date(row.last_approved_at)<new Date(Date.now()-15*60000),'Finish the current battle before returning to the gate');
   if(row.cleared_checkpoint<15)await tx`update saomd.guild_castle_progress set
    cleared_checkpoint=case when cleared_checkpoint>=6 then 6 else 0 end,
    locked_loadout=null,active_session_id=null where window_id=${row.window_id} and player_id=${player}`;
  }
  return {data:{},castle_statuses:await readCastleStatuses(tx,player,guildCastleBuild)};
 });
}
export async function queueClosedCastleRewards(db,player) {
 return db.begin(async tx=>{
  await tx`with eligible as (
   select p.window_id,p.guild_id,w.event_id from saomd.guild_castle_progress p
   join saomd.guild_castle_windows w on w.id=p.window_id
   where p.player_id=${player} and p.best_checkpoint>0 and w.ends_at<=now() and w.stage_sha256=${guildCastleStage}
     and not exists (select 1 from saomd.guild_castle_progress open
       where open.window_id=p.window_id and open.guild_id=p.guild_id
         and open.active_session_id is not null and open.last_approved_at>now()-interval '15 minutes')
  ), earned as (
   select e.window_id,e.guild_id,sum(saomd.guild_castle_floor(p.best_checkpoint)*10)::int as points
   from eligible e join saomd.guild_castle_progress p using(window_id,guild_id) group by e.window_id,e.guild_id
  )
  insert into saomd.guild_castle_final_tiers(window_id,guild_id,tier)
   select window_id,guild_id,(select count(*)::int from unnest(${rankThresholds}::int[]) t where t<=points)
   from earned order by window_id,guild_id on conflict do nothing`;
  return tx`select saomd.grant_guild_castle_reward(${player},p.window_id,(w.event_id-100000)*100+rank.tier,'rank') as gifts
   from saomd.guild_castle_progress p join saomd.guild_castle_windows w on w.id=p.window_id
   join saomd.guild_castle_final_tiers rank using(window_id,guild_id)
   where p.player_id=${player} and p.best_checkpoint>0 and w.ends_at<=now() and rank.tier>=2`;
 });
}
