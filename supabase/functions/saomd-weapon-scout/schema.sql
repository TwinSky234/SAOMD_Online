-- Isolated deployment schema. No existing save, formation, wallet or rollout row
-- is changed by installing it. No player receives a default enabled gate.
begin;
create table if not exists saomd.weapon_scout_rollout (
  player_id uuid primary key references saomd.players(id),
  enabled boolean not null default false,
  max_count smallint not null default 1 check (max_count in (1,11)),
  updated_at timestamptz not null default now()
);
create table if not exists saomd.weapon_scout_draws (
  player_id uuid not null references saomd.players(id),
  request_key uuid not null,
  draw_id uuid not null,
  request_fingerprint text not null check (request_fingerprint ~ '^[a-f0-9]{64}$'),
  request jsonb not null check (jsonb_typeof(request)='object'),
  receipt jsonb not null check (jsonb_typeof(receipt)='object'),
  created_at timestamptz not null default now(),
  acknowledged_at timestamptz,
  native_after_digest text check (native_after_digest ~ '^[a-f0-9]{64}$'),
  primary key (player_id,request_key),
  unique (player_id,draw_id),
  check ((receipt->>'owner'=player_id::text) is true),
  check ((receipt->>'request_key'=request_key::text) is true),
  check ((receipt->>'draw_id'=draw_id::text) is true),
  check ((receipt->>'request_fingerprint'=request_fingerprint) is true),
  check ((acknowledged_at is null)=(native_after_digest is null))
);
create unique index if not exists weapon_scout_one_pending_per_player
  on saomd.weapon_scout_draws(player_id) where acknowledged_at is null;
-- Grant ledger for distinct new instances, not a replacement for an existing
-- player's complete equipment/upgrade save. No baseline gear is imported here.
create table if not exists saomd.weapon_scout_inventory (
  player_id uuid not null references saomd.players(id),
  native_id integer not null check (native_id>0),
  master_equipment_id bigint not null references saomd.equipment(id),
  draw_id uuid not null,
  level integer not null default 1 check (level=1),
  favorite boolean not null default false check (favorite=false),
  created_at timestamptz not null default now(),
  primary key (player_id,native_id),
  foreign key (player_id,draw_id) references saomd.weapon_scout_draws(player_id,draw_id)
);
create index if not exists weapon_scout_inventory_by_draw on saomd.weapon_scout_inventory(player_id,draw_id);
alter table saomd.weapon_scout_rollout enable row level security;
alter table saomd.weapon_scout_draws enable row level security;
alter table saomd.weapon_scout_inventory enable row level security;
revoke all on saomd.weapon_scout_rollout,saomd.weapon_scout_draws,saomd.weapon_scout_inventory from public,anon,authenticated;
commit;
