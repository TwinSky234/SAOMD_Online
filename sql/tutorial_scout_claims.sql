-- Additive private claim receipt. No existing player, wallet or party updates.
create table if not exists saomd.tutorial_scout_claims (
 player_id uuid primary key references saomd.players(id),
 character_id bigint not null references saomd.characters(id),
 response jsonb not null,
 created_at timestamptz not null default now()
);
alter table saomd.tutorial_scout_claims enable row level security;
revoke all on saomd.tutorial_scout_claims from public,anon,authenticated;
