create table saomd.login_bonus_campaign_schedule (
  campaign_id integer primary key check (campaign_id > 1),
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  enabled boolean not null default false,
  check (ends_at > starts_at)
);

create table saomd.login_bonus_days (
  player_id uuid not null references saomd.players(id) on delete cascade,
  campaign_id integer not null check (campaign_id > 0),
  bonus_day date not null,
  reward_day smallint not null check (reward_day between 1 and 90),
  primary key (player_id, campaign_id, bonus_day)
);

alter table saomd.login_bonus_campaign_schedule enable row level security;
alter table saomd.login_bonus_days enable row level security;
revoke all on saomd.login_bonus_campaign_schedule, saomd.login_bonus_days
  from public, anon, authenticated, service_role;
