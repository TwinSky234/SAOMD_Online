-- Private reconstructed rank curve; original quest EXP amounts are server masters.
-- No backfill, formation, inventory, wallet or quest-clear mutation.
create table saomd.player_rank_policy (
 player_id uuid primary key references saomd.players(id) on delete cascade,
 policy text not null check (policy='private-rank-estimate-v1'),
 player_rank smallint not null check (player_rank between 1 and 255),
 exp_into_rank bigint not null check (exp_into_rank>=0),
 total_new_exp bigint not null check (total_new_exp>=0),
 legacy_rank_exp bigint not null check (legacy_rank_exp>=0),
 updated_at timestamptz not null default now(),
 check (player_rank<>255 or exp_into_rank=0)
);
create table saomd.quest_rank_runs (
 player_id uuid not null references saomd.players(id) on delete cascade,
 run_id uuid not null,
 quest_id bigint not null references saomd.quests(id),
 difficulty smallint not null check (difficulty between 1 and 255),
 started_at timestamptz not null default now(),
 completed_at timestamptz,
 receipt jsonb,
 primary key(player_id,run_id),
 check ((completed_at is null)=(receipt is null))
);
alter table saomd.player_rank_policy enable row level security;
alter table saomd.quest_rank_runs enable row level security;
revoke all on saomd.player_rank_policy,saomd.quest_rank_runs from public,anon,authenticated;
comment on table saomd.player_rank_policy is 'Authenticated Edge-only rank estimate v1; preserves legacy EXP independently';
comment on table saomd.quest_rank_runs is 'Owned native quest/start identities and exactly-once rank receipts; no loot or character EXP';
