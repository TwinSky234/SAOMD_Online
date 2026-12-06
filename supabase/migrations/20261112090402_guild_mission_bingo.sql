create table saomd.guild_mission_windows (
  id integer generated always as identity primary key,
  card integer not null check (card between 2001 and 2019),
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  check (starts_at < ends_at),
  exclude using gist (tstzrange(starts_at, ends_at, '[)') with &&)
);

create table saomd.guild_mission_awards (
  window_id integer not null references saomd.guild_mission_windows on delete restrict,
  guild_id bigint not null,
  player_id uuid not null references saomd.players on delete cascade,
  award_kind text not null check (award_kind in ('square', 'line')),
  award_id integer not null check (award_id > 0),
  claimed_at timestamptz not null default now(),
  primary key (window_id, player_id, award_kind, award_id)
);

alter table saomd.guild_mission_windows enable row level security;
alter table saomd.guild_mission_awards enable row level security;
revoke all on saomd.guild_mission_windows, saomd.guild_mission_awards from public, anon, authenticated;

create index guild_mission_master_id on saomd.master_records ((payload->>'master_mission_id'))
  where source_name='mission';

alter table saomd.guilds add column activity_points integer not null default 0
  check (activity_points between 0 and 180);

create table saomd.guild_activity_runs (
  guild_id bigint not null references saomd.guilds on delete cascade,
  player_id uuid not null references saomd.players on delete cascade,
  run_id uuid not null,
  quest_id bigint not null,
  cleared_at timestamptz not null,
  primary key (player_id, run_id)
);

create index guild_activity_runs_by_guild_date on saomd.guild_activity_runs(guild_id, cleared_at);
alter table saomd.guild_activity_runs enable row level security;
revoke all on saomd.guild_activity_runs from public, anon, authenticated;

-- Custom progression: one point per acknowledged Extra Quest clear,
-- twenty points per level, five Building Points per level-up, cap ten.
create function saomd.record_guild_extra_clear() returns trigger
language plpgsql set search_path = '' as $$
declare target_guild bigint;
begin
  insert into saomd.guild_activity_runs(guild_id,player_id,run_id,quest_id,cleared_at)
  select m.guild_id,q.player_id,q.run_id,q.quest_id,q.completed_at
  from saomd.quest_rank_runs q
  join saomd.guild_members m on m.player_id=q.player_id and m.joined_at<=q.started_at
  join saomd.quests master on master.id=q.quest_id and master.world_id=9001
  where q.player_id=new.player_id and q.run_id=new.request_key
    and q.completed_at<=new.acknowledged_at and q.receipt#>>'{identity,outcome}'='success'
  on conflict (player_id,run_id) do nothing returning guild_id into target_guild;
  if target_guild is not null then
    update saomd.guilds
    set building_points=building_points+case when (activity_points+1)%20=0 then 5 else 0 end,
        activity_points=activity_points+1
    where id=target_guild and activity_points<180;
  end if;
  return new;
end;
$$;

revoke all on function saomd.record_guild_extra_clear() from public, anon, authenticated;
create trigger guild_extra_clear_activity
after update of acknowledged_at on saomd.gameplay_receipts
for each row when (old.acknowledged_at is null and new.acknowledged_at is not null and new.operation='quest')
execute function saomd.record_guild_extra_clear();
