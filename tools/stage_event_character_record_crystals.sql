-- Reopen the verified Character Record Crystal pools during their original reward
-- campaigns. Companion packs supply the actual Revive dates and build range.
begin;

create temporary table restored_character_crystal_posters(
  currency integer primary key,
  poster text not null,
  sha256 text not null,
  byte_size integer not null
) on commit drop;

insert into restored_character_crystal_posters values
 (30094, 'crystal/141141_crystal_top.png', '9ca2826e228b5bc0c2d0a0ba7f0891c40db58f63100f17904df3c24a14dc46d8', 270235),
 (30122, 'crystal/141541_crystal_top.png', '649b6c7066bb460b1634b29d9ef0bb3bf05065dcdae328a6845117b2b7044363', 277320),
 (30124, 'selection_scout/151561_selection_scout_top.png', 'd17da7cc0f09b93d70961b915fcd131cbc4b45e2b84aee12ff4b1d4e28569f93', 270179);

create temporary table restored_character_crystal_windows(
  currency integer not null,
  event_id integer primary key,
  scout_pack text not null unique,
  companion_pack text not null unique,
  banner text not null,
  sha256 text not null,
  byte_size integer not null
) on commit drop;

insert into restored_character_crystal_windows values
 (30094,417901,'event-character-record-crystal-scout-417901','ranking-417901-20270509',
  'en/images/event/4179/4179_banner.png','c1f8b534fe12085975bc1b6d8961006b90052f725d69bf118799d6482278d060',94511),
 (30122,423501,'july-2021-character-crystal-scout-423501','event-423501-20261207',
  'en/images/event/4235/4235_banner.png','d408c3b6f0e1bee2a51f5b366d903bb425546a1eb584d5a6a5c5ab4c2eb32ae3',77922),
 (30122,423601,'july-2021-character-crystal-scout-423601','event-423601-20261214',
  'en/images/event/4236/4236_banner.png','086b20e9c2c497a1c9774fc69a012c62ef564ad712fa9bb51e307f74ff2cb0d5',69025),
 (30124,423801,'august-2021-character-crystal-scout-423801','ranking-423801-20270106',
  'en/images/event/4238/4238_banner.png','ab2db8e51f3e25405eb97df37df28972d4a67f405529aa3d5aab16802995c1d1',80011),
 (30124,423901,'august-2021-character-crystal-scout-423901','event-423901-20261217',
  'en/images/event/4239/4239_banner.png','af0be9bd763e41709cf97139cbd2a2860a3bf5107841bdcd38fc7ffb21d3ef13',81333);

-- Keep exact roster IDs and ordering aligned with crystal_scout_rules.mjs.
create temporary table restored_character_crystal_rosters(
  currency integer primary key,
  pictured bigint[] not null
) on commit drop;

insert into restored_character_crystal_rosters values
 (30094,array[66027,66025,26039,86014,186012,26037,66022,16021,36008,106007,146009]::bigint[]),
 (30122,array[86028,146029,186026,46020,186025,46019,86027,36016,216003,106014]::bigint[]),
 (30124,array[86028,146029,186026,46020,186025,46019,86027,36016,216003,106014]::bigint[]);

do $guard$
declare
  event_hash constant text := '99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873';
  rank_hash constant text := 'fa368c850e43757d488e033c8ff93b5b4b86f27790f2660253c04ed63f5ce10b';
  seed restored_character_crystal_windows%rowtype;
  companion saomd.ios_content_packs%rowtype;
  min_build integer;
