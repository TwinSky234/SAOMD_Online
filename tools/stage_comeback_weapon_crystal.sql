-- Campaign 190 preserves the five archived reward days. The new 28-day window
-- and the ten-crystal redemption price are reconstructed for this rerun.
-- All ten pictured weapons match their original artwork and equipment
-- masters. The original poster also mentions an unseen wider selection.
do $stage$
declare
  opens_at constant timestamptz := '2026-12-07 15:00:00+00';
  closes_at constant timestamptz := '2027-01-04 15:00:00+00';
  campaign_hash constant text := 'f5106f7d342d02aab69df95cc8afcf83a7dff19a14f0f2d069fba4228f4f9054';
  reward_hash constant text := '16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf';
  equipment_hash constant text := '749cbd7d70ebc7ef56fe14c96f72568172d4b809cd09448dbe1a1dba066c7feb';
  expected_archive constant text := 'selection_weapon/160441_selection_weapon_top.png';
  poster_hash constant text := '1ffaedf7043ad55f115da9a5150c7d6fc78ecb97a37d8dca841ee1b10a20bae0';
  poster_bytes constant integer := 252945;
  resource_path constant text := 'en/images/lottery/' || expected_archive;
  comeback_pack constant text := 'comeback-weapon-crystal-190';
  comeback_offer constant text := 'comeback-selectable-weapon-crystal';
  featured constant bigint[] := array[
    1101194, 1101204, 1101334, 1200324, 1300624,
    1300704, 1300714, 1400574, 1700394, 4100094
  ];
