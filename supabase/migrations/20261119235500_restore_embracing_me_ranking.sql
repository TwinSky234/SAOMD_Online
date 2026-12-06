-- Retain the original Embracing Me battle and score data, with a reconstructed
-- reward curve based on the 18 reward groups in its original drop table 9007104.
create table saomd.reconstructed_event_ranking_rewards (
 event_id bigint not null check (event_id=100000002),
 kind text not null check (kind in ('ep','place')),
 rule_id integer not null,
 target integer not null check (target>0),
 maximum integer,
 reward_group_id bigint not null check (reward_group_id>0),
 primary key (event_id,kind,rule_id),
 check ((kind='ep' and maximum is null) or (kind='place' and maximum>=target))
);
alter table saomd.reconstructed_event_ranking_rewards enable row level security;
revoke all on saomd.reconstructed_event_ranking_rewards from public, anon, authenticated, service_role;

insert into saomd.reconstructed_event_ranking_rewards
select 100000002,r.kind,r.rule_id,r.target,r.maximum,r.reward_group_id
from (values
 ('ep',0,50,null,10110),('ep',1,150,null,10210),('ep',2,300,null,10310),
 ('ep',3,500,null,10410),('ep',4,800,null,10510),('ep',5,1200,null,10610),
 ('ep',6,1600,null,11110),('ep',7,2000,null,11210),('ep',8,2500,null,11310),
 ('ep',9,3500,null,11410),('ep',10,4500,null,11510),('ep',11,6000,null,11610),
 ('place',100000201,1,1,12305),('place',100000202,2,2,12405),
 ('place',100000203,3,3,12505),('place',100000204,4,10,12605),
 ('place',100000205,11,20,12105),('place',100000206,21,50,12205)
) r(kind,rule_id,target,maximum,reward_group_id);

do $guard$
begin
 if exists (
   select 1 from saomd.reconstructed_event_ranking_rewards r
   where not exists (select 1 from saomd.master_records m
     join saomd.asset_sources s on s.name=m.source_name
     where m.source_name='reward_content' and m.collection='items'
      and m.payload->>'group_id'=r.reward_group_id::text
      and s.source_sha256='16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf'
      and m.payload->'contents'->0->>'reward_type'='1')
 ) then raise exception 'An Embracing Me reward is absent from the pinned original groups'; end if;
end;
$guard$;

alter table saomd.event_rotation_art drop constraint event_rotation_art_logical_path_check,
 add constraint event_rotation_art_logical_path_check check (
  logical_path ~ '^en/images/event/[0-9]+(_[0-9]+)?/[A-Za-z0-9_.-]+[.]png$'
  or logical_path in (
   'en/images/event/bugu/bugu_first_banner.png','en/images/event/bugu/bugu_second_banner.png',
   'en/images/event/extra/Thyme/embracing_me.png'
  )
 );
CREATE OR REPLACE FUNCTION saomd.award_closed_rotation_rankings()
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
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
      select player_id, place, total_ep, count(*) over () as entrants from saomd.ranking_event_standings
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
      where r.event_id = pack.original_content_id
        and (
          (r.f003 = 3 and s.place between r.minimum_required_rank and r.maximum_required_rank)
          or (r.f003 = 4 and pack.original_content_id in (409901,410601,412901)
            and 10 * greatest(1, ceil(1000 * (s.place-1)::numeric / s.entrants))
              between r.minimum_required_rank and r.maximum_required_rank)
        )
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
      union all
      select s.player_id, r.kind || ':' || r.rule_id,
        case when r.kind='place' then 4001 else 3001 end, r.reward_group_id
      from standings s join saomd.reconstructed_event_ranking_rewards r on r.event_id=pack.original_content_id
      where ((r.kind='place' and s.place between r.target and r.maximum)
          or (r.kind='ep' and s.total_ep>=r.target))
        and not exists (
          select 1 from saomd.master_records m
          where m.record_key=pack.original_content_id::text and m.collection='items'
            and ((m.source_name='event_point_reward' and jsonb_array_length(m.payload->'points')>0)
              or (m.source_name='event_ranking_reward' and jsonb_array_length(m.payload->'rewards')>0))
        )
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
$function$
;
revoke all on function saomd.award_closed_rotation_rankings() from public, anon, authenticated, service_role;

