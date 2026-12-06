-- Settle regular EP milestone rewards from acknowledged successful gameplay.
create table saomd.regular_event_ep_attempts (
  player_id uuid not null,
  run_id uuid not null,
  pack_id text not null,
  revision bigint not null,
  points integer not null check (points between 1 and 1000000),
  primary key (player_id,run_id),
  foreign key (player_id,run_id) references saomd.quest_rank_runs(player_id,run_id) on delete cascade,
  foreign key (pack_id,revision) references saomd.ios_content_packs(id,revision) on delete restrict
);
create index regular_event_ep_attempts_player_pack_idx
  on saomd.regular_event_ep_attempts(player_id,pack_id,revision) include (points);
alter table saomd.regular_event_ep_attempts enable row level security;
revoke all on saomd.regular_event_ep_attempts from public, anon, authenticated, service_role;

create function saomd.regular_event_ep_amount(quest_level jsonb, duration_ms integer)
returns integer language sql immutable strict
set search_path='' as $$
  select (case when (quest_level->>'enemy_level')::integer<=30 then 50
               when (quest_level->>'enemy_level')::integer<=50 then 125
               when (quest_level->>'enemy_level')::integer<=80 then 250 else 300 end)
    * (case when duration_ms<=(quest_level->>'clear_s_rank_time')::integer*1000 then 20
            when duration_ms<=(quest_level->>'clear_a_rank_time')::integer*1000 then 15
            when duration_ms<=(quest_level->>'clear_b_rank_time')::integer*1000 then 12 else 10 end) / 10
$$;
revoke all on function saomd.regular_event_ep_amount(jsonb, integer) from public, anon, authenticated, service_role;

create function saomd.settle_regular_event_ep()
returns trigger language plpgsql set search_path='' as $$
declare
 candidate record;
 event_hits integer:=0;
 event_pack text;
 event_revision bigint;
 event_id bigint;
 reward_points integer;
 season_earned bigint;
begin
 if new.operation<>'quest' or new.receipt->>'scope' is distinct from 'registered-gameplay-reply' then
  return new;
 end if;
 for candidate in
  with pins(name,hash) as (values
   ('event','99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873'),
   ('event_quest_2','8dd51db8cc2c222992e270eb32485b1737a9623200e3cd6b3b4d17860c4b45c4'),
   ('quest','c308f44c2e126305e6ad7017be00ab0f0888a63a6a0f90fbb405503ce2349e6b'),
   ('quest_level','a7753d5314997ad4e50b5e1bd8b439c3b840f8ef5d93707e9acdb148bbc685bc'),
   ('event_point_reward','fce6fcbacdb97fe9c8a1f6145d4e4bf86e68130647197fcdd02144e854179d34'),
   ('reward_content','16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf')
  )
  select distinct p.id,p.revision,p.original_content_id,
   coalesce(r.points,saomd.regular_event_ep_amount(l.entry,
    (q.receipt#>>'{identity,duration_ms}')::integer)) as points
  from saomd.quest_rank_runs q
  join saomd.ios_content_packs p on p.kind='event' and p.status='published' and p.enabled and p.dependencies_verified
   and p.source_sha256='99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873'
   and q.started_at>=p.starts_at and q.completed_at<p.ends_at
  join saomd.master_records e on e.source_name='event' and e.collection='items'
    and e.record_key=p.original_content_id::text and e.payload->>'is_ranking'='0' and e.payload->>'type' in ('3','6','8')
  join saomd.master_records grp on grp.source_name='event_quest_2' and grp.collection='items'
    and grp.record_key=e.record_key
    and grp.payload->'quests' @> jsonb_build_array(jsonb_build_object('event_id',p.original_content_id,'quest_id',q.quest_id))
  join saomd.master_records ep on ep.source_name='event_point_reward' and ep.collection='items'
    and ep.record_key=e.record_key
    and ep.payload->'points' @> jsonb_build_array(jsonb_build_object('event_id',p.original_content_id))
  join saomd.master_records quest on quest.source_name='quest' and quest.collection='items'
    and quest.record_key=q.quest_id::text and lower(quest.payload->>'type')='quest'
  join saomd.master_records lv on lv.source_name='quest_level' and lv.collection='items'
    and lv.record_key=q.quest_id::text
  cross join lateral jsonb_array_elements(lv.payload->'levels') l(entry)
  left join saomd.verified_event_ep_exchange_quest_rates r
   on (r.pack_id,r.revision,r.quest_id,r.difficulty)=(p.id,p.revision,q.quest_id,q.difficulty)
  where (q.player_id,q.run_id)=(new.player_id,new.request_key) and q.receipt#>>'{identity,outcome}'='success'
   and q.receipt#>>'{identity,duration_ms}' ~ '^[1-9][0-9]{0,7}$'
   and new.acknowledged_at>=q.completed_at
   and l.entry->'difficulty'=to_jsonb(q.difficulty)
   and not exists (select 1 from pins x where not exists
     (select 1 from saomd.asset_sources s where s.name=x.name and s.source_sha256=x.hash))
  limit 2
 loop
  event_hits:=event_hits+1;
  event_pack:=candidate.id;
  event_revision:=candidate.revision;
  event_id:=candidate.original_content_id;
  reward_points:=candidate.points;
 end loop;
 -- A shared or ambiguous quest must never grant another event's currency.
 if event_hits<>1 then return new; end if;

 insert into saomd.regular_event_ep_attempts(player_id,run_id,pack_id,revision,points)
 values(new.player_id,new.request_key,event_pack,event_revision,reward_points)
 on conflict(player_id,run_id) do nothing;

 select sum(a.points) into season_earned from saomd.regular_event_ep_attempts a
 where (a.player_id,a.pack_id,a.revision)=(new.player_id,event_pack,event_revision);

 insert into saomd.gifts(player_id,source_key,reason_id,reward_type,reward_id,amount)
 select new.player_id,'regular-event-ep:' || event_pack || ':' || event_revision || ':' ||
   step.ordinality || ':' || r.content_id,3001,r.reward_type,r.reward_id,r.amount
 from saomd.master_records ep
 cross join lateral jsonb_array_elements(ep.payload->'points') with ordinality as step(data,ordinality)
 join saomd.master_records c on c.source_name='reward_content' and c.collection='items'
    and c.payload->>'group_id'=step.data->>'reward_group_id'
 cross join lateral jsonb_to_recordset(c.payload->'contents') as r(
   content_id bigint,reward_type smallint,reward_id bigint,amount bigint
 )
 where ep.source_name='event_point_reward' and ep.collection='items' and ep.record_key=event_id::text
  and step.data->>'event_id'=event_id::text and (step.data->>'points')::integer between 1 and season_earned
  and r.content_id between 1 and 4294967295 and r.reward_id between 0 and 4294967295
  and r.amount between 1 and 2147483647
  and (r.reward_type in (1,3,4,101) or (r.reward_type=2 and exists (
   select 1 from saomd.master_records g join saomd.asset_sources m on m.name=g.source_name
   where g.source_name='equipment' and g.collection='equipments'
    and g.payload->>'id'=r.reward_id::text and m.source_sha256='749cbd7d70ebc7ef56fe14c96f72568172d4b809cd09448dbe1a1dba066c7feb'
  )))
 on conflict(player_id,source_key) do nothing;

 return new;
end;
$$;
revoke all on function saomd.settle_regular_event_ep() from public, anon, authenticated, service_role;

create trigger settle_regular_event_ep
 after update of acknowledged_at on saomd.gameplay_receipts
 for each row when (old.acknowledged_at is null and new.acknowledged_at is not null)
 execute function saomd.settle_regular_event_ep();
