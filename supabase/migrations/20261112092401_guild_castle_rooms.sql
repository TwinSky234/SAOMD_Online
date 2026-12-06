create table saomd.guild_castle_floors (
  event_id integer not null check (event_id in (450101,450201)),
  checkpoint smallint not null check (checkpoint between 1 and 15),
  quest_id bigint not null unique,
  gate smallint not null check (gate in (1,2)),
  primary key (event_id,checkpoint)
);

insert into saomd.guild_castle_floors(event_id,checkpoint,quest_id,gate)
select event_id,checkpoint,first_quest+checkpoint-1,case when checkpoint<=6 then 1 else 2 end
from (values (450101,4501001),(450201,4502001)) event(event_id,first_quest)
cross join generate_series(1,15) checkpoint;

create table saomd.guild_castle_windows (
  id bigint generated always as identity primary key,
  event_id integer not null check (event_id in (450101,450201)),
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  stage_sha256 text not null check (stage_sha256 ~ '^[a-f0-9]{64}$'),
  check (ends_at>starts_at),
  exclude using gist (int4range(event_id,event_id,'[]') with =, tstzrange(starts_at,ends_at,'[)') with &&)
);

alter table saomd.coop_rooms add column guild_castle_window_id bigint references saomd.guild_castle_windows,
  add column guild_castle_guild_id bigint references saomd.guilds on delete cascade,
  add constraint guild_castle_room_scope check ((guild_castle_window_id is null)=(guild_castle_guild_id is null));
alter table saomd.guild_coop_departures add column guild_castle_window_id bigint references saomd.guild_castle_windows;

create table saomd.guild_castle_progress (
  window_id bigint not null references saomd.guild_castle_windows on delete cascade,
  player_id uuid not null references saomd.players on delete cascade,
  guild_id bigint not null references saomd.guilds on delete cascade,
  cleared_checkpoint smallint not null default 0 check (cleared_checkpoint between 0 and 15),
  primary key (window_id,player_id)
);

create table saomd.guild_castle_gate_entries (
  window_id bigint not null,
  player_id uuid not null,
  gate smallint not null check (gate in (1,2)),
  session_id uuid not null references saomd.guild_coop_departures,
  primary key (window_id,player_id,gate),
  foreign key (window_id,player_id) references saomd.guild_castle_progress on delete cascade
);

alter table saomd.guild_castle_floors enable row level security;
alter table saomd.guild_castle_windows enable row level security;
alter table saomd.guild_castle_progress enable row level security;
alter table saomd.guild_castle_gate_entries enable row level security;
revoke all on saomd.guild_castle_floors,saomd.guild_castle_windows,saomd.guild_castle_progress,
  saomd.guild_castle_gate_entries from public,anon,authenticated;

-- Only the next checkpoint is eligible. A former guild's progress cannot be
-- reused through a new guild. Each gate entry is charged when departure is approved.
create function saomd.guild_castle_room_eligibility(actor uuid, quest bigint)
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
$$;
revoke all on function saomd.guild_castle_room_eligibility(uuid,bigint) from public,anon,authenticated;

create function saomd.advance_guild_castle_checkpoint() returns trigger
language plpgsql set search_path='' as $$
begin
  if new.coop_session_id is null then return new; end if;
  update saomd.guild_castle_progress p set cleared_checkpoint=f.checkpoint
    from saomd.guild_coop_departures d,saomd.guild_castle_floors f,saomd.guild_castle_windows w
    where d.session_id=new.coop_session_id and p.window_id=d.guild_castle_window_id
      and p.player_id=new.player_id and p.guild_id=new.guild_id
      and w.id=d.guild_castle_window_id and f.event_id=w.event_id and f.quest_id=new.quest_id
      and d.quest_id=f.quest_id and d.difficulty=new.difficulty
      and p.cleared_checkpoint=f.checkpoint-1;
  return new;
end;
$$;
revoke all on function saomd.advance_guild_castle_checkpoint() from public,anon,authenticated;
create trigger advance_guild_castle_checkpoint after insert on saomd.guild_mission_battles
for each row execute function saomd.advance_guild_castle_checkpoint();
