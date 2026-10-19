-- Additive private development directory. No wallet, inventory or progress changes.
create table saomd.coop_rooms (
 room_number text primary key check (room_number ~ '^[0-9]{5}$'),
 host_player_id uuid not null references saomd.players(id) on delete cascade,
 session_id uuid not null,
 quest_id bigint not null references saomd.quests(id),
 difficulty smallint not null check (difficulty between 1 and 255),
 native_difficulty smallint not null check (native_difficulty between 1 and 255),
 phase text not null default 'open' check (phase in ('open','closed')),
 expires_at timestamptz not null,
 updated_at timestamptz not null default now()
);
create index coop_rooms_live_search on saomd.coop_rooms(quest_id,expires_at) where phase='open';
create index coop_rooms_host on saomd.coop_rooms(host_player_id);
create table saomd.coop_members (
 room_number text not null references saomd.coop_rooms(room_number) on delete cascade,
 player_id uuid not null references saomd.players(id) on delete cascade,
 session_id uuid not null,
 expires_at timestamptz not null,
 primary key(room_number,player_id)
);
create index coop_members_player on saomd.coop_members(player_id);
alter table saomd.coop_rooms enable row level security;
alter table saomd.coop_members enable row level security;
revoke all on saomd.coop_rooms,saomd.coop_members from public,anon,authenticated;
-- Deliberately no Data API policies; only the authenticated Edge service uses SQL.
