-- Two original Partner Trial events precede the scheduled One Lap Behind rerun.
-- Each has eight intact archived quests and both original artwork assets.
-- The original EP offers are absent. Use the same six basic shard offers and
-- difficulty-based EP rates already used by the sibling Partner Trial events.
-- Before running, publish the two verified banner bytes at the existing
-- rotation/event-art/<sha256>/<filename> CDN paths.
begin;
set local lock_timeout = '5s';
set local statement_timeout = '20s';

create temporary table partner_trial_events on commit drop as
select * from (values
  ('event-470101-20261206', 470101, 'Breakthrough in Sand', 4701001,
   '2026-12-06T00:00:00Z'::timestamptz, '2026-12-13T00:00:00Z'::timestamptz,
   'en/images/event/4701/4701_banner.png',
   'cdf0686126c5d4d40393a921413ea2589cee3c2670cc9d9540654c6251682ebc', 68384,
   'en/images/event/4701/4701_top.png',
   '1de1f5ae8e30352499f3cf5e31de9c53234278f58bc2735307e3ed7e90b3049b', 121178),
  ('event-470201-20261213', 470201, 'The Archenemy', 4702001,
   '2026-12-13T00:00:00Z'::timestamptz, '2026-12-20T00:00:00Z'::timestamptz,
   'en/images/event/4702/4702_banner.png',
   '6c656a9d063f419cfcb3f4849b9df88226d48cdb2778974d592cb560eaa2dc12', 69392,
   'en/images/event/4702/4702_top.png',
   '3bc077abdc6522c0a0c8604f127537002a5c8c4e615545aae3e392ee07a92e8e', 123909)
) as seed(id,event_id,title,first_quest,starts_at,ends_at,banner,banner_sha,banner_bytes,header,header_sha,header_bytes);

create temporary table partner_trial_battles on commit drop as
select e.id, e.event_id, e.first_quest+b.quest_offset as quest_id, 1::smallint as difficulty, b.enemy_level,b.points
from partner_trial_events e
cross join (values (0,50,75),(1,50,75),(2,80,100),(3,80,100),
                  (4,100,150),(5,100,150),(6,120,175),(7,120,175)) b(quest_offset,enemy_level,points);

create temporary table partner_trial_art on commit drop as
select e.id, a.path, a.sha256, a.byte_size
from partner_trial_events e
cross join lateral (values
  (e.banner, e.banner_sha, e.banner_bytes),
  (e.header, e.header_sha, e.header_bytes),
  ('en/images/common/event_point.png', 'b30680bffc5d8e61bf9a080d85f950215e0c7e3a5714202540715208ff43b0c4', 10149)
) a(path,sha256,byte_size);

create temporary table partner_trial_offers on commit drop as
select * from (values
  ('item-1001-10','HP Shard',1001,10,100,10110),
  ('item-1002-10','MP Shard',1002,10,100,10210),
  ('item-1003-10','Attack Shard',1003,10,100,10310),
  ('item-1004-10','Defense Shard',1004,10,100,10410),
  ('item-1005-10','Critical Shard',1005,10,100,10510),
  ('item-1006-10','Skill Shard',1006,10,100,10610)
) as seed(offer_id,label,item_id,amount,cost_ep,native_reward_group_id);

do $verify$
begin
  if (select count(*) from saomd.asset_sources a
    where (a.name,a.source_sha256) in (
      ('event','99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873'),
      ('event_quest_2','8dd51db8cc2c222992e270eb32485b1737a9623200e3cd6b3b4d17860c4b45c4'),
      ('quest','c308f44c2e126305e6ad7017be00ab0f0888a63a6a0f90fbb405503ce2349e6b'),
      ('quest_level','a7753d5314997ad4e50b5e1bd8b439c3b840f8ef5d93707e9acdb148bbc685bc')
    ))<>4 then raise exception 'Partner Trial master files failed verification'; end if;

  if (select count(*) from partner_trial_events e
    join saomd.master_records m on m.source_name='event' and m.collection='items' and m.record_key=e.event_id::text
    where m.payload @> jsonb_build_object('id',e.event_id,'name',e.title,'is_ranking',0,'type',8,
      'store_label','EP Market','event_item_image','images/common/event_point.png',
      'banner_image',substring(e.banner from 4),'top_image',substring(e.header from 4)))<>2
  then raise exception 'Partner Trial event or artwork identity changed'; end if;

  if (select count(*) from partner_trial_battles b
    join saomd.master_records m on m.source_name='event_quest_2' and m.collection='items' and m.record_key=b.event_id::text
    join saomd.master_records q on q.source_name='quest' and q.collection='items' and q.record_key=b.quest_id::text
    join saomd.master_records l on l.source_name='quest_level' and l.collection='items' and l.record_key=q.record_key
    where jsonb_array_length(m.payload->'quests')=8
      and m.payload->'quests' @> jsonb_build_array(jsonb_build_object('event_id',b.event_id,'quest_id',b.quest_id))
      and lower(q.payload->>'type')='quest'
      and jsonb_array_length(l.payload->'levels')=1
      and l.payload->'levels' @> jsonb_build_array(
        jsonb_build_object('quest_id',b.quest_id,'difficulty',b.difficulty,'enemy_level',b.enemy_level)))<>16
  then raise exception 'Partner Trial battles or difficulty pins changed'; end if;

  if exists (select 1 from partner_trial_events e
    join saomd.ios_content_packs p on p.kind in ('event','ranking') and p.id<>e.id
      and p.enabled and p.status='published'
      and tstzrange(e.starts_at,e.ends_at,'[)') && tstzrange(p.starts_at,p.ends_at,'[)')
      and p.revision=(select max(revision) from saomd.ios_content_packs where id=p.id)
    where p.original_content_id=e.event_id or exists (
      select 1 from partner_trial_battles b
      join saomd.master_records m on m.source_name='event_quest_2' and m.collection='items'
        and m.record_key=p.original_content_id::text
      where b.id=e.id and m.payload->'quests' @> jsonb_build_array(jsonb_build_object('quest_id',b.quest_id))
    )) then raise exception 'Partner Trial times overlap a scheduled copy or another event sharing those quests'; end if;