create temporary table continued_event_rotation on commit drop as
select * from jsonb_to_recordset($restored$[{"id":"ranking-100000002-20261217","event_id":100000002,"kind":"ranking","title":"Embracing Me","starts_at":"2026-12-17T00:00:00Z","ends_at":"2026-12-24T00:00:00Z","source_sha256":"fa368c850e43757d488e033c8ff93b5b4b86f27790f2660253c04ed63f5ce10b","min_build":61102,"art_path":"en/images/event/extra/Thyme/embracing_me.png","art_sha256":"74d195e8d41d95903f226b58ca6a4219a1fb78dbbbf1b23d7f97e973ad9d4485","art_bytes":319311,"art_url":"https://d3d7oy0jwbcovx.cloudfront.net/ios-v8-en-1/rotation/event-art/74d195e8d41d95903f226b58ca6a4219a1fb78dbbbf1b23d7f97e973ad9d4485/embracing_me.png","files":[{"path":"en/images/event/extra/Thyme/embracing_me.png","sha256":"74d195e8d41d95903f226b58ca6a4219a1fb78dbbbf1b23d7f97e973ad9d4485","bytes":319311}],"offers":[],"rates":[],"has_story":false}]$restored$::jsonb)
as event (
  id text, event_id bigint, title text, kind text, starts_at timestamptz, ends_at timestamptz,
  source_sha256 text, min_build integer, art_path text, art_sha256 text, art_bytes bigint,
  art_url text, files jsonb, offers jsonb, rates jsonb, has_story boolean
);

do $guard$
begin
  if exists (
    select 1 from continued_event_rotation d
    join saomd.ios_content_packs p on p.original_content_id=d.event_id and p.id<>d.id
    where p.kind in ('event','ranking') and p.enabled and p.status='published'
    and tstzrange(d.starts_at,d.ends_at,'[)') && tstzrange(p.starts_at,p.ends_at,'[)')
  ) then raise exception 'Recovered event overlaps an existing release'; end if;
end;
$guard$;

insert into saomd.event_rotation_art(logical_path,sha256,byte_size)
select distinct art_path,art_sha256,art_bytes from continued_event_rotation
on conflict (logical_path,sha256) do nothing;

insert into saomd.ios_content_packs(id,revision,kind,original_content_id,source_sha256,
  min_client_build,max_client_build,status,enabled,starts_at,ends_at,dependencies_verified)
select id,1,kind,event_id,source_sha256,min_build,2147483647,'published',true,starts_at,ends_at,true
from continued_event_rotation
on conflict (id,revision) do nothing;

insert into saomd.ios_content_pack_files(pack_id,revision,logical_path,byte_size,sha256)
select d.id,1,f.path,f.bytes,f.sha256 from continued_event_rotation d
cross join lateral jsonb_to_recordset(d.files) as f(path text,bytes bigint,sha256 text)
on conflict (pack_id,revision,logical_path) do nothing;

insert into saomd.event_ep_exchange_quest_rates(pack_id,revision,quest_id,difficulty,points)
select d.id,1,r.quest_id,r.difficulty,r.points from continued_event_rotation d
cross join lateral jsonb_to_recordset(d.rates) as r(quest_id bigint,difficulty smallint,points integer)
on conflict (pack_id,revision,quest_id,difficulty) do nothing;

insert into saomd.ranking_ep_exchange_offers(pack_id,revision,offer_id,label,item_id,amount,cost_ep,enabled)
select d.id,1,r.offer_id,r.label,r.item_id,r.amount,r.cost_ep,true from continued_event_rotation d
cross join lateral jsonb_to_recordset(d.offers) as r(offer_id text,label text,item_id bigint,amount integer,cost_ep integer)
on conflict (pack_id,revision,offer_id) do nothing;

set constraints all immediate;

do $guard$
begin
  if exists (
    select 1 from continued_event_rotation d
    cross join lateral jsonb_to_recordset(d.rates) q(quest_id bigint,difficulty smallint,points integer)
    left join saomd.verified_event_ep_exchange_quest_rates r on
      (r.pack_id,r.revision,r.quest_id,r.difficulty,r.points)=(d.id,1,q.quest_id,q.difficulty,q.points)
    where r.pack_id is null
  ) then raise exception 'An EP earning rate does not match a recovered quest and difficulty'; end if;
  if exists (
    select 1 from continued_event_rotation d
    cross join lateral jsonb_to_recordset(d.offers) q(offer_id text,native_reward_group_id bigint)
    left join saomd.verified_event_ep_exchange_offers o on
      (o.pack_id,o.revision,o.offer_id,o.native_reward_group_id)=(d.id,1,q.offer_id,q.native_reward_group_id)
    where o.pack_id is null
  ) then raise exception 'An EP Market offer does not match its pinned native reward group'; end if;
end;
$guard$;

lock table saomd.notices in share row exclusive mode;
select setval('saomd.notices_id_seq', greatest(
  (select coalesce(max(id),1) from saomd.notices),
  (select last_value from saomd.notices_id_seq)
));
insert into saomd.notices(rotation_key,title,body_text,category,starts_at,ends_at,published,image_url)
select id,left(title,160),
  case
    when kind='ranking' then 'Find the original six battle difficulties in Extra Quest. The EP and placement reward curve has been reconstructed.'
    when jsonb_array_length(offers)>0 then 'Clear Extra Quests to earn EP. Spend your points in the EP Market.'
    when has_story then 'Earn EP to unlock episodes in Extra Quest and replay them in the Story Event Archive.'
    else 'Find this limited-time event under Extra Quest.'
  end, 'event',starts_at,ends_at,true,art_url from continued_event_rotation
on conflict (rotation_key) do nothing;
