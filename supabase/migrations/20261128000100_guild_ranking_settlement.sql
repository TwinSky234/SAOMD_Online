-- Bind each eligible run to its approved departure, season, and guild.
create table saomd.guild_ranking_runs (
 player_id uuid not null,
 run_id uuid not null,
 pack_id text not null,
 revision bigint not null,
 session_id uuid not null,
 guild_id bigint not null check(guild_id>0),
 guild_name text not null,
 primary key(player_id,run_id),
 unique(player_id,session_id),
 foreign key(player_id,run_id) references saomd.quest_rank_runs(player_id,run_id) on delete cascade,
 foreign key(pack_id,revision) references saomd.ios_content_packs(id,revision) on delete restrict,
 foreign key(session_id,player_id) references saomd.guild_coop_participants(session_id,player_id) on delete restrict
);
create index guild_ranking_runs_season_idx on saomd.guild_ranking_runs(pack_id,revision,guild_id,player_id);
alter table saomd.guild_ranking_runs enable row level security;
revoke all on saomd.guild_ranking_runs from public,anon,authenticated,service_role;

create view saomd.guild_ranking_member_scores with (security_invoker=true) as
select r.pack_id,r.revision,r.guild_id,r.player_id,
 (array_agg(r.guild_name order by a.finished_at,a.run_id))[1] as guild_name,
 max(a.score) as best_score,
 min(a.finished_at) as first_clear
from saomd.guild_ranking_runs r
join saomd.ranking_event_attempts a
 on (a.player_id,a.run_id,a.pack_id,a.revision)=(r.player_id,r.run_id,r.pack_id,r.revision)
group by r.pack_id,r.revision,r.guild_id,r.player_id;
revoke all on saomd.guild_ranking_member_scores from public,anon,authenticated,service_role;

-- Use the archived top/all member limits with the best contribution per player.
-- The aggregate and tie-break are reconstructed for the restored guild standings.
create view saomd.guild_event_standings with (security_invoker=true) as
with scored as (
 select s.*,row_number() over (partition by s.pack_id,s.revision,s.guild_id
  order by s.best_score desc,s.first_clear,s.player_id) as member_place
 from saomd.guild_ranking_member_scores s
), guild_totals as (
 select s.pack_id,s.revision,s.guild_id,
  (array_agg(s.guild_name order by s.first_clear,s.player_id))[1] as guild_name,
  count(*)::integer as contributors,
  sum(s.best_score) filter(where s.member_place<=(settings.payload->>'f002')::integer) as top_player_score,
  sum(s.best_score) filter(where s.member_place<=(settings.payload->>'f004')::integer) as all_player_score,
  min(s.first_clear) as first_clear
 from scored s
 join saomd.ios_content_packs p on (p.id,p.revision)=(s.pack_id,s.revision)
 join saomd.master_records settings on settings.source_name='event_guild_score'
  and settings.payload->>'f000'=p.original_content_id::text
 join saomd.asset_sources src on src.name=settings.source_name
  and src.source_sha256='691bc321375bb8608d9d3640a5a0f38cbd6f982c7d3b70724e67817d33825cb6'
 where (settings.payload->>'f002')::integer between 1 and 10
   and (settings.payload->>'f004')::integer between (settings.payload->>'f002')::integer and 10
 group by s.pack_id,s.revision,s.guild_id
)
select *,row_number() over(partition by pack_id,revision
 order by all_player_score desc,top_player_score desc,first_clear,guild_id)::integer as place
from guild_totals;
revoke all on saomd.guild_event_standings from public,anon,authenticated,service_role;

create table saomd.guild_ranking_finalized (
 pack_id text not null,
 revision bigint not null,
 finalized_at timestamptz not null default clock_timestamp(),
 primary key(pack_id,revision),
 foreign key(pack_id,revision) references saomd.ios_content_packs(id,revision) on delete restrict
);
alter table saomd.guild_ranking_finalized enable row level security;
revoke all on saomd.guild_ranking_finalized from public,anon,authenticated,service_role;

