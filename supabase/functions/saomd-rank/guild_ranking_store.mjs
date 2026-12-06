import {ExtraQuestUnavailable} from './extra_quest_schedule.mjs';

const eventMaster='99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873';
const scoreMaster='fa368c850e43757d488e033c8ff93b5b4b86f27790f2660253c04ed63f5ce10b';
export const guildRankingBuild=61104;

export function guildRankingEvent(event) {
 return Number.isSafeInteger(event)&&event>=490101&&event<=491601&&(event-490101)%100===0;
}
export function guildRankingQuest(quest) {
 return Number.isSafeInteger(quest)&&quest>=4901001&&quest<4916100&&
  guildRankingEvent(Math.trunc(quest/100)*10+1);
}

export function validGuildRankingStage(quest, difficulty, stage) {
 // Every archived guild ranking battle has one native stage, with sequence 01.
 return guildRankingQuest(quest)&&difficulty===2&&stage===quest*100+1;
}
const departureID=/^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$/;
const need=(pass,message)=>{if(!pass)throw new ExtraQuestUnavailable(message);};

export async function requireGuildRankingDeparture(tx,player,quest,difficulty,build,localSession) {
 need(build>=guildRankingBuild&&typeof localSession==='string'&&departureID.test(localSession),
  'Join a guild party and depart together for this ranking.');
 const rows=await tx`select p.id as pack_id,p.revision,d.session_id,a.guild_id,g.name as guild_name
  from saomd.guild_coop_departures d join saomd.guild_coop_participants a using(session_id)
  join saomd.guild_members gm on (gm.player_id,gm.guild_id)=(a.player_id,a.guild_id)
  join saomd.guilds g on g.id=a.guild_id
  join saomd.ios_content_packs p on p.kind='ranking' and p.status='published' and p.enabled
   and p.dependencies_verified and p.source_sha256=${scoreMaster}
   and ${build} between p.min_client_build and p.max_client_build
   and d.departed_at>=p.starts_at and statement_timestamp()<p.ends_at
  join saomd.master_records e on e.source_name='event' and e.collection='items'
   and e.record_key=p.original_content_id::text and e.payload->>'type'='4' and e.payload->>'is_ranking'='1'
  join saomd.asset_sources es on es.name=e.source_name and es.source_sha256=${eventMaster}
  join saomd.master_records r on r.source_name='event_quest_score' and r.collection='items'
   and r.record_key=e.record_key and r.payload->'quest_scores' @>
    jsonb_build_array(jsonb_build_object('event_id',p.original_content_id,'quest_id',d.quest_id,'quest_difficulty',d.difficulty))
  join saomd.asset_sources rs on rs.name=r.source_name and rs.source_sha256=${scoreMaster}
  where a.player_id=${player} and a.local_session_id=${localSession} and d.quest_id=${quest} and d.difficulty=${difficulty}
   and d.departed_at <= statement_timestamp() and d.departed_at > statement_timestamp()-interval '2 hours'
   and (select count(*) from saomd.guild_coop_participants member where member.session_id=d.session_id)>=2
   and not exists(select 1 from saomd.guild_coop_participants member
     where member.session_id=d.session_id and member.guild_id is distinct from a.guild_id)
   and not exists(select 1 from saomd.guild_ranking_runs bound where bound.player_id=a.player_id
     and ((bound.pack_id,bound.revision)=(p.id,p.revision) and bound.guild_id<>a.guild_id
          or bound.session_id=d.session_id))
   and not exists(select 1 from saomd.ios_content_packs newer where newer.id=p.id and newer.revision>p.revision)
  limit 2 for share of p`;
 need(rows.length===1,'Guild departure expired or the party is assigned to another guild.');
 return rows[0];
}

export async function bindGuildRankingDeparture(tx,player,run,binding) {
 await tx`insert into saomd.guild_ranking_runs(player_id,run_id,pack_id,revision,session_id,guild_id,guild_name)
  values(${player},${run},${binding.pack_id},${binding.revision},${binding.session_id},${binding.guild_id},${binding.guild_name})`;
}

export async function hasGuildRankingDeparture(tx,player,run,window) {
 const [bound]=await tx`select 1 from saomd.guild_ranking_runs b
  join saomd.guild_coop_departures d on d.session_id=b.session_id
  join saomd.quest_rank_runs q on (q.player_id,q.run_id)=(b.player_id,b.run_id)
  where (b.player_id,b.run_id,b.pack_id,b.revision)=(${player},${run},${window.id},${window.revision})
   and (q.quest_id,q.difficulty)=(d.quest_id,d.difficulty)
   and d.departed_at<=q.started_at and q.completed_at<=d.departed_at+interval '2 hours'`;
 return Boolean(bound);
}

export async function guildRankingBoard(tx,window,player) {
 if(!window)return {guild_rows:[],my_guild:null};
 const rows=await tx`with own as (
   select coalesce(
     (select s.guild_id from saomd.guild_ranking_member_scores s where
      (s.pack_id,s.revision,s.player_id)=(${window.id},${window.revision},${player})),
     (select m.guild_id from saomd.guild_members m where m.player_id=${player})
   ) as guild_id
  )
  select g.place,g.guild_name,g.all_player_score as score,g.top_player_score,g.contributors,
   coalesce(g.guild_id=own.guild_id,false) as mine
  from saomd.guild_event_standings g cross join own
  where (g.pack_id,g.revision)=(${window.id},${window.revision}) and (g.place<=50 or g.guild_id=own.guild_id)
  order by g.place`;
 return {guild_rows:rows,my_guild:rows.find(row=>row.mine)??null};
}

export async function queueGuildRankingRewards(tx,window,player) {
 if(!window)return 0;
 const [row]=await tx`select saomd.queue_guild_ranking_gifts(${window.id},${window.revision},${player},${!window.open}) as queued`;
 return row.queued;
}
