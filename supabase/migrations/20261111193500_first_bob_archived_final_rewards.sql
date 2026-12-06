-- The four highest brackets match the archived Season 1 rewards screen.
-- The remaining bracket boundaries follow the prize bundles in descending order.
create function saomd.first_bob_final_rewards()
returns table (rank_min integer, rank_max integer, content_id bigint, reward_type smallint,
               reward_id bigint, amount bigint, description text)
language sql stable set search_path = ''
as $$
  select bracket.rank_min, bracket.rank_max, c.content_id, c.reward_type, c.reward_id, c.amount, c.description
  from (values
    (96, 100, '8460121'), (91, 95, '8460122'), (81, 90, '8460123'),
    (71, 80, '8460124'), (61, 70, '8460125'), (51, 60, '8460126'),
    (41, 50, '8460127'), (31, 40, '8460128'), (21, 30, '8460129'),
    (11, 20, '8460130'), (1, 10, '8460131')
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

revoke all on function saomd.first_bob_final_rewards() from public, anon, authenticated, service_role;