end;
$verify$;

insert into saomd.event_rotation_art(logical_path,sha256,byte_size)
select banner,banner_sha,banner_bytes from partner_trial_events
on conflict (logical_path,sha256) do nothing;

insert into saomd.ios_content_packs(id,revision,kind,original_content_id,source_sha256,
  min_client_build,max_client_build,status,enabled,starts_at,ends_at,dependencies_verified)
select id,1,'event',event_id,'99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873',
  61102,2147483647,'published',true,starts_at,ends_at,true
from partner_trial_events
on conflict (id,revision) do nothing;

insert into saomd.ios_content_pack_files(pack_id,revision,logical_path,byte_size,sha256)
select id,1,path,byte_size,sha256 from partner_trial_art
on conflict (pack_id,revision,logical_path) do nothing;

insert into saomd.event_ep_exchange_quest_rates(pack_id,revision,quest_id,difficulty,points)
select id,1,quest_id,difficulty,points from partner_trial_battles
on conflict (pack_id,revision,quest_id,difficulty) do nothing;

insert into saomd.ranking_ep_exchange_offers(pack_id,revision,offer_id,label,item_id,amount,cost_ep,enabled)
select e.id,1,o.offer_id,o.label,o.item_id,o.amount,o.cost_ep,true
from partner_trial_events e cross join partner_trial_offers o
where not exists (select 1 from saomd.ranking_ep_exchange_offers v
  where (v.pack_id,v.revision,v.offer_id)=(e.id,1,o.offer_id))
on conflict (pack_id,revision,offer_id) do nothing;

do $verify$
begin
  if (select count(*) from partner_trial_events e join saomd.ios_content_packs p
    on (p.id,p.revision,p.original_content_id)=(e.id,1,e.event_id)
    where p.kind='event' and p.enabled and p.status='published' and p.dependencies_verified
      and (p.starts_at,p.ends_at,p.min_client_build,p.max_client_build)=(e.starts_at,e.ends_at,61102,2147483647)
      and p.source_sha256='99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873'
      and not exists (select 1 from saomd.ios_content_packs newer where newer.id=p.id and newer.revision>p.revision))<>2
  then raise exception 'Existing Partner Trial schedules conflict with this release'; end if;

  if (select count(*) from partner_trial_art a join saomd.ios_content_pack_files f
    on (f.pack_id,f.revision,f.logical_path,f.byte_size,f.sha256)=(a.id,1,a.path,a.byte_size,a.sha256))<>6
    or (select count(*) from partner_trial_events e join saomd.event_rotation_art a
      on (a.logical_path,a.sha256,a.byte_size)=(e.banner,e.banner_sha,e.banner_bytes))<>2
  then raise exception 'Existing Partner Trial artwork conflicts with this release'; end if;

  if (select count(*) from partner_trial_battles b join saomd.verified_event_ep_exchange_quest_rates r
    on (r.pack_id,r.revision,r.quest_id,r.difficulty,r.points)=(b.id,1,b.quest_id,b.difficulty,b.points))<>16
  then raise exception 'Partner Trial EP rates failed native verification'; end if;

  if (select count(*) from partner_trial_events e
    cross join partner_trial_offers o
    join saomd.ranking_ep_exchange_offers public_offer
      on (public_offer.pack_id,public_offer.revision,public_offer.offer_id)=(e.id,1,o.offer_id)
      and (public_offer.item_id,public_offer.amount,public_offer.cost_ep,public_offer.label)=(o.item_id,o.amount,o.cost_ep,o.label)
    join saomd.verified_event_ep_exchange_offers native_offer
      on (native_offer.pack_id,native_offer.revision,native_offer.offer_id,native_offer.native_reward_group_id)=
        (public_offer.pack_id,public_offer.revision,public_offer.offer_id,o.native_reward_group_id))<>12
  then raise exception 'Partner Trial offers failed native reward verification'; end if;
end;
$verify$;

commit;