create function saomd.queue_guild_ranking_gifts(wanted_pack text,wanted_revision bigint,wanted_player uuid,closed boolean)
returns integer language sql set search_path='' as $$
 with season as (
  select p.id,p.revision,p.original_content_id from saomd.ios_content_packs p
  join saomd.master_records e on e.source_name='event' and e.collection='items'
   and e.record_key=p.original_content_id::text and e.payload->>'type'='4' and e.payload->>'is_ranking'='1'
  join saomd.asset_sources es on es.name=e.source_name
   and es.source_sha256='99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873'
  where (p.id,p.revision)=(wanted_pack,wanted_revision) and p.enabled and p.status='published'
    and p.kind='ranking' and p.dependencies_verified
    and p.source_sha256='fa368c850e43757d488e033c8ff93b5b4b86f27790f2660253c04ed63f5ce10b'
    and p.starts_at<=statement_timestamp() and (not closed or p.ends_at<=statement_timestamp())
 ), members as (
  select s.player_id,s.best_score,g.all_player_score,g.place,p.original_content_id
  from season p join saomd.guild_ranking_member_scores s on (s.pack_id,s.revision)=(p.id,p.revision)
  join saomd.guild_event_standings g on (g.pack_id,g.revision,g.guild_id)=(s.pack_id,s.revision,s.guild_id)
  where wanted_player is null or wanted_player=s.player_id
 ), score_steps as (
  select s.player_id,'score:'||(track.data->>'local_id')||':'||(step.data->>'f000') as reward_key,
   3001 as reason_id, step.data->>'reward_group_id' as reward_group_id
  from members s join saomd.master_records m on m.source_name='event_score_reward'
    and m.collection='items' and m.record_key=s.original_content_id::text
  join saomd.asset_sources a on a.name=m.source_name
    and a.source_sha256='245f8d91b7b5ff906183f1e1574e239487a92f33c8d7cd570221069357b5442f'
  cross join lateral jsonb_array_elements(m.payload->'rewards') track(data)
  cross join lateral jsonb_array_elements(track.data->'scores') step(data)
  where step.data->>'event_id'=s.original_content_id::text
    and (step.data->>'score')::bigint between 1 and
      case track.data->>'local_id' when '1' then s.all_player_score when '2' then s.best_score else 0 end
 ), places as (
  select s.player_id,'place:'||(p.data->>'local_id') as reward_key,4001 as reason_id,
    p.data->>'reward_group_id' as reward_group_id
  from members s join saomd.master_records m on m.source_name='event_ranking_reward'
    and m.collection='items' and m.record_key=s.original_content_id::text
  join saomd.asset_sources a on a.name=m.source_name
    and a.source_sha256='192ceee623558699d5e64450cf87eb2338657b25c2f556dec96e665d9abe53ed'
  cross join lateral jsonb_array_elements(m.payload->'rewards') p(data)
  where closed and p.data->>'f003'='2' and p.data->>'event_id'=s.original_content_id::text
    and s.place between (p.data->>'minimum_required_rank')::integer and (p.data->>'maximum_required_rank')::integer
 ), gifts as (
  insert into saomd.gifts(player_id,source_key,reason_id,reward_type,reward_id,amount)
  select e.player_id,'guild-ranking:'||wanted_pack||':'||wanted_revision||':'||e.reward_key||':'||r.content_id,
    e.reason_id,r.reward_type,r.reward_id,r.amount
  from (select * from score_steps union all select * from places) e
  join saomd.master_records m on m.source_name='reward_content'
    and m.collection='items' and m.payload->>'group_id'=e.reward_group_id
  join saomd.asset_sources a on a.name=m.source_name
    and a.source_sha256='16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf'
  cross join lateral jsonb_to_recordset(m.payload->'contents') r(
    content_id bigint,reward_type smallint,reward_id bigint,amount bigint)
  where r.reward_type in (1,2,3,4,101) and r.content_id between 1 and 4294967295
    and r.reward_id between 0 and 4294967295 and r.amount between 1 and 2147483647
  on conflict(player_id,source_key) do nothing returning id
 )
 select count(*)::integer from gifts
$$;
revoke all on function saomd.queue_guild_ranking_gifts(text,bigint,uuid,boolean) from public,anon,authenticated,service_role;

create function saomd.close_guild_ranking_events()
returns void language plpgsql set search_path='' as $$
declare season record;
begin
 for season in
  select p.id,p.revision from saomd.ios_content_packs p
  join saomd.master_records e on e.source_name='event' and e.collection='items'
    and e.record_key=p.original_content_id::text and e.payload->>'type'='4'
  where p.kind='ranking' and p.enabled and p.status='published' and p.dependencies_verified
    and p.source_sha256='fa368c850e43757d488e033c8ff93b5b4b86f27790f2660253c04ed63f5ce10b'
    and p.ends_at<=statement_timestamp() and not exists (
    select 1 from saomd.guild_ranking_finalized f where (f.pack_id,f.revision)=(p.id,p.revision))
  order by p.id,p.revision for update of p skip locked
 loop
  perform saomd.queue_guild_ranking_gifts(season.id,season.revision,null,true);
  insert into saomd.guild_ranking_finalized(pack_id,revision) values(season.id,season.revision)
    on conflict do nothing;
 end loop;
end;
$$;
revoke all on function saomd.close_guild_ranking_events() from public,anon,authenticated,service_role;
