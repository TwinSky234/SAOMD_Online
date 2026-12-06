-- Read the original reward groups for this event from the imported masters.
create function saomd.bob_first_rank_rewards(p_event integer)
returns table (rank integer, content_id bigint, reward_type smallint, reward_id bigint, amount bigint, description text)
language sql stable set search_path = ''
as $$
  select m.rank, c.content_id, c.reward_type, c.reward_id, c.amount, c.description
  from saomd.master_records milestones
  join saomd.asset_sources milestone_source on milestone_source.name = milestones.source_name
    and milestone_source.source_sha256 = '8666d0806001bd6999fbb7ad015af50e7270c342622df39677c11f63595a9422'
  cross join lateral jsonb_to_recordset(milestones.payload->'rank_rewards') as m(rank integer, reward_group_id integer)
  join saomd.master_records rewards on rewards.source_name = 'reward_content'
    and rewards.payload->>'group_id' = m.reward_group_id::text
  join saomd.asset_sources reward_source on reward_source.name = rewards.source_name
    and reward_source.source_sha256 = '16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf'
  cross join lateral jsonb_to_recordset(rewards.payload->'contents')
    as c(content_id bigint, reward_type smallint, reward_id bigint, amount bigint, description text)
  where milestones.source_name = 'event_pvp_rank_first_reach_reward'
    and milestones.record_key = p_event::text
    and milestones.payload->>'event_id' = p_event::text
    and m.rank between 1 and 100 and c.content_id > 0 and c.reward_id >= 0
    and c.amount between 1 and 2147483647
$$;
revoke all on function saomd.bob_first_rank_rewards(integer) from public, anon, authenticated, service_role;

-- Col rows are listed and claimed only by clients with a verified native Col consumer.
alter table saomd.gifts drop constraint gifts_reward_type_check,
  add constraint gifts_reward_type_check check (reward_type in (1, 3, 4, 101));

-- Use the saved rank. The Gift Box's unique source key makes concurrent reads
-- and retries safe, including backfill for players who already reached a rank.
create function saomd.queue_fourth_bob_gifts(p_player uuid)
returns void language sql set search_path = ''
as $$
  insert into saomd.gifts(player_id, source_key, reason_id, reward_type, reward_id, amount)
  select p_player, 'bob:first:460401:' || reward.content_id, 9001,
    reward.reward_type, reward.reward_id, reward.amount
  from saomd.fourth_bob_ranks earned
  cross join saomd.bob_first_rank_rewards(460401) reward
  where earned.player_id = p_player and earned.stars >= (reward.rank - 1) * 3
    and reward.reward_type in (1, 3, 4, 101)
  order by reward.rank, reward.content_id
  on conflict (player_id, source_key) do nothing
$$;
revoke all on function saomd.queue_fourth_bob_gifts(uuid) from public, anon, authenticated, service_role;
