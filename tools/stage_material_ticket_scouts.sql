-- Schedule original Basic / Plus tickets alongside published events that originally award them.
-- Their Gift Box redemption requires iOS build 61105 or newer.
begin;

create temporary table material_ticket_seed (
  currency integer primary key,
  poster_path text not null,
  byte_size bigint not null,
  sha256 text not null
) on commit drop;

insert into material_ticket_seed values
  (60032, 'event/130014_event_top.png', 278537, '91103a3b220d3b4766fcf4c1949f554479aa1998cc7d48a25b79a437daa06e47'),
  (60192, 'event/130082_event_top.png', 271007, '9179752f4461067ddfdf87af9cf35302f2976c27875b045737bac3f86f15dc16'),
  (60031, 'event/130011_event_top.png', 276192, '73e038ec3a6d477aec3978a83d22ede7429208e108d934b05733d74a1d634462'),
  (60041, 'event/130021_event_top.png', 275368, '295cad925ac22ecca31b92ea2925863886175671288a44977dc066c7e394a688'),
  (60042, 'event/130022_event_top.png', 268854, '959f58bd229e58235369b9b2475856ec7f39cedf859f58309ea4ed06c04f5442'),
  (60051, 'event/130031_event_top.png', 276882, '60b8d2a1828b0ab8aaffe4aa1c3eadf5f0f1917dc49ef709f8af42b7bb191422'),
  (60052, 'event/130032_event_top.png', 266613, '84e02480b11ac226fa84f7aa32847a03cac7f09986dada21dabfc9a64a283fce'),
  (60061, 'event/130041_event_top.png', 267268, '256cc15e22c803d9bc5b249185a19b6e1402ca608340693ca8cef55fdbc16182'),
  (60062, 'event/130042_event_top.png', 258583, '81bdc8503091202588d57b1d64a500caac3c5c3df935fe157e9f28fa65a8d3c2'),
  (60101, 'event/130051_event_top.png', 292772, 'c293225dbfc3301e77cdc3e02a67f9a5f2286b4609c885a262988509ee1bf337'),
  (60102, 'event/130052_event_top.png', 287395, '6d9a7e23c1230b0d76a596459ee5bef0b0a11bf6e289830836796f51f18e3d26'),
  (60141, 'event/130061_event_top.png', 278043, 'cab1023f210082338e04cdbe5d67414eb3b864af0abcea6c116b749b51f1b0bf'),
  (60142, 'event/130062_event_top.png', 267160, '19561033b71ae54738972a635d2eb03a0e0055f5495f9a6f3317e2ebfe0a933c'),
  (60181, 'event/130071_event_top.png', 285290, '1352781f0856a44a400fede77dc760ba2535dca05b1c684d13fc4c0fbbfaa902'),
  (60182, 'event/130072_event_top.png', 273728, 'b2e80ea1fa7de3e8d7c5bb2ef3af397df44724584da7081932b99aac4004f798'),
  (60201, 'event/130091_event_top.png', 289964, 'b47ba1c80aff4a0721036374568a730d857bd1960646569399af74f983cb416c'),
  (60202, 'event/130092_event_top.png', 277729, '058d5d45158e71586aef7ee04099a3f8472f780e603882cccdbc7292b0537793'),
  (60601, 'event/130101_event_top.png', 291759, '48761e433ed4b357ae43d07a910681af56f0971844dc7999e2e8d500f367e8b9'),
  (60602, 'event/130102_event_top.png', 278547, 'c4046d8ab836f3f03f92a992c3a92ebaa4a565c75fa7f6227a40d6776bcccdc5'),
  (60901, 'event/130111_event_top.png', 289038, '02a71a9e1d0b5be692a355cacee894a4b6d7fefa2cd9e1cdeadb3c4ab14434ce'),
  (60902, 'event/130112_event_top.png', 278031, '7836ea006147eb7d2132a89d2851f7b81e667ba04c2cec02743741f17b436c5a'),
  (61301, 'event/130121_event_top.png', 292494, '6e9d42e74e1d6b0f3100f887a7dae55c608f5b914d86115a734af01bfd149dfd'),
  (61302, 'event/130122_event_top.png', 274763, '6d2b9620e54b1f04649f09bc44c8d71a4e7ca0b60fe5e004158254a52f99ca71'),
  (61401, 'event/130131_event_top.png', 290984, '6b916160a374299c81e4b4833b79c5b62d3848a9b28ca348b519c7226c4996ba'),
  (61402, 'event/130132_event_top.png', 277040, 'be9cc0963cd404567b2376a9b4b3f20cea38102e91bfbd80d271b85ef07f9f9a'),
  (61801, 'event/130141_event_top.png', 293853, '866f103870fffe611fd91aa1607f44e2cd49cec0ceb367016e5aea1901941be1'),
  (61802, 'event/130142_event_top.png', 276996, 'e0e1f7fb259672ca1e019eaed0005578579eeb9cefcdb499e6ae80bb1ec73d04'),
  (62201, 'event/130151_event_top.png', 291833, '60b1ca7576f233ddea74967c5e5a9280082f4bd0c6d50f3a3f5e079ad1f9b5b3'),
  (62202, 'event/130152_event_top.png', 275288, '35cc60b0641bcd66c310824c357791c67262262a129dc2a9b9d504bb732177b4'),
  (68003, 'event/130161_event_top.png', 292158, 'be58506c9aed77958993004d1438a8443318020e5a343d001375a289e580fa7f'),
  (68004, 'event/130162_event_top.png', 276404, 'f6d32186c3ecd0962757670ab88f7f02c8fcd2e031f3551251a81dfcfc6207a2');

