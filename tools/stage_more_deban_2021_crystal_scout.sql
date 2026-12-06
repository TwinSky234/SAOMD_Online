-- Restore the 2021 Lisbeth/Silica crystal Scouts alongside the original lesson missions.
do $stage$
declare
 companion saomd.ios_content_packs%rowtype;
 event_hash constant text:='99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873';
 scout_pack_id constant text:='more-deban-2021-character-crystal-scout-906301';
begin
 if not exists (select 1 from saomd.asset_sources where name='mission'
      and source_sha256='0b9757215e94723f1fcec980bccee5dc4ee5b913f3e27b7a4305f6e93802281a')
 or not exists (select 1 from saomd.master_records i where i.source_name='item'
      and i.payload->>'master_item_id'='30120' and i.payload->>'item_type'='26')
 or (select count(distinct m.payload->>'master_mission_id')
     from saomd.master_records m join saomd.master_records r on r.source_name='reward_content'
      and r.payload->>'group_id'=m.payload->>'reward_id'
     cross join lateral jsonb_array_elements(r.payload->'contents') c
     where m.source_name='mission' and m.collection='missions' and m.payload->>'category'='9063'
      and c->>'reward_type'='1' and c->>'reward_id'='30120')<>10
 then raise exception 'The Special Lesson crystal acquisition source does not match the original'; end if;

 if (select count(*) from saomd.scout_archive_urls where (archive_path,byte_size,sha256) in (
      ('crystal/141501_crystal_top.png',269513,'46f071fcded1e109b50459d7c27a5ec30503d5cfb12f97f23bd2c747890e24c8'),
      ('crystal/141511_crystal_top.png',266248,'937643ed4eb8a911b47fced0eb095dd3f967eab7d33b6b6f9168c5a9db10027f')))<>2
 then raise exception 'Original 2021 MORE DEBAN Scout artwork is missing'; end if;

 if exists (select 1 from (values
      (106002,6),(226006,6),(106007,6),(106003,6),(106009,6),(106010,6),(105011,5),(66004,6),
      (126001,6),(26021,6),(86011,6),(86005,6),(146009,6),(86016,6),(86006,6),(226007,6),
      (104029,4),(24040,4),(105003,5),(84034,4),(84030,4),(85001,5),(25020,5)
    ) v(id,rarity)
    where not exists(select 1 from saomd.characters c where (c.id,c.rarity)=(v.id,v.rarity)))
 then raise exception 'A 2021 MORE DEBAN character is missing'; end if;

 select p.* into strict companion from saomd.ios_content_packs p
 where p.id='event-906301-20261209' and p.revision=1 and p.kind='event' and p.original_content_id=906301
   and p.source_sha256=event_hash and p.status='published' and p.enabled and p.dependencies_verified
   and not exists(select 1 from saomd.ios_content_packs n where n.id=p.id and n.revision>p.revision);
 if (select count(*) from saomd.ios_content_packs p where p.id in ('event-811601-20261209','event-811701-20261209')
   and p.revision=1 and p.status='published' and p.enabled and p.dependencies_verified
   and (p.starts_at,p.ends_at)=(companion.starts_at,companion.ends_at))<>2
 then raise exception 'The Special Lesson defeat targets are not co-scheduled'; end if;

 insert into saomd.banners(id,name,cost,active,registered_live_draw_enabled,rules_note) values
   ('reconstructed-item-scout-30120','MORE DEBAN 2021 Record Crystal Scout · Lisbeth',0,false,false,'Original pictured characters. Odds and lower-tier lineup reconstructed.'),
   ('archived-item-scout-30120-silica','MORE DEBAN 2021 Record Crystal Scout · Silica',0,false,false,'Original pictured characters. Odds and lower-tier lineup reconstructed.')
 on conflict (id) do nothing;
 if (select count(*) from saomd.banners b where b.id in ('reconstructed-item-scout-30120','archived-item-scout-30120-silica')
    and not b.active and not b.registered_live_draw_enabled)<>2 then raise exception 'The 2021 crystal receipt IDs are occupied'; end if;

 insert into saomd.ios_content_packs(id,revision,kind,original_content_id,source_sha256,min_client_build,max_client_build,
    status,enabled,starts_at,ends_at,dependencies_verified,dependencies)
 values(scout_pack_id,1,'scout',906301,event_hash,61106,companion.max_client_build,
    'published',true,companion.starts_at,companion.ends_at,true,array[companion.id])
 on conflict(id,revision) do nothing;

 if not exists (select 1 from saomd.ios_content_packs p where
   (p.id,p.revision,p.kind,p.original_content_id,p.min_client_build,p.status,p.enabled,p.dependencies_verified,p.dependencies,p.starts_at,p.ends_at)=
   (scout_pack_id,1,'scout',906301,61106,'published',true,true,array[companion.id],companion.starts_at,companion.ends_at))
 then raise exception 'A conflicting 2021 MORE DEBAN scheduling row already exists'; end if;

 insert into saomd.ios_content_pack_files(pack_id,revision,logical_path,byte_size,sha256)
 select scout_pack_id,1,logical_path,byte_size,sha256
 from saomd.ios_content_pack_files f where (f.pack_id,f.revision)=(companion.id,companion.revision)
 on conflict on constraint ios_content_pack_files_pkey do nothing;
end;
$stage$;
set constraints all immediate;
