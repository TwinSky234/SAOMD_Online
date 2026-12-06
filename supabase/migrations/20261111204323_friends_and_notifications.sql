create table saomd.player_follows (
  player_id uuid references saomd.players on delete cascade,
  followed_player_id uuid references saomd.players on delete cascade,
  followed_at timestamptz not null default now(),
  check (player_id <> followed_player_id),
  primary key (player_id, followed_player_id)
);
create index player_follows_incoming on saomd.player_follows (followed_player_id, player_id);

create table saomd.friend_notifications (
  id bigint generated always as identity primary key,
  player_id uuid not null references saomd.players on delete cascade,
  follower_id uuid not null references saomd.players on delete cascade,
  created_at timestamptz not null default now(),
  read_at timestamptz,
  check (player_id <> follower_id),
  unique (player_id, follower_id)
);
create index friend_notifications_recent on saomd.friend_notifications (player_id, id desc);

alter table saomd.player_follows enable row level security;
alter table saomd.friend_notifications enable row level security;
revoke all on saomd.player_follows, saomd.friend_notifications from public, anon, authenticated;
