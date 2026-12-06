-- Operator-only test credits are spendable in one exchange season.
-- They do not create battle attempts or advance EP milestones or story gates.
create table saomd.ranking_ep_exchange_test_credits (
  player_id uuid not null references saomd.players (id) on delete cascade,
  pack_id text not null,
  revision bigint not null,
  grant_key text not null check (grant_key ~ '^[a-z0-9][a-z0-9-]{0,119}$'),
  granted_ep integer not null check (granted_ep between 1 and 1000000),
  created_at timestamptz not null default now(),
  primary key (player_id, pack_id, revision, grant_key),
  foreign key (pack_id, revision) references saomd.ios_content_packs (id, revision) on delete restrict
);

alter table saomd.ranking_ep_exchange_test_credits enable row level security;
revoke all on saomd.ranking_ep_exchange_test_credits from public, anon, authenticated, service_role;