create temporary table material_ticket_event_seed on commit drop as
with original_event_rewards as (
  select m.record_key::integer as event_id, award->>'reward_group_id' as group_id
  from saomd.master_records m join saomd.asset_sources a on a.name=m.source_name
  cross join lateral jsonb_array_elements(coalesce(m.payload->'points',m.payload->'rewards')) award
  where m.record_key ~ '^[0-9]+$' and m.collection='items'
    and ((m.source_name='event_point_reward' and a.source_sha256='fce6fcbacdb97fe9c8a1f6145d4e4bf86e68130647197fcdd02144e854179d34')
     or (m.source_name='event_ranking_reward' and a.source_sha256='192ceee623558699d5e64450cf87eb2338657b25c2f556dec96e665d9abe53ed'))
), original_awards as (
  select distinct e.event_id,s.currency
  from original_event_rewards e join saomd.master_records m on m.payload->>'group_id'=e.group_id
  join saomd.asset_sources a on a.name=m.source_name
  cross join lateral jsonb_array_elements(m.payload->'contents') reward
  join material_ticket_seed s on reward->>'reward_id'=s.currency::text
  where m.source_name='reward_content' and m.collection='items' and reward->>'reward_type'='1'
    and a.source_sha256='16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf'
)
select p.id as event_pack,p.revision,p.original_content_id as event_id,
  p.starts_at,p.ends_at,greatest(p.min_client_build,61105) as min_client_build,p.max_client_build,
  array_agg(o.currency order by o.currency) as currencies
from original_awards o
join saomd.ios_content_packs p on p.original_content_id=o.event_id
join saomd.master_records m on m.source_name='event' and m.collection='items' and m.record_key=o.event_id::text
join saomd.asset_sources a on a.name=m.source_name and a.source_sha256='99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873'
where p.revision=(select max(n.revision) from saomd.ios_content_packs n where n.id=p.id)
  and ((p.kind='event' and p.source_sha256='99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873')
    or (p.kind='ranking' and p.source_sha256='fa368c850e43757d488e033c8ff93b5b4b86f27790f2660253c04ed63f5ce10b'))
  and p.status='published' and p.enabled and p.dependencies_verified and p.max_client_build>=61105
  and p.starts_at<p.ends_at and p.ends_at>statement_timestamp()
  and exists (select 1 from saomd.ios_content_pack_files f where (f.pack_id,f.revision)=(p.id,p.revision))
group by p.id,p.revision,p.original_content_id,p.starts_at,p.ends_at,p.min_client_build,p.max_client_build;

do $stage$
declare
  seed material_ticket_seed%rowtype;
  event_seed material_ticket_event_seed%rowtype;
  banner_id text;
  target_pack text;
  archive_sha constant text := 'fa368c850e43757d488e033c8ff93b5b4b86f27790f2660253c04ed63f5ce10b';
