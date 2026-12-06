-- Restore the two native Scout routes using the verified archive posters.
-- January 2027 is the rerun schedule, not its original calendar.
begin;

create temporary table crystal_scout_reruns (
  pack_id text primary key, kind text not null, event_id integer not null,
  starts_at timestamptz not null, ends_at timestamptz not null,
  item_id integer not null, offer_id text not null, title text not null, cost integer not null,
  mode text not null, poster text not null, poster_sha text not null, poster_bytes integer not null,
  weapons bigint[] not null, quests integer[] not null, banner text not null,
  banner_sha text not null, banner_bytes integer not null
) on commit drop;

insert into crystal_scout_reruns values
 ('event-440401-20270104','event',440401,'2027-01-04 08:00:00+08','2027-01-18 08:00:00+08',
  30080,'area-clearing-weapon-crystal','Area Clearing Selection ★4 Weapon Scout',5,'weighted-random',
  'crystal/140931_crystal_top.png','fb5e50e7bea657b081eb9bcd4a974a2cc1673be638f9412899a153e3d2955b6d',231040,
  array[1101654,1300964,1200484,1101644,1101824,1700484],array[4404001,4404002,4404003,4404004],
  'en/images/event/4404/4404_banner.png','ae74bc1418056401fa3e724dcfbf27d4b119f8a7c30147104a26d3e76981a022',67181),
 ('beginners-support-dojo-20270106','scout',905001,'2027-01-06 23:00:00+08','2027-01-20 23:00:00+08',
  30085,'beginners-support-dojo-weapon-crystal','Beginners’ Support! Selectable ★4 Weapon Scout',10,'selectable',
  'selection_weapon/161021_selection_weapon_top.png','0f14b85b03cb3f303006eac0501035049a4296da7155346b7e403024c0de902d',229586,
  array[1101364,1101354,1300764,1200364],array[9050001,9050002,9050003,9050004,9050005,9050006,9050007,9050008,9050009,9050010],
  'en/images/event/9050/9050_banner.png','02845a8ca7a24e993db3d391da2b1bc3ede99f39f27b4e59c811fec1f57c5d9a',76446);

do $check$
declare
  event_hash constant text := '99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873';
  item_hash constant text := '8f6bdcdf0a1862e0348ab60dbbe2280853523b29803a6b2429a1ccf970a395e9';
  gear_hash constant text := '749cbd7d70ebc7ef56fe14c96f72568172d4b809cd09448dbe1a1dba066c7feb';
  reward_hash constant text := '16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf';
begin
  if exists (select 1 from crystal_scout_reruns w where
    not exists (
      select 1 from saomd.master_records m
      join saomd.asset_sources a on a.name=m.source_name and a.source_sha256=event_hash
      join saomd.master_records q on q.source_name='event_quest_2'
        and q.collection='items' and q.record_key=m.record_key
      where m.source_name='event' and m.collection='items' and m.record_key=w.event_id::text
        and 'en/'||(m.payload->>'banner_image')=w.banner
        and w.quests=(select array_agg((e->>'quest_id')::integer order by (e->>'quest_id')::integer)
          from jsonb_array_elements(q.payload->'quests') e)
    ) or not exists (
      select 1 from saomd.master_records m join saomd.asset_sources a on a.name=m.source_name
      where m.source_name='item' and m.collection='items' and a.source_sha256=item_hash
        and m.payload @> jsonb_build_object('master_item_id',w.item_id,'item_type',26)
    ) or not exists (
      select 1 from saomd.scout_archive_urls a
      where (a.archive_path,a.sha256,a.byte_size)=(w.poster,w.poster_sha,w.poster_bytes)
    ) or exists (
      select 1 from unnest(w.weapons) as gear(id) where not exists (
        select 1 from saomd.master_records m join saomd.asset_sources a on a.name=m.source_name
        where m.source_name='equipment' and m.collection='equipments' and a.source_sha256=gear_hash
          and m.record_key=gear.id::text and m.payload @> '{"category":1,"rarity":4}'::jsonb)
    ) or exists (
      select 1 from saomd.ios_content_packs p where p.id<>w.pack_id and p.enabled
        and p.kind=w.kind and p.status='published' and p.original_content_id=w.event_id
        and tstzrange(p.starts_at,p.ends_at,'[)') && tstzrange(w.starts_at,w.ends_at,'[)')
    ) or exists (
      select 1 from saomd.ios_content_packs p where p.id=w.pack_id
        and (p.revision,p.kind,p.original_content_id,p.source_sha256,p.min_client_build,p.status,
          p.starts_at,p.ends_at,p.enabled,p.dependencies_verified)
        is distinct from (1::bigint,w.kind,w.event_id::bigint,event_hash,61106,'published',
          w.starts_at,w.ends_at,true,true)
    )
  ) then raise exception 'An original event, banner or weapon could not be verified or the window overlaps'; end if;
  if exists (
    select 1 from (values (9011901,30080,5),(943505,30085,5),(944631,30085,2),(944731,30085,4))
      expected(group_id,item_id,quantity) where not exists (
      select 1 from saomd.master_records r join saomd.asset_sources a on a.name=r.source_name
      where r.source_name='reward_content' and r.collection='items' and a.source_sha256=reward_hash
        and r.payload->>'group_id'=expected.group_id::text
        and r.payload->'contents' @> jsonb_build_array(jsonb_build_object(
          'reward_type',1,'reward_id',expected.item_id,'amount',expected.quantity))
    )
  ) then raise exception 'An original crystal reward group could not be verified'; end if;
