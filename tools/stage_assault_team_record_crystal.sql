-- The archive preserves the eleven daily bonuses and the original Scout banner.
-- The rerun starts at the game's daily reset. The stock client uses INT32_MAX
-- as the open-ended Scout deadline.
do $stage$
declare
  opens_at constant timestamptz := '2026-11-30 15:00:00+00';
  closes_at constant timestamptz := '2038-01-19 03:14:07+00';
  pack constant text := 'assault-team-record-crystal-scout';
  campaign_hash constant text := 'f5106f7d342d02aab69df95cc8afcf83a7dff19a14f0f2d069fba4228f4f9054';
  rewards_hash constant text := '16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf';
  artwork constant text := 'crystal/140111_crystal_top.png';
  artwork_hash constant text := '9efc95f711e8cceabc03bf7aa49e7c8bc8eb01eed39eb7dc0df8893ce20ad135';
  artwork_size constant integer := 285244;
begin
  if (select count(*) from generate_series(139,149) as day(id)
    join saomd.master_records c on c.source_name='daily_bonus_campaign'
      and c.collection='daily_bonus_campaigns'
      and c.payload @> jsonb_build_object('daily_bonus_campaign_id',day.id,'campaign_name','Special Login Bonus','f001',2)
      and c.payload#>'{campaign_details,0,f003}' @>
        jsonb_build_array(jsonb_build_object('f001',1,'reward_group_id',case when day.id in (142,148) then 9106383 else 9106382 end))
      and jsonb_array_length(c.payload#>'{campaign_details,0,f003}')=1
    join saomd.asset_sources a on a.name=c.source_name and a.source_sha256=campaign_hash
    join saomd.master_records r on r.source_name='reward_content' and r.collection='items'
      and r.payload->>'group_id'=c.payload#>>'{campaign_details,0,f003,0,reward_group_id}'
      and r.payload->'contents' @> '[{"reward_type":1,"reward_id":30006,"amount":1}]'::jsonb
      and jsonb_array_length(r.payload->'contents')=2
      and case when day.id in (142,148)
        then r.payload->'contents' @> '[{"reward_type":3,"reward_id":0,"amount":25}]'::jsonb
        else r.payload->'contents' @> '[{"reward_type":1,"reward_id":13002,"amount":100}]'::jsonb end
    join saomd.asset_sources b on b.name=r.source_name and b.source_sha256=rewards_hash)<>11
  then raise exception 'Archived Assault Team login rewards are incomplete'; end if;

  if not exists(select 1 from saomd.scout_archive_urls a
    where (a.archive_path,a.sha256,a.byte_size)=(artwork,artwork_hash,artwork_size))
    or not exists(select 1 from saomd.master_records m
      join saomd.asset_sources a on a.name=m.source_name
      where m.source_name='item' and m.collection='items'
        and a.source_sha256='8f6bdcdf0a1862e0348ab60dbbe2280853523b29803a6b2429a1ccf970a395e9'
        and m.payload @> '{"master_item_id":30006,"name":"Assault Team Record Crystal","item_type":26}'::jsonb)
    or not exists(select 1 from saomd.banners b where b.id='reconstructed-item-scout-30006'
      and not b.active and not b.registered_live_draw_enabled)
    or (select count(*) from saomd.characters c join (values
      (65001,5),(35001,5),(105003,5),(85001,5),
      (124009,4),(24030,4),(84028,4),(24027,4),(24019,4),(84026,4)
    ) as pool(id,rarity) on (c.id,c.rarity)=(pool.id,pool.rarity))<>10
  then raise exception 'Assault Team currency, poster or Scout pool is incomplete'; end if;

  insert into saomd.login_bonus_campaign_schedule(campaign_id,starts_at,ends_at,enabled)
  select day,opens_at+(day-139)*interval '1 day',opens_at+(day-138)*interval '1 day',true
  from generate_series(139,149) day on conflict do nothing;
  if (select count(*) from saomd.login_bonus_campaign_schedule s
    where s.campaign_id between 139 and 149 and s.enabled
      and s.starts_at=opens_at+(s.campaign_id-139)*interval '1 day'
      and s.ends_at=opens_at+(s.campaign_id-138)*interval '1 day')<>11
  then raise exception 'An existing Assault Team login window conflicts with the rerun'; end if;

  insert into saomd.ios_content_packs(id,revision,kind,original_content_id,source_sha256,min_client_build,max_client_build,
    status,enabled,starts_at,ends_at,dependencies_verified,dependencies)
  values(pack,1,'scout',139,campaign_hash,61113,2147483647,'published',true,opens_at,closes_at,true,'{}')
  on conflict do nothing;
  if not exists(select 1 from saomd.ios_content_packs p
    where (p.id,p.revision,p.kind,p.original_content_id,p.source_sha256)=(pack,1,'scout',139,campaign_hash)
      and (p.starts_at,p.ends_at,p.min_client_build,p.max_client_build)=(opens_at,closes_at,61113,2147483647)
      and p.status='published' and p.enabled and p.dependencies_verified and cardinality(p.dependencies)=0)
    or exists(select 1 from saomd.ios_content_packs p where p.id=pack and p.revision<>1)
  then raise exception 'Existing Assault Team Scout pack differs from this rerun'; end if;

  insert into saomd.ios_content_pack_files(pack_id,revision,logical_path,byte_size,sha256)
  values(pack,1,'en/images/lottery/'||artwork,artwork_size,artwork_hash)
  on conflict do nothing;
  if not exists(select 1 from saomd.ios_content_pack_files f
    where (f.pack_id,f.revision,f.logical_path,f.byte_size,f.sha256)=(pack,1,'en/images/lottery/'||artwork,artwork_size,artwork_hash))
  then raise exception 'Assault Team Scout artwork differs from the original pin'; end if;
end;
$stage$;