begin
  if not exists (
    select 1 from saomd.master_records m join saomd.asset_sources s on s.name=m.source_name
    where m.source_name='daily_bonus_campaign' and m.collection='daily_bonus_campaigns'
      and s.source_sha256=campaign_hash and m.payload @> jsonb_build_object(
        'daily_bonus_campaign_id',190,'f001',3,'campaign_name','Comeback Bonus',
        'campaign_start_date',1535468400,'campaign_end_date',1540997999)
      and m.payload#>'{campaign_details,0,f003}' @> '[
        {"f001":1,"reward_group_id":911701},{"f001":2,"reward_group_id":911702},
        {"f001":3,"reward_group_id":911703},{"f001":4,"reward_group_id":911704},
        {"f001":5,"reward_group_id":911705}]'::jsonb
      and jsonb_array_length(m.payload#>'{campaign_details,0,f003}')=5
  ) or (
    select count(*) from saomd.master_records m join saomd.asset_sources s on s.name=m.source_name
    where m.source_name='reward_content' and m.collection='items' and s.source_sha256=reward_hash
      and m.payload->>'group_id' in ('911701','911702','911703','911704','911705')
  ) <> 5 or not exists (
    select 1 from saomd.master_records m join saomd.asset_sources s on s.name=m.source_name
    where m.source_name='reward_content' and m.collection='items' and s.source_sha256=reward_hash
      and m.payload @> '{"group_id":911705,"contents":[{"content_id":91170501,"reward_type":1,"reward_id":30041,"amount":10}]}'::jsonb
      and jsonb_array_length(m.payload->'contents')=1
  ) then raise exception 'Original Comeback login bonus unavailable';
  end if;

  if not exists (
    select 1 from saomd.master_records m join saomd.asset_sources s on s.name=m.source_name
    where m.source_name='item' and m.collection='items'
      and s.source_sha256='8f6bdcdf0a1862e0348ab60dbbe2280853523b29803a6b2429a1ccf970a395e9'
      and m.payload @> '{"master_item_id":30041,"item_type":26,"name":"Selectable ★4 Weapon Record Crystal"}'::jsonb
  ) or not exists (
    select 1 from saomd.scout_archive_urls a
    where (a.archive_path,a.sha256,a.byte_size)=(expected_archive,poster_hash,poster_bytes)
  ) or exists (
    select 1 from (values
      (1101194, 'Melodic Sword R4', 'weapon01_0119'),
      (1101204, 'Harmonic Sword R4', 'weapon01_0120'),
      (1101334, 'Dark Rebellion R4', 'weapon01_0133'),
      (1200324, 'Twin Flame Dahlia R4', 'weapon02_0032'),
      (1300624, 'Emotiongraphy R4', 'weapon03_0062'),
      (1300704, 'Prominence Rose R4', 'weapon03_0070'),
      (1300714, 'Sleeping Light R4', 'weapon03_0071'),
      (1400574, 'Citrine Dagger R4', 'weapon04_0057'),
      (1700394, 'Heilug Gusisnautar R4', 'weapon07_0039'),
      (4100094, 'Aldebaran STM R4', 'weapon11_0009')
    ) gear(id,name,image) where not exists (
      select 1 from saomd.master_records m join saomd.asset_sources s on s.name=m.source_name
      where m.source_name='equipment' and m.collection='equipments' and s.source_sha256=equipment_hash
        and m.payload @> jsonb_build_object('id',gear.id,'category',1,'rarity',4,
          'name',gear.name,'image',gear.image)
    )
  ) then raise exception 'The original Comeback poster, currency, or featured weapons are unavailable';
  end if;

  insert into saomd.ios_content_packs (
    id,revision,kind,original_content_id,source_sha256,min_client_build,max_client_build,
    status,enabled,starts_at,ends_at,dependencies_verified
  ) values (comeback_pack,1,'scout',190,campaign_hash,61105,2147483647,'published',true,opens_at,closes_at,true)
  on conflict do nothing;
  if not exists (
    select 1 from saomd.ios_content_packs p
    where (p.id,p.revision,p.kind,p.original_content_id,p.source_sha256)=(comeback_pack,1,'scout',190,campaign_hash)
      and (p.starts_at,p.ends_at,p.min_client_build,p.max_client_build)=(opens_at,closes_at,61105,2147483647)
      and p.enabled and p.status='published' and p.dependencies_verified and cardinality(p.dependencies)=0
  ) or exists (
    select 1 from saomd.ios_content_packs p where p.id=comeback_pack and p.revision<>1
  ) then raise exception 'Existing Comeback pack differs from this staged schedule';
  end if;

  insert into saomd.ios_content_pack_files (pack_id,revision,logical_path,byte_size,sha256)
  values (comeback_pack,1,resource_path,poster_bytes,poster_hash)
  on conflict do nothing;
  if not exists (
    select 1 from saomd.ios_content_pack_files f
    where (f.pack_id,f.revision,f.logical_path,f.byte_size,f.sha256)=(comeback_pack,1,resource_path,poster_bytes,poster_hash)
  ) then raise exception 'Existing Comeback artwork pin differs from the recovered poster';
  end if;

  insert into saomd.login_bonus_campaign_schedule (campaign_id,starts_at,ends_at,enabled)
  values (190,opens_at,closes_at,true)
  on conflict do nothing;
  if not exists (
    select 1 from saomd.login_bonus_campaign_schedule s
    where s.campaign_id=190 and (s.starts_at,s.ends_at)=(opens_at,closes_at) and s.enabled
  ) then raise exception 'Existing Comeback login bonus has a different schedule';
  end if;

  insert into saomd.event_weapon_crystal_offers
    (pack_id,revision,offer_id,title,item_id,cost,mode,enabled,poster_path,poster_sha256)
  values
    (comeback_pack,1,comeback_offer,'Comeback Selectable ★4 Weapon Record Crystal',30041,10,'selectable',true,expected_archive,poster_hash)
  on conflict do nothing;
  if not exists (
    select 1 from saomd.event_weapon_crystal_offers o where (o.pack_id,o.revision,o.offer_id)=(comeback_pack,1,comeback_offer)
      and (o.item_id,o.cost,o.mode,o.poster_path,o.poster_sha256)=(30041,10,'selectable',expected_archive,poster_hash)
      and o.enabled
  ) then raise exception 'Existing Comeback offer differs from the staged selectable draw';
  end if;

  insert into saomd.event_weapon_crystal_choices (pack_id,revision,offer_id,master_equipment_id,weight)
  select comeback_pack,1,comeback_offer,weapon,0 from unnest(featured) weapon
  on conflict do nothing;
  if exists (
    select 1 from saomd.event_weapon_crystal_choices c where (c.pack_id,c.revision,c.offer_id)=(comeback_pack,1,comeback_offer)
      and (not c.master_equipment_id=any(featured) or c.weight<>0)
  ) then raise exception 'Existing Comeback featured pool differs from the staged weapons';
  end if;
end;
$stage$;
