alter table saomd.guild_join_requests add column id integer generated always as identity unique;
alter table saomd.guilds add column description text not null default '' check (char_length(description) <= 256);

create table saomd.guild_invitations (
  id integer generated always as identity primary key,
  guild_id bigint not null references saomd.guilds on delete cascade,
  player_id uuid not null references saomd.players on delete cascade,
  invited_by uuid not null references saomd.players on delete cascade,
  invited_at timestamptz not null default now(),
  unique (guild_id, player_id)
);

create index guild_invitations_by_player on saomd.guild_invitations (player_id, invited_at);
alter table saomd.guild_invitations enable row level security;
revoke all on saomd.guild_invitations from public, anon, authenticated;
