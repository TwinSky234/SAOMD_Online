alter table saomd.guilds
  add column background_id integer not null default 5001 check (background_id > 0),
  add column building_points integer not null default 0 check (building_points >= 0);

create table saomd.guild_background_unlocks (
  guild_id bigint not null references saomd.guilds(id) on delete cascade,
  background_id integer not null check (background_id > 0),
  level integer not null default 1 check (level > 0),
  primary key (guild_id, background_id)
);

create table saomd.guild_investments (
  guild_id bigint not null references saomd.guilds(id) on delete cascade,
  offer_id integer not null check (offer_id > 0),
  col integer not null check (col > 0),
  primary key (guild_id, offer_id)
);

create table saomd.guild_investment_receipts (
  player_id uuid not null references saomd.players(id) on delete cascade,
  request_key uuid not null,
  guild_id bigint not null,
  offer_id integer not null check (offer_id > 0),
  units smallint not null check (units between 1 and 10),
  investment_day date not null,
  gold_before integer not null check (gold_before >= 0),
  gold_after integer not null check (gold_after >= 0),
  purchased boolean not null,
  recorded_at timestamptz not null default now(),
  primary key (player_id, request_key),
  check (gold_before - gold_after = units * 50000)
);

create index guild_investment_receipts_player_day on saomd.guild_investment_receipts(player_id, investment_day);
create index guild_investment_receipts_wallet on saomd.guild_investment_receipts(player_id, recorded_at);

alter table saomd.guild_background_unlocks enable row level security;
alter table saomd.guild_investments enable row level security;
alter table saomd.guild_investment_receipts enable row level security;
revoke all on saomd.guild_background_unlocks, saomd.guild_investments, saomd.guild_investment_receipts
  from public, anon, authenticated;
