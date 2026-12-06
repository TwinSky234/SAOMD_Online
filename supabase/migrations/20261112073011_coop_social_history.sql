create table saomd.coop_history (
  player_id uuid references saomd.players on delete cascade,
  peer_id uuid references saomd.players on delete cascade,
  last_played_at timestamptz not null,
  primary key (player_id, peer_id),
  check (player_id <> peer_id)
);

create index coop_history_recent on saomd.coop_history (player_id, last_played_at desc);

create table saomd.coop_history_departures (
  host_player_id uuid references saomd.players on delete cascade,
  session_id uuid,
  primary key (host_player_id, session_id)
);

alter table saomd.coop_history enable row level security;
alter table saomd.coop_history_departures enable row level security;
revoke all on saomd.coop_history, saomd.coop_history_departures from public, anon, authenticated;
