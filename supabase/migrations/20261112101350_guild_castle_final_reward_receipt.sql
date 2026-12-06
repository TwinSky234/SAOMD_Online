create table saomd.guild_castle_final_tiers (
  window_id bigint not null references saomd.guild_castle_windows on delete cascade,
  guild_id bigint not null references saomd.guilds on delete cascade,
  tier smallint not null check(tier between 1 and 10),
  primary key (window_id,guild_id)
);
alter table saomd.guild_castle_final_tiers enable row level security;
revoke all on saomd.guild_castle_final_tiers from public,anon,authenticated;
