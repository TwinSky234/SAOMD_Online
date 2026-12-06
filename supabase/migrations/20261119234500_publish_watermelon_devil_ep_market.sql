-- Recovered regular and ranking events. The new EP markets and Story Archive
-- projection are available to clients that understand the original popup.
create temporary table new_event_rotation on commit drop as
select * from jsonb_to_recordset($windows$[{"id":"event-804701-20261202","event_id":804701,"title":"Watermelon Devil Returns","kind":"event","starts_at":"2026-12-02T00:00:00Z","ends_at":"2026-12-09T00:00:00Z","min_build":61102,"art_path":"en/images/event/8047/8047_banner.png","art_sha256":"f7d4dae9ae37b7fcd4413a04cbd91e653da93356c7264a80c244b1ea58934142","art_bytes":76222,"art_url":"https://d3d7oy0jwbcovx.cloudfront.net/ios-v8-en-1/rotation/event-art/f7d4dae9ae37b7fcd4413a04cbd91e653da93356c7264a80c244b1ea58934142/8047_banner.png","source_sha256":"99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873","files":[{"path":"en/images/event/8047/8047_banner.png","sha256":"f7d4dae9ae37b7fcd4413a04cbd91e653da93356c7264a80c244b1ea58934142","bytes":76222},{"path":"en/images/event/8047/8047_top.png","sha256":"a1df0eac532aca84d8d59e81dca305389d2c66dd44cf85d9ec868a61575160ae","bytes":137510}]}]$windows$::jsonb)
as event (
  id text, event_id bigint, title text, kind text, starts_at timestamptz, ends_at timestamptz,
  source_sha256 text, min_build integer, art_path text, art_sha256 text, art_bytes bigint,
  art_url text, files jsonb
);

do $guard$
begin
  if exists (
    select 1 from new_event_rotation d
    join saomd.ios_content_packs p on p.kind=d.kind and p.original_content_id=d.event_id and p.id<>d.id
    where p.enabled and p.status='published'
    and tstzrange(d.starts_at,d.ends_at,'[)') && tstzrange(p.starts_at,p.ends_at,'[)')
  ) then raise exception 'Recovered event overlaps an existing release for the same event'; end if;
end;
$guard$;

insert into saomd.event_rotation_art(logical_path,sha256,byte_size)
select distinct art_path,art_sha256,art_bytes from new_event_rotation
on conflict (logical_path,sha256) do nothing;

insert into saomd.ios_content_packs(id,revision,kind,original_content_id,source_sha256,
  min_client_build,max_client_build,status,enabled,starts_at,ends_at,dependencies_verified)
select id,1,kind,event_id,source_sha256,min_build,2147483647,'published',true,starts_at,ends_at,true
from new_event_rotation
on conflict (id,revision) do nothing;

insert into saomd.ios_content_pack_files(pack_id,revision,logical_path,byte_size,sha256)
select d.id,1,f.path,f.bytes,f.sha256 from new_event_rotation d
cross join lateral jsonb_to_recordset(d.files) as f(path text,bytes bigint,sha256 text)
on conflict (pack_id,revision,logical_path) do nothing;

set constraints all immediate;


-- Rates and prices are reconstructed. Offers use original rewards in drop groups
-- 8047001–8047005, including the event's Small Stardust.
insert into saomd.event_ep_exchange_quest_rates(pack_id,revision,quest_id,difficulty,points)
select d.id,1,8047000+series.quest,case when (series.quest-1)%5<2 then 2 else 3 end,
  50+25*((series.quest-1)%5)
from new_event_rotation d
cross join generate_series(1,10) as series(quest)
on conflict (pack_id,revision,quest_id,difficulty) do nothing;

insert into saomd.ranking_ep_exchange_offers(pack_id,revision,offer_id,label,item_id,amount,cost_ep,enabled)
select d.id,1,o.offer_id,o.label,o.item_id,o.amount,o.cost,true
from new_event_rotation d
cross join (values
  ('small-stardust-2','Small Stardust',13001,2,100),
  ('small-stardust-5','Small Stardust',13001,5,250),
  ('small-stardust-10','Small Stardust',13001,10,500),
  ('small-stardust-15','Small Stardust',13001,15,750),
  ('attack-shard','Attack Shard',1003,10,100),
  ('attack-crystal','Attack Crystal',1013,10,150),
  ('holy-attack-crystal','Holy Attack Crystal',1023,10,400)
) as o(offer_id,label,item_id,amount,cost)
on conflict (pack_id,revision,offer_id) do nothing;

do $guard$
begin
  if (select count(*) from saomd.verified_event_ep_exchange_quest_rates r
    join new_event_rotation d on d.id=r.pack_id)<>10
  or (select count(*) from saomd.verified_event_ep_exchange_offers r
    join new_event_rotation d on d.id=r.pack_id where r.native_reward_group_id is not null)<>7 then
    raise exception 'Watermelon Devil EP Market did not match the original masters';
  end if;
end;
$guard$;
lock table saomd.notices in share row exclusive mode;
select setval('saomd.notices_id_seq', greatest(
  (select coalesce(max(id),1) from saomd.notices),
  (select last_value from saomd.notices_id_seq)
));
insert into saomd.notices(rotation_key,title,body_text,category,starts_at,ends_at,published,image_url)
select id,left(title,160),
  'Clear Extra Quests to earn EP. Exchange it for Small Stardust or upgrade materials in the EP Market.',
  'event',starts_at,ends_at,true,art_url
from new_event_rotation
on conflict (rotation_key) do nothing;
