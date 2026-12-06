-- Stage unpublished rerun windows. The source contains original poster dates
-- for some packs; all future start/end dates below are proposed Revive dates.
begin;

create temporary table shop_crystal_drafts (
 currency integer primary key,
 anchor integer unique not null,
 item_name text not null,
 poster text not null,
 sha256 text not null,
 bytes integer not null,
 starts_at timestamptz not null,
 ends_at timestamptz not null,
 roster integer[] not null,
 rarities integer[] not null
) on commit drop;

-- Keep both lists aligned with crystal_scout_rules.mjs.
insert into shop_crystal_drafts values
 (30012,9500201,'Christmas Record Crystal','crystal/140101_crystal_top.png',
  'd673961d9181aeac38e6e5164a2ea4a541e7e9bedb69a21c44714fac449e9786',266229,
  '2026-12-18 08:00:00+08','2027-01-01 08:00:00+08',
  array[184003,24044,14008,144013,104020,104016,25002,35006,125002,65005,25006],
  array[4,4,4,4,4,4,5,5,5,5,5]),
 (30013,9500301,'2018 Record Crystal','crystal/140121_crystal_top.png',
  '74d1f2c70c872455c21e805c609b0acf88fd7462ee68d2a7928cb87c928bc130',246845,
  '2026-12-30 08:00:00+08','2027-01-13 08:00:00+08',
  array[25007,65011,85004,125002,15006,15004,85003,15001,25004,185001,25012],
  array[5,5,5,5,5,5,5,5,5,5,5]),
 (30098,9503101,'Beginners'' Support! ★6 Character R. Crystal','crystal/141171_crystal_top.png',
  '532174c3b50fc7ed5a33a5b9c80c7398e6075aed82cab1efd73e1dc7ff36c840',283287,
  '2027-01-04 08:00:00+08','2027-01-25 08:00:00+08',
  array[66022,16018,16015,16016,66024,166007,26035,26032,36006,26036,26037],
  array[6,6,6,6,6,6,6,6,6,6,6]);

do $stage$
declare
 reward_hash constant text := '16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf';
 row shop_crystal_drafts%rowtype;
 selected_pack text;
 banner_id text;
begin
 if (select count(*) from saomd.asset_sources where (name,source_sha256) in (
  ('reward_content',reward_hash),
  ('item','8f6bdcdf0a1862e0348ab60dbbe2280853523b29803a6b2429a1ccf970a395e9'),
  ('character','9c943292b9e838e2824a8223e86486563cf320d61ba06d348c815d09cafcbbcf')
 ))<>3 then raise exception 'Archived Shop Crystal master hashes changed'; end if;

 for row in select * from shop_crystal_drafts order by currency loop
  if not exists(select 1 from saomd.scout_archive_urls a
    where (a.archive_path,a.sha256,a.byte_size)=(row.poster,row.sha256,row.bytes))
   or not exists(select 1 from saomd.master_records m
    where m.source_name='item' and m.collection='items'
     and m.payload @> jsonb_build_object('master_item_id',row.currency,'item_type',26,'name',row.item_name))
   or not exists(select 1 from saomd.master_records m
    where m.source_name='reward_content' and m.collection='items' and m.payload->>'group_id'=row.anchor::text
     and m.payload->'contents' @> jsonb_build_array(jsonb_build_object('reward_type',1,'reward_id',row.currency,'amount',10)))
   or cardinality(row.roster)<>cardinality(row.rarities)
   or exists(select 1 from unnest(row.roster,row.rarities) as u(id,rarity)
    where not exists(select 1 from saomd.characters c join saomd.master_records m
       on m.source_name='character' and m.collection='items' and m.record_key=c.id::text
      where c.id=u.id and c.rarity=u.rarity and c.attribute between 1 and 7
       and m.payload->>'rarity'=u.rarity::text and coalesce(m.payload->>'sprite_image','')<>''
       and jsonb_array_length(m.payload->'animations')>0))
  then raise exception 'Shop Crystal % failed archived reward, artwork, or roster verification',row.currency; end if;

  selected_pack := 'shop-crystal-scout-'||row.currency;
  banner_id := 'archived-shop-crystal-'||row.currency;
  insert into saomd.banners(id,name,cost,active,registered_live_draw_enabled,rules_note)
  values(banner_id,row.item_name||' Scout',0,false,false,'Original advertised rarity and artwork. Roster and odds reconstructed from verified pictured characters.')
  on conflict(id) do nothing;
  if not exists(select 1 from saomd.banners b where b.id=banner_id and not b.active and not b.registered_live_draw_enabled)
  then raise exception 'Shop Crystal row % conflicts with another draw service',row.currency; end if;

  insert into saomd.ios_content_packs(id,revision,kind,original_content_id,source_sha256,min_client_build,max_client_build,
   status,enabled,starts_at,ends_at,dependencies_verified,dependencies)
  values(selected_pack,1,'scout',row.anchor,reward_hash,61114,2147483647,'draft',false,row.starts_at,row.ends_at,true,'{}')
  on conflict(id,revision) do nothing;
  if not exists(select 1 from saomd.ios_content_packs p
    where (p.id,p.revision,p.kind,p.original_content_id,p.source_sha256)=(selected_pack,1,'scout',row.anchor,reward_hash)
     and (p.min_client_build,p.max_client_build)=(61114,2147483647) and p.dependencies_verified
     and cardinality(p.dependencies)=0 and p.status='draft' and not p.enabled
     and not exists(select 1 from saomd.ios_content_packs n where n.id=p.id and n.revision>p.revision))
  then raise exception 'Shop Crystal schedule % differs from the intended unpublished draft',row.currency; end if;

  insert into saomd.ios_content_pack_files(pack_id,revision,logical_path,byte_size,sha256)
  values(selected_pack,1,'en/images/lottery/'||row.poster,row.bytes,row.sha256)
  on conflict do nothing;
  if not exists(select 1 from saomd.ios_content_pack_files f where
    (f.pack_id,f.revision,f.logical_path,f.byte_size,f.sha256)
    =(selected_pack,1,'en/images/lottery/'||row.poster,row.bytes,row.sha256))
  then raise exception 'Shop Crystal artwork % conflicts with the archive',row.currency; end if;
 end loop;
end;
$stage$;

select p.id,p.status,p.enabled,p.starts_at,p.ends_at
from saomd.ios_content_packs p
join shop_crystal_drafts d on p.id='shop-crystal-scout-'||d.currency and p.revision=1
order by p.starts_at;
commit;