begin
  if (select count(*) from saomd.asset_sources
      where (name,source_sha256) in (
        ('event',event_hash),('event_quest_score',rank_hash),
        ('item','8f6bdcdf0a1862e0348ab60dbbe2280853523b29803a6b2429a1ccf970a395e9'),
        ('character','9c943292b9e838e2824a8223e86486563cf320d61ba06d348c815d09cafcbbcf'),
        ('reward_content','16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf')
      ))<>5 then raise exception 'Character Record Crystal masters failed verification'; end if;

  if exists (
    select 1 from restored_character_crystal_posters p
    left join restored_character_crystal_rosters r using(currency)
    where r.currency is null or cardinality(r.pictured) not between 1 and 24
      or not exists (
        select 1 from saomd.scout_archive_urls a
        where (a.archive_path,a.sha256,a.byte_size)=(p.poster,p.sha256,p.byte_size)
      )
      or not exists (
        select 1 from saomd.master_records m where m.source_name='item' and m.collection='items'
          and m.payload->>'master_item_id'=p.currency::text and m.payload->>'item_type'='26'
      )
      or exists (
        select 1 from unnest(r.pictured) u(id)
        where not exists (
          select 1 from saomd.characters c join saomd.master_records m
            on m.source_name='character' and m.collection='items' and m.record_key=c.id::text
          where c.id=u.id and c.rarity=6 and c.attribute between 1 and 7
            and m.payload->>'rarity'='6' and coalesce(m.payload->>'sprite_image','')<>''
            and jsonb_array_length(m.payload->'animations')>0
        )
      )
  ) then raise exception 'Character Record Crystal portrait or playable roster failed verification'; end if;

  for seed in select * from restored_character_crystal_windows order by event_id loop
    select p.* into strict companion from saomd.ios_content_packs p
    join saomd.master_records e on e.source_name='event' and e.collection='items'
      and e.record_key=p.original_content_id::text and 'en/'||(e.payload->>'banner_image')=seed.banner
    join saomd.ios_content_pack_files f on (f.pack_id,f.revision)=(p.id,p.revision)
      and (f.logical_path,f.sha256,f.byte_size)=(seed.banner,seed.sha256,seed.byte_size)
    join saomd.event_rotation_art a on (a.logical_path,a.sha256,a.byte_size)=(f.logical_path,f.sha256,f.byte_size)
    where p.id=seed.companion_pack and p.original_content_id=seed.event_id
      and p.revision=(select max(newer.revision) from saomd.ios_content_packs newer where newer.id=p.id)
      and p.status='published' and p.enabled and p.dependencies_verified and p.ends_at>statement_timestamp()
      and (p.kind='event' and p.source_sha256=event_hash or p.kind='ranking' and p.source_sha256=rank_hash)
    for share of p;

    if not exists (
      with direct_reward_groups as (
        select r->>'reward_group_id' as id
        from saomd.master_records m cross join lateral jsonb_array_elements(coalesce(m.payload->'points',m.payload->'rewards')) r
        where m.source_name in ('event_point_reward','event_ranking_reward') and m.collection='items' and m.record_key=seed.event_id::text
        union all
        select r->>'reward_group_id'
        from saomd.master_records m cross join lateral jsonb_array_elements(m.payload->'rewards') track
        cross join lateral jsonb_array_elements(track->'scores') r
        where m.source_name='event_score_reward' and m.collection='items' and m.record_key=seed.event_id::text
      )
      select 1 from direct_reward_groups g
      join saomd.master_records m on m.source_name='reward_content' and m.collection='items'
        and m.payload->>'group_id'=g.id
      cross join lateral jsonb_array_elements(m.payload->'contents') reward
      where (reward->>'reward_type',reward->>'reward_id',reward->>'amount')=('1',seed.currency::text,'10')
    ) then raise exception 'Character Record Crystal % has no original reward in %', seed.currency,seed.event_id; end if;

    min_build := greatest(61104,companion.min_client_build);
    if min_build>companion.max_client_build then
      raise exception 'No compatible client builds for %',seed.scout_pack;
    end if;

    insert into saomd.ios_content_packs
      (id,revision,kind,original_content_id,source_sha256,min_client_build,max_client_build,
       status,enabled,starts_at,ends_at,dependencies_verified,dependencies)
    values (seed.scout_pack,1,'scout',seed.event_id,companion.source_sha256,min_build,companion.max_client_build,
       'published',true,companion.starts_at,companion.ends_at,true,array[companion.id])
    on conflict(id,revision) do nothing;

    if not exists (
      select 1 from saomd.ios_content_packs p
      where p.id=seed.scout_pack and p.revision=1 and p.kind='scout' and p.original_content_id=seed.event_id
        and p.source_sha256=companion.source_sha256 and p.status='published' and p.enabled and p.dependencies_verified
        and p.dependencies=array[companion.id]
        and (p.starts_at,p.ends_at,p.min_client_build,p.max_client_build)=
          (companion.starts_at,companion.ends_at,min_build,companion.max_client_build)
        and not exists (select 1 from saomd.ios_content_packs newer where newer.id=p.id and newer.revision>p.revision)
    ) then raise exception 'An incompatible Scout schedule already exists for %',seed.scout_pack; end if;

    insert into saomd.ios_content_pack_files (pack_id,revision,logical_path,byte_size,sha256)
    values (seed.scout_pack,1,seed.banner,seed.byte_size,seed.sha256)
    on conflict(pack_id,revision,logical_path) do nothing;
    if not exists (select 1 from saomd.ios_content_pack_files f where
      (f.pack_id,f.revision,f.logical_path,f.sha256,f.byte_size)=
      (seed.scout_pack,1,seed.banner,seed.sha256,seed.byte_size))
    then raise exception 'Incompatible artwork already exists for %',seed.scout_pack; end if;
  end loop;
end;
$guard$;

-- Reserve the same server-owned receipt identities used in the normal item Scout
-- flow. Selectable offers use one idempotent receipt identity per named unit.
with reserved as (
  select 'reconstructed-item-scout-'||currency as id,
    case currency when 30094 then 'Event ★6 Character Record Crystal Scout'
      else 'July 2021 ★6 Character Record Crystal Scout' end as name,
    'Featured poster pool. Equal weights and the 10-crystal cost are reconstructed.' as note
  from restored_character_crystal_rosters where currency<>30124
  union all
  select case when u.slot=1 then 'reconstructed-item-scout-30124'
      else 'archived-item-scout-30124-character-'||u.character_id end,
    'August 2021 Selectable ★6 Record Crystal · '||c.name,
    'Select this guaranteed pictured character. The 10-crystal cost is reconstructed.'
  from restored_character_crystal_rosters r
  cross join lateral unnest(r.pictured) with ordinality u(character_id,slot)
  join saomd.characters c on c.id=u.character_id
  where r.currency=30124
)
insert into saomd.banners (id,name,cost,active,registered_live_draw_enabled,rules_note)
select id,name,0,false,false,note from reserved on conflict(id) do nothing;

do $guard$
begin
  if exists (
    select 1 from restored_character_crystal_rosters r
    cross join lateral unnest(r.pictured) with ordinality u(character_id,slot)
    where (r.currency=30124 or u.slot=1)
      and not exists (
        select 1 from saomd.banners b
        where b.id=case when u.slot=1 then 'reconstructed-item-scout-'||r.currency
          else 'archived-item-scout-30124-character-'||u.character_id end
          and not b.active and not b.registered_live_draw_enabled
      )
  ) then raise exception 'Incompatible reserved receipt identity for Character Record Crystal'; end if;
end;
$guard$;

set constraints all immediate;
select w.currency,p.id,p.original_content_id,p.min_client_build,
 p.starts_at at time zone 'Asia/Singapore' starts_sgt,p.ends_at at time zone 'Asia/Singapore' ends_sgt
from restored_character_crystal_windows w join saomd.ios_content_packs p on (p.id,p.revision)=(w.scout_pack,1)
order by p.starts_at;
commit;
