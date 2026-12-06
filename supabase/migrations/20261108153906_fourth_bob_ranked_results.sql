-- Matchmaking rows are disposable. Keep the admitted identities and sessions
-- available through Photon disconnect so either device can report or retry.
create table saomd.fourth_bob_results (
  battle_id integer primary key,
  room_key uuid not null unique,
  host_id uuid not null references saomd.players(id) on delete cascade,
  guest_id uuid not null references saomd.players(id) on delete cascade,
  host_session uuid not null,
  guest_session uuid not null,
  host_uid integer not null,
  guest_uid integer not null,
  expires_at timestamptz not null,
  host_report integer[],
  guest_report integer[],
  host_stars integer,
  guest_stars integer
);
create table saomd.fourth_bob_ranks (
  player_id uuid primary key references saomd.players(id) on delete cascade,
  stars integer not null check (stars between 0 and 299),
  on_win_streak boolean not null
);
alter table saomd.fourth_bob_results enable row level security;
alter table saomd.fourth_bob_ranks enable row level security;
revoke all on saomd.fourth_bob_results, saomd.fourth_bob_ranks from public, anon, authenticated, service_role;
create index fourth_bob_results_host_idx on saomd.fourth_bob_results(host_id);
create index fourth_bob_results_guest_idx on saomd.fourth_bob_results(guest_id);
create index fourth_bob_results_pending_expiry_idx on saomd.fourth_bob_results(expires_at) where host_stars is null;

create function saomd.fourth_bob_admit_result() returns trigger
language plpgsql set search_path = '' as $$
begin
  insert into saomd.fourth_bob_results (
    battle_id, room_key, host_id, guest_id, host_session, guest_session, host_uid, guest_uid, expires_at
  )
  select new.id, new.room_key, new.host_id, new.guest_id, new.host_session, new.guest_session,
    host.native_user_id::integer, guest.native_user_id::integer, new.expires_at + interval '2 minutes'
  from saomd.multiplayer_identities host cross join saomd.multiplayer_identities guest
  where host.player_id = new.host_id and guest.player_id = new.guest_id;
  return new;
end;
$$;
revoke all on function saomd.fourth_bob_admit_result() from public, anon, authenticated, service_role;
create trigger fourth_bob_admit_result after update of guest_room_joined on saomd.fourth_bob_battles
for each row when (new.guest_room_joined and not old.guest_room_joined)
execute function saomd.fourth_bob_admit_result();

-- Event 460401 help subtracts received damage and floors the score at zero.
-- Reconstruction: subtract it 1:1, keep crowns on a loss, award one extra
-- crown from the second consecutive win, and advance one rank per three.
create function saomd.fourth_bob_result(
  p_player uuid, p_session uuid, p_battle integer, p_room uuid,
  p_stage integer, p_elapsed integer, p_local_damage integer, p_local_received integer,
  p_opponent_damage integer, p_opponent_received integer
) returns jsonb
language plpgsql set search_path = '' as $$
declare
  match saomd.fourth_bob_results%rowtype;
  is_host boolean;
  report integer[];
  host_won boolean;
  guest_won boolean;
  local_score integer;
  opponent_score integer;
  stars integer;
begin
  if p_stage is distinct from 460400102
     or coalesce(p_elapsed, 0) not between 1 and 900000
     or coalesce(p_local_damage,-1) < 0 or coalesce(p_local_received,-1) < 0
     or coalesce(p_opponent_damage,-1) < 0 or coalesce(p_opponent_received,-1) < 0 then
    return null;
  end if;

  -- Settle both ranks together and serialize settlements involving a player.
  perform pg_catalog.pg_advisory_xact_lock(460401, 3);
  delete from saomd.fourth_bob_results where host_stars is null and expires_at <= pg_catalog.clock_timestamp();
  select * into match from saomd.fourth_bob_results where battle_id = p_battle and room_key = p_room;
  if not found then return null; end if;
  is_host := match.host_id = p_player and match.host_session = p_session;
  if is_host is distinct from true and (match.guest_id = p_player and match.guest_session = p_session) is distinct from true then
    return null;
  end if;

  report := array[p_stage, p_elapsed, p_local_damage, p_local_received, p_opponent_damage, p_opponent_received];
  if is_host then
    if match.host_report is not null and match.host_report <> report then return null; end if;
    if match.host_report is null then
      update saomd.fourth_bob_results set host_report = report where battle_id = p_battle returning * into match;
    end if;
  else
    if match.guest_report is not null and match.guest_report <> report then return null; end if;
    if match.guest_report is null then
      update saomd.fourth_bob_results set guest_report = report where battle_id = p_battle returning * into match;
    end if;
  end if;

  if match.host_report is null or match.guest_report is null then
    return jsonb_build_object('state', 'waiting');
  end if;
  if match.host_report[1] <> match.guest_report[1]
     or abs(match.host_report[2] - match.guest_report[2]) > 2000
     or match.host_report[3:4] <> match.guest_report[5:6] or match.host_report[5:6] <> match.guest_report[3:4] then
    return jsonb_build_object('state', 'disputed');
  end if;

  local_score := greatest(0, p_local_damage - p_local_received);
  opponent_score := greatest(0, p_opponent_damage - p_opponent_received);
  if match.host_stars is null then
    host_won := case when is_host then local_score > opponent_score else opponent_score > local_score end;
    guest_won := case when is_host then opponent_score > local_score else local_score > opponent_score end;
    insert into saomd.fourth_bob_ranks(player_id, stars, on_win_streak) values (match.host_id, host_won::integer, host_won)
      on conflict (player_id) do update set
        stars = least(299, fourth_bob_ranks.stars + host_won::integer + (host_won and fourth_bob_ranks.on_win_streak)::integer),
        on_win_streak = host_won
      returning fourth_bob_ranks.stars into match.host_stars;
    insert into saomd.fourth_bob_ranks(player_id, stars, on_win_streak) values (match.guest_id, guest_won::integer, guest_won)
      on conflict (player_id) do update set
        stars = least(299, fourth_bob_ranks.stars + guest_won::integer + (guest_won and fourth_bob_ranks.on_win_streak)::integer),
        on_win_streak = guest_won
      returning fourth_bob_ranks.stars into match.guest_stars;
    update saomd.fourth_bob_results set host_stars = match.host_stars, guest_stars = match.guest_stars
      where battle_id = p_battle;
  end if;
  stars := case when is_host then match.host_stars else match.guest_stars end;
  return jsonb_build_object(
    'state', 'settled', 'id', match.battle_id, 'room_key', match.room_key,
    'result', local_score > opponent_score, 'opponent_result', opponent_score > local_score,
    'score', local_score, 'opponent_score', opponent_score,
    'pvp_rank', 1 + stars / 3, 'star', stars % 3,
    'opponent_user_id', case when is_host then match.guest_uid else match.host_uid end
  );
end;
$$;
revoke all on function saomd.fourth_bob_result(uuid, uuid, integer, uuid, integer, integer, integer, integer, integer, integer)
from public, anon, authenticated, service_role;