begin
  if exists (select 1 from material_ticket_event_seed group by event_id having count(*)<>1)
      or not exists (select 1 from material_ticket_event_seed) then
    raise exception 'Material Ticket Scout events are ambiguous or missing';
  end if;

  for seed in select * from material_ticket_seed order by currency loop
    if not exists (select 1 from saomd.scout_archive_urls a where (a.archive_path,a.byte_size,a.sha256)=
      (seed.poster_path,seed.byte_size,seed.sha256)) then
      raise exception 'Original Material Ticket Scout artwork not verified for %', seed.currency;
    end if;

    banner_id:='material-ticket-scout-'||seed.currency;
    insert into saomd.banners(id,name,cost,active,registered_live_draw_enabled,rules_note)
    select banner_id,m.payload->>'name'||' Scout',0,false,false,
      'Drawn from identified rewards in the original Basic or Plus Scout poster. Odds and quantities are reconstructed.'
    from saomd.master_records m join saomd.asset_sources a on a.name=m.source_name
    where m.source_name='item' and m.collection='items'
      and a.source_sha256='8f6bdcdf0a1862e0348ab60dbbe2280853523b29803a6b2429a1ccf970a395e9'
      and m.payload->>'master_item_id'=seed.currency::text and m.payload->>'item_type' in ('21','22')
    on conflict(id) do nothing;

    if not exists (select 1 from saomd.banners b where b.id=banner_id and not b.active and not b.registered_live_draw_enabled) then
      raise exception 'Material Ticket Scout currency or reserved receipt identity missing for %', seed.currency;
    end if;
  end loop;

  for event_seed in select * from material_ticket_event_seed order by event_id loop
    target_pack:='material-ticket-scout-event-'||event_seed.event_id;
    insert into saomd.ios_content_packs
      (id,revision,kind,original_content_id,source_sha256,min_client_build,max_client_build,
       status,enabled,starts_at,ends_at,dependencies_verified,dependencies)
    values(target_pack,1,'scout',event_seed.event_id,archive_sha,event_seed.min_client_build,event_seed.max_client_build,
      'published',true,event_seed.starts_at,event_seed.ends_at,true,array[event_seed.event_pack])
    on conflict(id,revision) do nothing;

    if not exists (
      select 1 from saomd.ios_content_packs p where (p.id,p.revision)=(target_pack,1)
        and p.kind='scout' and p.original_content_id=event_seed.event_id and p.source_sha256=archive_sha
        and p.min_client_build=event_seed.min_client_build and p.max_client_build=event_seed.max_client_build
        and p.starts_at=event_seed.starts_at and p.ends_at=event_seed.ends_at
        and p.status='published' and p.enabled and p.dependencies_verified and p.dependencies=array[event_seed.event_pack]
        and not exists (select 1 from saomd.ios_content_packs n where n.id=p.id and n.revision>p.revision)
    ) then raise exception 'Conflicting Material Ticket Scout schedule for %', event_seed.event_id;
    end if;

    insert into saomd.ios_content_pack_files (pack_id,revision,logical_path,byte_size,sha256)
    select target_pack,1,f.logical_path,f.byte_size,f.sha256
    from saomd.ios_content_pack_files f where (f.pack_id,f.revision)=(event_seed.event_pack,event_seed.revision)
    on conflict on constraint ios_content_pack_files_pkey do nothing;

    if exists (
      select 1 from saomd.ios_content_pack_files source
      where (source.pack_id,source.revision)=(event_seed.event_pack,event_seed.revision) and not exists (
        select 1 from saomd.ios_content_pack_files dest where (dest.pack_id,dest.revision)=(target_pack,1)
          and (dest.logical_path,dest.byte_size,dest.sha256)=(source.logical_path,source.byte_size,source.sha256)
      )
    ) then raise exception 'Conflicting Material Ticket Scout content for %', event_seed.event_id;
    end if;
  end loop;
end;
$stage$;

select event_id,event_pack,starts_at,ends_at,currencies
from material_ticket_event_seed order by starts_at,event_id;

commit;
