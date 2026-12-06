create table saomd.event_ep_exchange_quest_rates (
  pack_id text not null,
  revision bigint not null,
  quest_id bigint not null references saomd.quests (id) on delete restrict,
  difficulty smallint not null check (difficulty between 1 and 255),
  points integer not null check (points between 1 and 1000000),
  primary key (pack_id, revision, quest_id, difficulty),
  foreign key (pack_id, revision) references saomd.ios_content_packs (id, revision) on delete restrict
);

alter table saomd.event_ep_exchange_quest_rates enable row level security;
revoke all on saomd.event_ep_exchange_quest_rates from public, anon, authenticated, service_role;

-- Match operator-configured rates to the pinned original event, quest, and difficulty.
create view saomd.verified_event_ep_exchange_quest_rates with (security_invoker=true) as
with configured as (
  select pack_id, revision, quest_id, difficulty, points
  from saomd.event_ep_exchange_quest_rates
  where pack_id<>'chaos-drake-black-dragon'
  union all
  -- Keep the reconstructed rates already used by the live Chaos Drake market.
  select p.id, p.revision, c.quest_id, 2, c.points
  from saomd.ios_content_packs p
  cross join (values
    (4123011,50), (4123021,50), (4123031,50), (4123041,50),
    (4123012,100), (4123022,100), (4123032,100), (4123042,100),
    (4123013,150), (4123023,150), (4123033,150), (4123043,150)
  ) c(quest_id,points)
  where p.id='chaos-drake-black-dragon' and p.original_content_id=412301
)
select distinct r.pack_id, r.revision, r.quest_id, r.difficulty, r.points
from configured r
join saomd.ios_content_packs p on (p.id,p.revision)=(r.pack_id,r.revision)
join saomd.quests q on q.id=r.quest_id and q.source_name='quest'
join saomd.master_records e on e.source_name='event' and e.collection='items'
  and e.record_key=p.original_content_id::text and e.payload->>'id'=e.record_key
join saomd.master_records groups on groups.source_name='event_quest_2' and groups.collection='items'
  and groups.record_key=e.record_key and groups.payload->>'id'=groups.record_key
join saomd.master_records levels on levels.source_name='quest_level' and levels.collection='items'
  and levels.record_key=r.quest_id::text and levels.payload->>'quest_id'=levels.record_key
where p.kind='event' and p.source_sha256='99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873'
  and e.payload->>'type' in ('3','8') and e.payload->>'is_ranking'='0'
  and e.payload->>'store_label'='EP Market'
  and groups.payload->'quests' @> jsonb_build_array(jsonb_build_object('quest_id',r.quest_id,'event_id',p.original_content_id))
  and levels.payload->'levels' @> jsonb_build_array(jsonb_build_object('quest_id',r.quest_id,'difficulty',r.difficulty))
  and exists (select 1 from saomd.asset_sources s where s.name='event' and s.source_sha256=p.source_sha256)
  and exists (select 1 from saomd.asset_sources s where s.name='event_quest_2'
    and s.source_sha256='8dd51db8cc2c222992e270eb32485b1737a9623200e3cd6b3b4d17860c4b45c4')
  and exists (select 1 from saomd.asset_sources s where s.name='quest'
    and s.source_sha256='c308f44c2e126305e6ad7017be00ab0f0888a63a6a0f90fbb405503ce2349e6b')
  and exists (select 1 from saomd.asset_sources s where s.name='quest_level'
    and s.source_sha256='a7753d5314997ad4e50b5e1bd8b439c3b840f8ef5d93707e9acdb148bbc685bc');

revoke all on saomd.verified_event_ep_exchange_quest_rates from public, anon, authenticated, service_role;

-- Reserve a persistent native ID for each configured offer, outside the item shop IDs.
alter table saomd.ranking_ep_exchange_offers
  add column native_offer_id integer generated always as identity
    (start with 1500000000 maxvalue 2147483647),
  add constraint ranking_ep_exchange_offers_native_offer_id_key unique (native_offer_id);

create index master_records_single_item_reward_lookup_idx
on saomd.master_records ((payload->'contents'->0->>'reward_id'), (payload->'contents'->0->>'amount'))
where source_name='reward_content' and collection='items'
  and jsonb_typeof(payload->'contents')='array' and payload->'contents'->1 is null
  and payload->'contents'->0->>'reward_type'='1';

-- Native market rewards use item gifts. Reject rows with no matching pinned item.
create view saomd.verified_event_ep_exchange_offers with (security_invoker=true) as
select o.pack_id, o.revision, o.offer_id, o.native_offer_id, reward.native_reward_group_id
from saomd.ranking_ep_exchange_offers o
left join lateral (
  select min(g.record_key::bigint) as native_reward_group_id
  from saomd.master_records c
  join saomd.master_records g on g.source_name='reward_group' and g.collection='items'
    and g.record_key=c.payload->>'group_id' and g.payload->>'id'=g.record_key
  where c.source_name='reward_content' and c.collection='items'
    and jsonb_typeof(c.payload->'contents')='array' and c.payload->'contents'->1 is null
    and c.payload->'contents'->0->>'reward_type'='1'
    and c.payload->'contents'->0->>'reward_id'=o.item_id::text
    and c.payload->'contents'->0->>'amount'=o.amount::text
    and g.record_key::bigint between 1 and 2147483647
    and exists (select 1 from saomd.asset_sources s where s.name='reward_content'
      and s.source_sha256='16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf')
    and exists (select 1 from saomd.asset_sources s where s.name='reward_group'
      and s.source_sha256='b47ca49b36457395adf889dae136ee5b6d63a47601e9cc55a753ecc04e3b2c50')
) reward on true
where o.enabled and exists (
  select 1 from saomd.master_records i
  join saomd.asset_sources s on s.name=i.source_name
  where i.source_name='item' and i.collection='items'
    and i.payload->>'master_item_id'=o.item_id::text
    and s.source_sha256='8f6bdcdf0a1862e0348ab60dbbe2280853523b29803a6b2429a1ccf970a395e9'
);

revoke all on saomd.verified_event_ep_exchange_offers from public, anon, authenticated, service_role;
