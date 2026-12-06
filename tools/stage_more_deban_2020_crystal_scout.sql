-- The 2020 crystal came from the 20 original April missions attached to 905601.
begin;
do $guard$
declare
  companion saomd.ios_content_packs%rowtype;
  event_hash constant text := '99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873';
  scout_pack constant text := 'more-deban-2020-character-crystal-scout-905601';
  banner_path constant text := 'en/images/event/9030/9030_banner.png';
  banner_hash constant text := '7c12fbae56212ed30aee05e2f35524f0193f97bd43422161b3caa00490e2a486';
  banner_bytes constant integer := 87615;
begin
  if (select count(*) from saomd.asset_sources where (name,source_sha256) in (
      ('event',event_hash),('mission','0b9757215e94723f1fcec980bccee5dc4ee5b913f3e27b7a4305f6e93802281a'),
      ('item','8f6bdcdf0a1862e0348ab60dbbe2280853523b29803a6b2429a1ccf970a395e9'),
      ('character','9c943292b9e838e2824a8223e86486563cf320d61ba06d348c815d09cafcbbcf'),
      ('reward_content','16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf')
    ))<>5 then raise exception 'The original MORE DEBAN sources failed verification'; end if;

  if not exists (select 1 from saomd.master_records m where m.source_name='item' and m.collection='items'
      and m.payload->>'master_item_id'='30090' and m.payload->>'item_type'='26'
      and m.payload->>'name'='MORE DEBAN Record Crystal 2020')
    or (select count(distinct m.payload->>'master_mission_id')
      from saomd.master_records m join saomd.master_records c on c.source_name='reward_content'
        and c.collection='items' and c.payload->>'group_id'=m.payload->>'reward_id'
      cross join lateral jsonb_array_elements(c.payload->'contents') reward
      where m.source_name='mission' and m.collection='missions' and m.payload->>'category'='6004'
        and m.payload->>'master_mission_id' between '905601' and '905620'
        and (reward->>'reward_type',reward->>'reward_id',reward->>'amount')=('1','30090','1')
    )<>20 then raise exception 'The 20 original MORE DEBAN 2020 crystal rewards were not verified'; end if;

  if (select count(*) from saomd.scout_archive_urls a where (a.archive_path,a.sha256,a.byte_size) in
      (('crystal/141111_crystal_top.png','83834f0b5c727295e6e3a0d8960d7cc4d258650c347101a3d0e79074bb2c18a0',265974),
       ('crystal/141121_crystal_top.png','d520d0d0f870d509042e8b3a0b2a4dbddcf24588a52559ed63ec615f1206c285',262815)))<>2
    or exists (
      select 1 from (values
        (106002,6),(226006,6),(106007,6),(106003,6),(104029,4),(105003,5),(105011,5),(24040,4),
        (126001,6),(26021,6),(86011,6),(86005,6),(84034,4),(85001,5),(25020,5),(84030,4)
      ) p(id,rarity)
      where not exists (
        select 1 from saomd.characters c join saomd.master_records m on m.source_name='character'
          and m.collection='items' and m.record_key=c.id::text
        where (c.id,c.rarity)=(p.id,p.rarity) and c.attribute between 1 and 7
          and m.payload->>'rarity'=p.rarity::text and nullif(m.payload->>'sprite_image','') is not null
          and jsonb_array_length(m.payload->'animations')>0
      )
    ) then raise exception 'The original MORE DEBAN 2020 posters or characters were not verified'; end if;

  select p.* into strict companion
  from saomd.ios_content_packs p
  join saomd.master_records e on e.source_name='event' and e.collection='items'
     and e.record_key=p.original_content_id::text and 'en/'||(e.payload->>'banner_image')=banner_path
  join saomd.ios_content_pack_files f on (f.pack_id,f.revision)=(p.id,p.revision)
     and (f.logical_path,f.sha256,f.byte_size)=(banner_path,banner_hash,banner_bytes)
  join saomd.event_rotation_art a on (a.logical_path,a.sha256,a.byte_size)=(f.logical_path,f.sha256,f.byte_size)
  where p.id='event-905601-20270825' and p.original_content_id=905601 and p.kind='event'
    and p.status='published' and p.enabled and p.dependencies_verified and p.ends_at>statement_timestamp()
    and p.source_sha256=event_hash and p.min_client_build<=61106 and p.max_client_build>=61106
    and p.revision=(select max(revision) from saomd.ios_content_packs where id=p.id)
  for share of p;

  insert into saomd.ios_content_packs
    (id,revision,kind,original_content_id,source_sha256,min_client_build,max_client_build,status,
     enabled,starts_at,ends_at,dependencies_verified,dependencies)
  values (scout_pack,1,'scout',905601,event_hash,61106,companion.max_client_build,'published',
     true,companion.starts_at,companion.ends_at,true,array[companion.id])
  on conflict (id,revision) do nothing;

  if not exists (select 1 from saomd.ios_content_packs p
      where (p.id,p.revision,p.kind,p.original_content_id,p.source_sha256,p.status,p.dependencies) =
        (scout_pack,1,'scout',905601,event_hash,'published',array[companion.id])
        and p.enabled and p.dependencies_verified and p.min_client_build=61106
        and (p.starts_at,p.ends_at,p.max_client_build)=(companion.starts_at,companion.ends_at,companion.max_client_build)
        and not exists(select 1 from saomd.ios_content_packs newer where newer.id=p.id and newer.revision>p.revision))
  then raise exception 'An incompatible MORE DEBAN 2020 item Scout schedule exists'; end if;

  insert into saomd.ios_content_pack_files (pack_id,revision,logical_path,byte_size,sha256)
  values (scout_pack,1,banner_path,banner_bytes,banner_hash)
  on conflict (pack_id,revision,logical_path) do nothing;
  if not exists (select 1 from saomd.ios_content_pack_files f
     where (f.pack_id,f.revision,f.logical_path,f.byte_size,f.sha256)=
        (scout_pack,1,banner_path,banner_bytes,banner_hash))
  then raise exception 'An incompatible MORE DEBAN 2020 event banner exists'; end if;

  insert into saomd.banners (id,name,cost,active,registered_live_draw_enabled,rules_note)
  values ('reconstructed-item-scout-30090','MORE DEBAN 2020 Record Crystal Scout · Lisbeth',0,false,false,
          'Original 2020 Lisbeth poster pool. Rates and the 10-crystal cost are reconstructed.'),
         ('archived-item-scout-30090-silica','MORE DEBAN 2020 Record Crystal Scout · Silica',0,false,false,
          'Original 2020 Silica poster pool. Rates and the 10-crystal cost are reconstructed.')
  on conflict (id) do nothing;
  if (select count(*) from saomd.banners b where b.id in ('reconstructed-item-scout-30090','archived-item-scout-30090-silica')
      and not b.active and not b.registered_live_draw_enabled)<>2
  then raise exception 'Incompatible MORE DEBAN 2020 Scout receipt identities'; end if;
end;
$guard$;

set constraints all immediate;
select id,original_content_id,min_client_build,starts_at at time zone 'Asia/Singapore' starts_sgt,
       ends_at at time zone 'Asia/Singapore' ends_sgt
from saomd.ios_content_packs where id='more-deban-2020-character-crystal-scout-905601' and revision=1;
commit;
