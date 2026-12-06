-- Event ranking is separate from player rank EXP and legacy personal practice.
-- The scheduled, verified content-pack revision is the season identity.
create table saomd.ranking_event_attempts (
  player_id uuid not null,
  run_id uuid not null,
  pack_id text not null,
  revision bigint not null,
  score bigint not null check (score between 0 and 2147483647),
  event_points integer not null check (event_points between 0 and 1000000),
  duration_ms integer not null check (duration_ms between 1 and 86400000),
  finished_at timestamptz not null,
  primary key (player_id, run_id),
  foreign key (player_id, run_id) references saomd.quest_rank_runs(player_id, run_id) on delete cascade,
  foreign key (pack_id, revision) references saomd.ios_content_packs(id, revision) on delete restrict
);
create index ranking_event_attempts_best_idx on saomd.ranking_event_attempts
  (pack_id, revision, player_id, score desc, duration_ms, finished_at, run_id);
alter table saomd.ranking_event_attempts enable row level security;
revoke all on saomd.ranking_event_attempts from public, anon, authenticated;

-- These views compare authenticated player records. They are internal to the
-- Edge Function and are never exposed to clients through the Data API.
create view saomd.ranking_event_standings with (security_invoker = true) as
with attempts as (
  select a.*,
    sum(event_points) over (partition by pack_id, revision, player_id) as total_ep,
    row_number() over (partition by pack_id, revision, player_id
      order by score desc, duration_ms, finished_at, run_id) as attempt_order
  from saomd.ranking_event_attempts a
), best as (
  select * from attempts where attempt_order = 1
)
select pack_id, revision, player_id, score, total_ep, duration_ms, finished_at,
  row_number() over (partition by pack_id, revision order by score desc, duration_ms,
    finished_at, run_id, player_id) as place
from best;
revoke all on saomd.ranking_event_standings from public, anon, authenticated;

