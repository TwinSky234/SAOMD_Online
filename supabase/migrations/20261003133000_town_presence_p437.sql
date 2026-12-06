-- P4.37 basic two-player Town presence.
create table if not exists saomd.town_presence (
  player_id uuid primary key references saomd.players(id) on delete cascade,
  room_id text not null,
  character_id bigint not null references saomd.characters(id),
  x double precision not null,
  y double precision not null,
  facing smallint not null,
  lease_expires_at timestamptz not null,
  updated_at timestamptz not null default now(),
  constraint town_presence_room check (room_id ~ '^town-[a-z0-9_-]{1,32}$'),
  constraint town_presence_x check (x between -100000 and 100000),
  constraint town_presence_y check (y between -100000 and 100000),
  constraint town_presence_facing check (facing between -1 and 1)
);
create index if not exists town_presence_room_lease_idx
  on saomd.town_presence(room_id, lease_expires_at);
revoke all on saomd.town_presence from anon, authenticated;
