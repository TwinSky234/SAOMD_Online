create table saomd.weapon_scout_windows (
  client_id integer not null check (client_id in (1555102,1555103)),
  starts_at timestamptz not null,
  ends_at timestamptz not null check (ends_at > starts_at),
  primary key (client_id, starts_at)
);
alter table saomd.weapon_scout_windows enable row level security;
revoke all on saomd.weapon_scout_windows from public, anon, authenticated, service_role;

alter table saomd.gifts drop constraint gifts_reward_type_check,
  add constraint gifts_reward_type_check check (reward_type in (1,2,3,4,101));
alter table saomd.weapon_scout_inventory drop constraint weapon_scout_inventory_origin_check,
  add constraint weapon_scout_inventory_origin_check check (
    (origin='weapon-scout' and draw_id is not null) or
    (origin in ('legacy','quest','ranking-gift') and draw_id is null)
  );

create or replace function saomd.award_closed_rotation_rankings()
returns void language plpgsql set search_path = '' as $$
declare
  pack record;
begin
  for pack in
    select p.id,p.revision,p.original_content_id
    from saomd.ios_content_packs p
    where p.kind = 'ranking' and p.status = 'published' and p.enabled and p.dependencies_verified
      and p.source_sha256 = 'fa368c850e43757d488e033c8ff93b5b4b86f27790f2660253c04ed63f5ce10b'
      and p.ends_at <= statement_timestamp()
      and p.id <> 'ranking-os-episode-0-pilot'
      and not exists (select 1 from saomd.ranking_rotation_finalized f
        where (f.pack_id,f.revision) = (p.id,p.revision))
    order by p.id,p.revision
    for update of p skip locked
  loop
    with standings as materialized (
      select player_id, place, total_ep from saomd.ranking_event_standings
      where (pack_id,revision) = (pack.id,pack.revision)
    ), placements as (
      select s.player_id, r.local_id, r.reward_group_id,
        count(*) over (partition by s.player_id) as matching_brackets
      from standings s
      join saomd.master_records m on m.source_name = 'event_ranking_reward'
        and m.collection = 'items' and m.record_key = pack.original_content_id::text
      join saomd.asset_sources a on a.name = m.source_name
        and a.source_sha256 = '192ceee623558699d5e64450cf87eb2338657b25c2f556dec96e665d9abe53ed'
      cross join lateral jsonb_to_recordset(m.payload->'rewards') as r(
        local_id integer, event_id integer, reward_group_id bigint, f003 integer,
        minimum_required_rank integer, maximum_required_rank integer
      )
      where r.event_id = pack.original_content_id and r.f003 = 3
        and s.place between r.minimum_required_rank and r.maximum_required_rank
    ), ep_milestones as (
      -- Number the filtered master rows before applying any player's threshold.
      -- This is the same zero-based key used by the in-game reward endpoint.
      select row_number() over (order by row.ordinality)-1 as milestone_key,
        (row.payload->>'points')::integer as target,
        (row.payload->>'reward_group_id')::bigint as reward_group_id
      from saomd.master_records m
      join saomd.asset_sources a on a.name = m.source_name
        and a.source_sha256 = 'fce6fcbacdb97fe9c8a1f6145d4e4bf86e68130647197fcdd02144e854179d34'
      cross join lateral jsonb_array_elements(m.payload->'points') with ordinality row(payload,ordinality)
      where m.source_name = 'event_point_reward' and m.collection = 'items'
        and m.record_key = pack.original_content_id::text
        and row.payload->>'event_id' = pack.original_content_id::text
    ), earned as (
      select player_id, 'place:' || local_id as source_suffix, 4001 as reason_id, reward_group_id
      from placements where matching_brackets = 1
      union all
      select s.player_id, 'ep:' || e.milestone_key, 3001, e.reward_group_id
      from standings s join ep_milestones e on s.total_ep >= e.target
      where e.target > 0 and e.reward_group_id > 0
    )
    insert into saomd.gifts (player_id,source_key,reason_id,reward_type,reward_id,amount)
    select p.player_id,
      'ranking:' || pack.id || ':' || pack.revision || ':' || p.source_suffix || ':' || c.content_id,
      p.reason_id,c.reward_type,c.reward_id,c.amount
    from earned p
    join saomd.master_records m on m.source_name = 'reward_content'
      and m.collection = 'items' and m.payload->>'group_id' = p.reward_group_id::text
    join saomd.asset_sources a on a.name = m.source_name
      and a.source_sha256 = '16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf'
    cross join lateral jsonb_to_recordset(m.payload->'contents') as c(
      content_id bigint, reward_type smallint, reward_id bigint, amount bigint
    )
    where (c.reward_type in (1,3,4,101) or (p.reason_id=4001 and c.reward_type=2))
      and c.content_id between 1 and 4294967295
      and c.reward_id between 0 and 4294967295 and c.amount between 1 and 2147483647
    on conflict (player_id,source_key) do nothing;

    insert into saomd.ranking_rotation_finalized (pack_id,revision) values (pack.id,pack.revision)
    on conflict (pack_id,revision) do nothing;
  end loop;
end;
$$;
revoke all on function saomd.award_closed_rotation_rankings() from public, anon, authenticated, service_role;
