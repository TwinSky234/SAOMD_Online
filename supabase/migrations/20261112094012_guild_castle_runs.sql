alter table saomd.guild_castle_progress
  add column best_checkpoint smallint not null default 0 check(best_checkpoint between 0 and 15),
  add column locked_loadout jsonb,
  add column active_session_id uuid references saomd.guild_coop_departures,
  add column last_approved_at timestamptz;

create table saomd.guild_castle_room_loadouts (
  local_session_id uuid primary key,
  room_session_id uuid not null,
  player_id uuid not null references saomd.players on delete cascade,
  loadout jsonb not null,
  prepared_at timestamptz not null default now()
);

create table saomd.guild_castle_sorties (
  window_id bigint not null references saomd.guild_castle_windows on delete cascade,
  player_id uuid not null references saomd.players on delete cascade,
  gate smallint not null check(gate in (1,2)),
  character_id bigint not null,
  primary key(window_id,player_id,gate,character_id)
);
create index guild_castle_active_player on saomd.guild_castle_progress(player_id)
  where locked_loadout is not null;
create index guild_castle_room_loadouts_by_room on saomd.guild_castle_room_loadouts(room_session_id);
alter table saomd.guild_castle_sorties enable row level security;
alter table saomd.guild_castle_room_loadouts enable row level security;
revoke all on saomd.guild_castle_sorties,saomd.guild_castle_room_loadouts from public,anon,authenticated;

create or replace function saomd.guild_castle_room_eligibility(actor uuid, quest bigint)
returns table(window_id bigint,guild_id bigint,checkpoint smallint,gate smallint)
language sql stable set search_path='' as $$
  select w.id,m.guild_id,f.checkpoint,f.gate
  from saomd.guild_castle_floors f
  join saomd.guild_castle_windows w on w.event_id=f.event_id
  join saomd.guild_members m on m.player_id=actor
  left join saomd.guild_castle_progress p on p.window_id=w.id and p.player_id=actor
  where f.quest_id=quest and now()>=w.starts_at and now()<w.ends_at
    and (p.guild_id is null or p.guild_id=m.guild_id)
    and f.checkpoint=coalesce(p.cleared_checkpoint,0)+1
    and not exists (select 1 from saomd.guild_castle_progress other
      join saomd.guild_castle_windows active on active.id=other.window_id
      where other.player_id=actor and other.window_id<>w.id and other.locked_loadout is not null
        and now()>=active.starts_at and now()<active.ends_at)
$$;

alter table saomd.quest_rank_runs add column guild_castle_session_id uuid references saomd.guild_coop_departures;
create unique index guild_castle_run_by_departure on saomd.quest_rank_runs(player_id,guild_castle_session_id)
  where guild_castle_session_id is not null;

create function saomd.lock_guild_castle_departure() returns trigger
language plpgsql set search_path='' as $$
declare
  expedition record;
  ready_loadout jsonb;
  departing record;
begin
  select d.guild_castle_window_id as window_id,f.gate,d.session_id,d.departed_at
    into departing from saomd.guild_coop_departures d
    join saomd.guild_castle_floors f on f.quest_id=d.quest_id where d.session_id=new.session_id;
  if not found or departing.window_id is null then return new; end if;
  select p.* into expedition from saomd.guild_castle_progress p
    where p.window_id=departing.window_id and p.player_id=new.player_id for update;
  select l.loadout into ready_loadout from saomd.guild_castle_room_loadouts l
    where l.local_session_id=new.local_session_id and l.room_session_id=new.session_id
      and l.player_id=new.player_id and l.prepared_at>now()-interval '10 minutes';
  if ready_loadout is null or expedition.player_id is null or expedition.active_session_id is not null then
    raise exception 'Every guildmate must confirm a loadout and finish their previous departure' using errcode='P0001';
  end if;
  if expedition.locked_loadout is null then
    if exists (select 1 from saomd.guild_castle_sorties s
      join jsonb_array_elements(ready_loadout) c on s.character_id=(c->>'character_id')::bigint
      where s.window_id=departing.window_id and s.player_id=new.player_id and s.gate=departing.gate) then
      raise exception 'Character has used its departure from this gate' using errcode='P0001';
    end if;
    insert into saomd.guild_castle_sorties(window_id,player_id,gate,character_id)
      select departing.window_id,new.player_id,departing.gate,(c->>'character_id')::bigint
      from jsonb_array_elements(ready_loadout) c;
  elsif expedition.locked_loadout<>ready_loadout then
    raise exception 'Use the locked characters and equipment until returning to a teleport gate' using errcode='P0001';
  end if;
  update saomd.guild_castle_progress set locked_loadout=ready_loadout,active_session_id=new.session_id,
    last_approved_at=departing.departed_at where window_id=departing.window_id and player_id=new.player_id;
  return new;
end;
$$;
revoke all on function saomd.lock_guild_castle_departure() from public,anon,authenticated;
create trigger guild_castle_departure_loadout after insert on saomd.guild_coop_participants
for each row execute function saomd.lock_guild_castle_departure();

