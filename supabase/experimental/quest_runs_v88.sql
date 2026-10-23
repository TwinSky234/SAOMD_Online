-- LOCAL TEST CANDIDATE ONLY. Not a deployed migration or enabled reward service.
-- No writes to formation, selected party, characters, Scout, or existing wallets.
create table saomd.quest_runs_v88 (
 id uuid primary key,
 host_player_id uuid not null references saomd.players(id),
 room_number text not null check(room_number ~ '^[0-9]{5}$'),
 host_session uuid not null,
 request_key text not null check(request_key ~ '^[A-Za-z0-9_-]{8,100}$'),
 quest_id bigint not null references saomd.quests(id),
 difficulty smallint not null check(difficulty between 1 and 255),
 manifest jsonb not null,
 state text not null check(state in ('prepared','started','finished','cancelled')),
 created_at timestamptz not null default now(),
 started_at timestamptz,
 unique(host_player_id,request_key)
);
create index quest_runs_v88_quest on saomd.quest_runs_v88(quest_id);
create index quest_runs_v88_room on saomd.quest_runs_v88(room_number,host_session);
create unique index quest_runs_v88_one_active_room on saomd.quest_runs_v88(room_number,host_session) where state in ('prepared','started');
create table saomd.quest_run_members_v88 (
 run_id uuid not null references saomd.quest_runs_v88(id),
 player_id uuid not null references saomd.players(id),
 session_id uuid not null,
 formation_snapshot jsonb,
 outcome text check(outcome in ('success','give_up','failed')),
 duration_ms bigint check(duration_ms between 0 and 86400000),
 receipt jsonb,
 primary key(run_id,player_id),
 check((outcome is null and receipt is null and duration_ms is null) or (outcome is not null and receipt is not null and duration_ms is not null)),
 check(outcome is distinct from 'success' or duration_ms>0)
);
create index quest_run_members_v88_player on saomd.quest_run_members_v88(player_id,run_id);
create table saomd.quest_run_keys_v88 (
 run_id uuid not null,
 player_id uuid not null,
 item_id bigint not null,
 amount bigint not null check(amount>0),
 primary key(run_id,player_id,item_id),
 foreign key(run_id,player_id) references saomd.quest_run_members_v88(run_id,player_id)
);
create table saomd.quest_run_rewards_v88 (
 run_id uuid not null,
 player_id uuid not null,
 grants jsonb not null,
 delivery_state text not null default 'pending-native' check(delivery_state in ('pending-native','verified')),
 created_at timestamptz not null default now(),
 primary key(run_id,player_id),
 foreign key(run_id,player_id) references saomd.quest_run_members_v88(run_id,player_id)
);
create index quest_run_keys_v88_player on saomd.quest_run_keys_v88(player_id);
create index quest_run_rewards_v88_player on saomd.quest_run_rewards_v88(player_id);
create table saomd.quest_run_progress_v88 (
 player_id uuid not null references saomd.players(id),
 quest_id bigint not null references saomd.quests(id),
 difficulty smallint not null check(difficulty between 1 and 255),
 clear_count bigint not null check(clear_count>0),
 best_duration_ms bigint not null check(best_duration_ms>0),
 primary key(player_id,quest_id,difficulty)
);
create index quest_run_progress_v88_quest on saomd.quest_run_progress_v88(quest_id);
alter table saomd.quest_runs_v88 enable row level security;
alter table saomd.quest_run_members_v88 enable row level security;
alter table saomd.quest_run_keys_v88 enable row level security;
alter table saomd.quest_run_rewards_v88 enable row level security;
alter table saomd.quest_run_progress_v88 enable row level security;
revoke all on saomd.quest_runs_v88,saomd.quest_run_members_v88,saomd.quest_run_keys_v88,saomd.quest_run_rewards_v88,saomd.quest_run_progress_v88 from public,anon,authenticated;
