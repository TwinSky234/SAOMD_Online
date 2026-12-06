create table saomd.guild_castle_room_invites (
  room_number text not null references saomd.coop_rooms on delete cascade,
  room_session_id uuid not null,
  recipient_id uuid not null references saomd.players on delete cascade,
  sent_at timestamptz not null default now(),
  primary key (room_number, recipient_id)
);
create index guild_castle_room_invites_recipient on saomd.guild_castle_room_invites(recipient_id, sent_at desc);
alter table saomd.guild_castle_room_invites enable row level security;
revoke all on saomd.guild_castle_room_invites from public, anon, authenticated;