create function saomd.guild_castle_floor(checkpoint integer) returns integer
language sql immutable set search_path='' as $$
  select (array[0,2,4,5,7,9,10,12,14,15,17,19,20,22,24,25])[checkpoint+1]
$$;
revoke all on function saomd.guild_castle_floor(integer) from public,anon,authenticated;

create function saomd.grant_guild_castle_reward(actor uuid, event_window bigint, reward_group int, reward_kind text)
returns integer language plpgsql set search_path='' as $$
declare
  n integer;
  expected integer;
begin
  select count(*) into expected from saomd.master_records r
    join saomd.asset_sources a on a.name=r.source_name
    cross join lateral jsonb_array_elements(r.payload->'contents') c
    where r.source_name='reward_content' and r.collection='items'
      and a.source_sha256='16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf'
      and r.payload->>'group_id'=reward_group::text
      and (c->>'reward_type')::int in (1,3,4,101) and (c->>'amount')::int>0;
  if expected=0 then raise exception 'Archived guild castle reward unavailable'; end if;
  insert into saomd.gifts(player_id,source_key,reason_id,reward_type,reward_id,amount)
    select actor,'guild-castle:'||event_window||':'||reward_kind||':'||(c->>'content_id'),9001,
      (c->>'reward_type')::int,(c->>'reward_id')::bigint,(c->>'amount')::int
    from saomd.master_records r join saomd.asset_sources a on a.name=r.source_name
    cross join lateral jsonb_array_elements(r.payload->'contents') c
    where r.source_name='reward_content' and r.collection='items'
      and a.source_sha256='16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf'
      and r.payload->>'group_id'=reward_group::text
      and (c->>'reward_type')::int in (1,3,4,101) and (c->>'amount')::int>0
    on conflict(player_id,source_key) do nothing;
  get diagnostics n = row_count;
  return n;
end;
$$;
revoke all on function saomd.grant_guild_castle_reward(uuid,bigint,int,text) from public,anon,authenticated;

drop trigger advance_guild_castle_checkpoint on saomd.guild_mission_battles;

create function saomd.settle_guild_castle_checkpoint() returns trigger
language plpgsql set search_path='' as $$
declare
  battle record;
  checkpoint record;
  progress record;
  milestone record;
begin
  select r.guild_castle_session_id as session_id,r.quest_id,r.receipt#>>'{identity,outcome}' as outcome
    into battle from saomd.quest_rank_runs r where r.player_id=new.player_id and r.run_id=new.request_key;
  if battle.session_id is null then return new; end if;
  select d.guild_castle_window_id as window_id,f.event_id,f.checkpoint
    into checkpoint from saomd.guild_coop_departures d join saomd.guild_castle_floors f on f.quest_id=d.quest_id
    where d.session_id=battle.session_id and d.quest_id=battle.quest_id;
  select p.* into progress from saomd.guild_castle_progress p
    where p.window_id=checkpoint.window_id and p.player_id=new.player_id
      and p.active_session_id=battle.session_id for update;
  if not found then return new; end if;
  if battle.outcome<>'success' then
    update saomd.guild_castle_progress set active_session_id=null,locked_loadout=null
      where window_id=checkpoint.window_id and player_id=new.player_id;
    return new;
  end if;
  if checkpoint.checkpoint<>progress.cleared_checkpoint+1 then raise exception 'Guild castle checkpoint changed'; end if;
  update saomd.guild_castle_progress
    set cleared_checkpoint=checkpoint.checkpoint,best_checkpoint=greatest(best_checkpoint,checkpoint.checkpoint),
      active_session_id=null,locked_loadout=case when checkpoint.checkpoint in (6,15) then null else locked_loadout end
    where window_id=checkpoint.window_id and player_id=new.player_id;
  for milestone in
    select (c->>'reward')::int as id from saomd.master_records r
      join saomd.asset_sources a on a.name=r.source_name
      cross join lateral jsonb_array_elements(r.payload->'f000') c
    where r.source_name='event_floor_reward' and r.collection='f000'
      and r.record_key=checkpoint.event_id::text
      and a.source_sha256='ae029a3bc327ed8e8211eb4200966edb72f98c0dd48c0acd1435bd08b0239352'
      and (c->>'quantity')::int>saomd.guild_castle_floor(progress.best_checkpoint)
      and (c->>'quantity')::int<=saomd.guild_castle_floor(checkpoint.checkpoint)
  loop
    perform saomd.grant_guild_castle_reward(new.player_id,checkpoint.window_id,milestone.id,'floor');
  end loop;
  return new;
end;
$$;
revoke all on function saomd.settle_guild_castle_checkpoint() from public,anon,authenticated;
create trigger settle_guild_castle_checkpoint after update of acknowledged_at on saomd.gameplay_receipts
for each row when (old.acknowledged_at is null and new.acknowledged_at is not null and new.operation='quest')
execute function saomd.settle_guild_castle_checkpoint();
