-- The original 4th BoB prize bundles follow the first-rank bundles in reward_content.
-- Reconstruct the rank boundaries from the archived first-season display and bundle order.
create function saomd.fourth_bob_final_rewards()
returns table (rank_min integer, rank_max integer, content_id bigint, reward_type smallint,
               reward_id bigint, amount bigint, description text)
language sql stable set search_path = ''
as $$
  select bracket.rank_min, bracket.rank_max, c.content_id, c.reward_type, c.reward_id, c.amount, c.description
  from (values
    (96, 100, '8460422'), (91, 95, '8460423'), (81, 90, '8460424'),
    (71, 80, '8460425'), (61, 70, '8460426'), (51, 60, '8460427'),
    (41, 50, '8460428'), (31, 40, '8460429'), (21, 30, '8460430'),
    (11, 20, '8460431'), (1, 10, '8460432')
  ) as bracket(rank_min, rank_max, group_id)
  join saomd.master_records rewards on rewards.source_name = 'reward_content'
    and rewards.payload->>'group_id' = bracket.group_id
  join saomd.asset_sources source on source.name = rewards.source_name
    and source.source_sha256 = '16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf'
  cross join lateral jsonb_to_recordset(rewards.payload->'contents')
    as c(content_id bigint, reward_type smallint, reward_id bigint, amount bigint, description text)
  where c.content_id > 0 and c.reward_type in (1, 3, 4) and c.reward_id >= 0
    and c.amount between 1 and 2147483647
$$;
revoke all on function saomd.fourth_bob_final_rewards() from public, anon, authenticated, service_role;

create table saomd.fourth_bob_finalization (
  event_id integer primary key check (event_id = 460401),
  closed_at timestamptz not null
);
alter table saomd.fourth_bob_finalization enable row level security;
revoke all on saomd.fourth_bob_finalization from public, anon, authenticated, service_role;

-- Keep both existing entry points and their result shape. Take the same lock
-- as the underlying queue so admission cannot race the season close.
alter function saomd.fourth_bob_ticket(uuid, uuid, text) rename to fourth_bob_open_ticket;
alter function saomd.fourth_bob_battle_ticket(uuid, uuid, text) rename to fourth_bob_open_battle_ticket;

create function saomd.fourth_bob_ticket(p_player uuid, p_session uuid, p_action text)
returns jsonb language plpgsql set search_path = '' as $$
begin
  perform pg_catalog.pg_advisory_xact_lock(460401, 1);
  if p_action not in ('cancel', 'finish') and exists (select 1 from saomd.fourth_bob_finalization) then
    return null;
  end if;
  return saomd.fourth_bob_open_ticket(p_player, p_session, p_action);
end;
$$;
revoke all on function saomd.fourth_bob_ticket(uuid, uuid, text) from public, anon, authenticated, service_role;

create function saomd.fourth_bob_battle_ticket(p_player uuid, p_session uuid, p_action text)
returns jsonb language plpgsql set search_path = '' as $$
begin
  perform pg_catalog.pg_advisory_xact_lock(460401, 2);
  if p_action not in ('cancel', 'finish') and exists (select 1 from saomd.fourth_bob_finalization) then
    return null;
  end if;
  return saomd.fourth_bob_open_battle_ticket(p_player, p_session, p_action);
end;
$$;
revoke all on function saomd.fourth_bob_battle_ticket(uuid, uuid, text) from public, anon, authenticated, service_role;

-- Admin-only. No schedule is set by this migration. Closing and queuing the
-- complete prizes are atomic, and replay never creates a second gift.
create function saomd.close_fourth_bob_season()
returns bigint language plpgsql set search_path = '' as $$
declare
  queued bigint;
begin
  perform pg_catalog.pg_advisory_xact_lock(460401, 1);
  perform pg_catalog.pg_advisory_xact_lock(460401, 2);
  perform pg_catalog.pg_advisory_xact_lock(460401, 3);
  if exists (select 1 from saomd.fourth_bob_finalization) then return 0; end if;
  if exists (
    select 1 from saomd.fourth_bob_results
    where host_stars is null and expires_at > pg_catalog.clock_timestamp()
  ) then
    raise exception 'Fourth BoB has matches awaiting results';
  end if;
  if not (
    select count(*) = 179 and count(distinct content_id) = 179 and count(distinct rank_min) = 11
    from saomd.fourth_bob_final_rewards()
  ) then
    raise exception 'Fourth BoB final prize catalog is incomplete';
  end if;

  insert into saomd.fourth_bob_finalization(event_id, closed_at)
  values (460401, pg_catalog.clock_timestamp());

  insert into saomd.gifts(player_id, source_key, reason_id, reward_type, reward_id, amount)
  select earned.player_id, 'bob:final:460401:' || reward.content_id, 9001,
    reward.reward_type, reward.reward_id, reward.amount
  from saomd.fourth_bob_ranks earned
  join saomd.fourth_bob_final_rewards() reward on 1 + earned.stars / 3 between reward.rank_min and reward.rank_max
  on conflict (player_id, source_key) do nothing;
  get diagnostics queued = row_count;
  return queued;
end;
$$;
revoke all on function saomd.close_fourth_bob_season() from public, anon, authenticated, service_role;
