create table saomd.guild_coop_departures (
  session_id uuid primary key,
  host_player_id uuid not null references saomd.players on delete cascade,
  room_number text not null check (room_number ~ '^[0-9]{5}$'),
  quest_id bigint not null,
  difficulty smallint not null check (difficulty between 1 and 255),
  departed_at timestamptz not null default clock_timestamp()
);

create table saomd.guild_coop_participants (
  session_id uuid not null references saomd.guild_coop_departures on delete cascade,
  player_id uuid not null references saomd.players on delete cascade,
  local_session_id uuid not null,
  guild_id bigint,
  primary key (session_id, player_id),
  unique (player_id, local_session_id)
);

create table saomd.guild_mission_battles (
  player_id uuid not null references saomd.players on delete cascade,
  run_id uuid not null,
  guild_id bigint not null references saomd.guilds on delete cascade,
  quest_id bigint not null,
  cleared_at timestamptz not null,
  difficulty smallint not null check (difficulty between 1 and 255),
  elapsed_ms integer not null check (elapsed_ms between 1 and 86400000),
  parries integer not null check (parries between 0 and 100000),
  combo integer not null check (combo between 0 and 100000),
  deaths integer,
  max_rarity integer,
  defeated_master_ids integer[] not null,
  coop_session_id uuid references saomd.guild_coop_departures on delete set null,
  primary key (player_id, run_id),
  unique (player_id, coop_session_id)
);

create index guild_mission_battles_by_guild_date on saomd.guild_mission_battles(guild_id,cleared_at);
create index guild_mission_battles_by_party on saomd.guild_mission_battles(coop_session_id)
  where coop_session_id is not null;

alter table saomd.guild_coop_departures enable row level security;
alter table saomd.guild_coop_participants enable row level security;
alter table saomd.guild_mission_battles enable row level security;
revoke all on saomd.guild_coop_departures,saomd.guild_coop_participants,saomd.guild_mission_battles
  from public,anon,authenticated;

create function saomd.record_guild_mission_battle() returns trigger
language plpgsql set search_path = '' as $$
declare
  combat jsonb := new.receipt#>'{request,selection,guild_combat}';
  battle record;
  native_session uuid;
  monsters integer[];
  rarity integer;
begin
  if combat is null then return new; end if;
  select q.quest_id,q.started_at,q.completed_at,q.difficulty,m.guild_id,
      (q.receipt#>>'{identity,duration_ms}')::int as elapsed
    into battle
  from saomd.quest_rank_runs q join saomd.guild_members m
    on m.player_id=q.player_id and m.joined_at<=q.started_at
  where q.player_id=new.player_id and q.run_id=new.request_key
    and q.completed_at<=new.acknowledged_at and q.receipt#>>'{identity,outcome}'='success';
  if not found or battle.elapsed is null or battle.elapsed not between 1 and 86400000 then return new; end if;
  if combat ? 'coop_session' then
    select party.session_id into native_session
    from saomd.guild_coop_participants p join saomd.guild_coop_departures party using(session_id)
    where p.player_id=new.player_id and p.guild_id=battle.guild_id
      and p.local_session_id=(combat->>'coop_session')::uuid and party.quest_id=battle.quest_id
      and party.difficulty=battle.difficulty
      and party.departed_at<=battle.completed_at
      and party.departed_at>=battle.completed_at-interval '12 hours'
      and not exists (select 1 from saomd.guild_mission_battles claimed
        where claimed.player_id=new.player_id and claimed.coop_session_id=party.session_id);
  end if;
  select coalesce(array_agg(e.value::integer),'{}') into monsters from
    jsonb_array_elements_text(coalesce(new.receipt#>'{awards,guild_defeated_master_ids}','[]')) e;
  rarity := (new.receipt#>>'{awards,guild_party_max_rarity}')::int;
  insert into saomd.guild_mission_battles(player_id,run_id,guild_id,quest_id,cleared_at,difficulty,elapsed_ms,
    parries,combo,deaths,max_rarity,defeated_master_ids,coop_session_id)
  values(new.player_id,new.request_key,battle.guild_id,battle.quest_id,battle.completed_at,battle.difficulty,battle.elapsed,
    (combat->>'parries')::int,(combat->>'combo')::int,
    (new.receipt#>>'{request,selection,objective_evidence,deaths}')::int,rarity,monsters,native_session)
  on conflict do nothing;
  return new;
end;
$$;

revoke all on function saomd.record_guild_mission_battle() from public,anon,authenticated;
create trigger guild_mission_battle_ack
after update of acknowledged_at on saomd.gameplay_receipts
for each row when (old.acknowledged_at is null and new.acknowledged_at is not null and new.operation='quest')
execute function saomd.record_guild_mission_battle();