end;
$check$;

insert into saomd.event_rotation_art (logical_path,sha256,byte_size)
select banner,banner_sha,banner_bytes from crystal_scout_reruns
on conflict (logical_path,sha256) do nothing;

insert into saomd.ios_content_packs (id,revision,kind,original_content_id,source_sha256,min_client_build,
  max_client_build,status,enabled,starts_at,ends_at,dependencies_verified)
select pack_id,1,kind,event_id,'99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873',
  61106,2147483647,'published',true,starts_at,ends_at,true from crystal_scout_reruns
on conflict (id,revision) do nothing;

insert into saomd.ios_content_pack_files (pack_id,revision,logical_path,byte_size,sha256)
select pack_id,1,banner,banner_bytes,banner_sha from crystal_scout_reruns
union all
select pack_id,1,'en/images/lottery/'||poster,poster_bytes,poster_sha from crystal_scout_reruns
on conflict (pack_id,revision,logical_path) do nothing;

insert into saomd.event_weapon_crystal_offers (pack_id,revision,offer_id,title,item_id,cost,mode,enabled,poster_path,poster_sha256)
select pack_id,1,offer_id,title,item_id,cost,mode,true,poster,poster_sha from crystal_scout_reruns
on conflict (pack_id,revision,offer_id) do nothing;

insert into saomd.event_weapon_crystal_choices (pack_id,revision,offer_id,master_equipment_id,weight)
select w.pack_id,1,w.offer_id,gear.id,case when w.mode='selectable' then 0 else 1 end
from crystal_scout_reruns w cross join lateral unnest(w.weapons) as gear(id)
on conflict (pack_id,revision,offer_id,master_equipment_id) do nothing;

do $check$
begin
  if exists (select 1 from crystal_scout_reruns w where
     not exists (
       select 1 from saomd.event_weapon_crystal_offers o where (o.pack_id,o.revision,o.offer_id)=(w.pack_id,1,w.offer_id)
         and (o.item_id,o.cost,o.mode,o.poster_path,o.poster_sha256,o.enabled)
           =(w.item_id,w.cost,w.mode,w.poster,w.poster_sha,true)
     ) or (select array_agg(c.master_equipment_id order by c.master_equipment_id)
       from saomd.event_weapon_crystal_choices c where (c.pack_id,c.revision,c.offer_id)=(w.pack_id,1,w.offer_id)
     ) is distinct from (select array_agg(g.id order by g.id) from unnest(w.weapons) as g(id))
     or exists (
       select 1 from saomd.event_weapon_crystal_choices c where (c.pack_id,c.revision,c.offer_id)=(w.pack_id,1,w.offer_id)
         and c.weight<>case when w.mode='selectable' then 0 else 1 end
     ) or not exists (
       select 1 from saomd.ios_content_pack_files f where (f.pack_id,f.revision,f.logical_path,f.sha256,f.byte_size)
         =(w.pack_id,1,w.banner,w.banner_sha,w.banner_bytes)
     ) or not exists (
       select 1 from saomd.ios_content_pack_files f where (f.pack_id,f.revision,f.logical_path,f.sha256,f.byte_size)
         =(w.pack_id,1,'en/images/lottery/'||w.poster,w.poster_sha,w.poster_bytes)
     )
  ) then raise exception 'An existing Scout catalog differs from the restoration'; end if;
end;
$check$;

set constraints all immediate;
select event_id,item_id,mode,cost,cardinality(weapons) as weapons,starts_at at time zone 'Asia/Singapore' as opens_sgt,
  ends_at at time zone 'Asia/Singapore' as closes_sgt from crystal_scout_reruns order by starts_at;
commit;
