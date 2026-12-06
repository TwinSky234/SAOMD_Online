create table saomd.guilds (
  id bigint generated always as identity primary key,
  name text not null check (char_length(name) between 1 and 10),
  icon_id integer not null check (icon_id between 1 and 3),
  mood integer not null check (mood between 0 and 255),
  requires_approval boolean not null,
  board text not null default '',
  created_at timestamptz not null default now()
);

create table saomd.guild_members (
  player_id uuid primary key references saomd.players on delete cascade,
  guild_id bigint not null references saomd.guilds on delete cascade,
  role text not null check (role in ('commander', 'vice_commander', 'member')),
  joined_at timestamptz not null default now()
);

create index guild_members_by_guild on saomd.guild_members (guild_id);
create unique index guild_single_commander on saomd.guild_members (guild_id) where role = 'commander';
create unique index guild_single_vice on saomd.guild_members (guild_id) where role = 'vice_commander';

create table saomd.guild_join_requests (
  player_id uuid references saomd.players on delete cascade,
  guild_id bigint references saomd.guilds on delete cascade,
  requested_at timestamptz not null default now(),
  primary key (player_id, guild_id)
);

create index guild_requests_by_guild on saomd.guild_join_requests (guild_id, requested_at);

create table saomd.guild_membership_changes (
  player_id uuid references saomd.players on delete cascade,
  membership_day date,
  used smallint not null check (used between 1 and 2),
  primary key (player_id, membership_day)
);

create table saomd.guild_chat_messages (
  id bigint generated always as identity primary key,
  guild_id bigint not null references saomd.guilds on delete cascade,
  player_id uuid not null references saomd.players on delete cascade,
  request_key text not null check (request_key ~ '^[A-Za-z0-9_-]{8,100}$'),
  message text not null check (char_length(message) between 1 and 256),
  sent_at timestamptz not null default now(),
  unique (guild_id, player_id, request_key)
);

create index guild_chat_recent on saomd.guild_chat_messages (guild_id, id desc);

alter table saomd.guilds enable row level security;
alter table saomd.guild_members enable row level security;
alter table saomd.guild_join_requests enable row level security;
alter table saomd.guild_membership_changes enable row level security;
alter table saomd.guild_chat_messages enable row level security;
revoke all on saomd.guilds, saomd.guild_members, saomd.guild_join_requests, saomd.guild_membership_changes,
  saomd.guild_chat_messages from public, anon, authenticated;
