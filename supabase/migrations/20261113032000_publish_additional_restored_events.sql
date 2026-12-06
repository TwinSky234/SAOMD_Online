create temporary table content_rotation_import on commit drop as
select j->>0 as id,(j->>1)::bigint as event_id,j->>2 as title,j->>3 as kind,
  (j->>4)::timestamptz as starts_at,(j->>5)::timestamptz as ends_at,
  j->>6 as source_sha256,j->>7 as art_path,j->>8 as art_sha256,
  (j->>9)::integer as art_bytes,j->>10 as art_url,j->11 as files
from jsonb_array_elements($schedule$[["ranking-403701-20270430",403701,"Let's Go! Maid to Fight!","ranking","2027-04-30T22:05:43.459342+00:00","2027-05-07T22:05:43.459342+00:00","fa368c850e43757d488e033c8ff93b5b4b86f27790f2660253c04ed63f5ce10b","en/images/event/4037/4037_banner.png","0b378855e5bba2fa1c5f17f965de125cd55374f8f7bb41b04fd0c4b27cad3c4c",64675,"https://d3d7oy0jwbcovx.cloudfront.net/ios-v8-en-1/rotation/event-art/0b378855e5bba2fa1c5f17f965de125cd55374f8f7bb41b04fd0c4b27cad3c4c/4037_banner.png",[{"path":"en/images/event/4037/4037_banner.png","sha256":"0b378855e5bba2fa1c5f17f965de125cd55374f8f7bb41b04fd0c4b27cad3c4c","bytes":64675},{"path":"en/images/event/4037/4037_top.png","sha256":"854dbb0708f7a0a5977b1a27e4070d9d75963e426826c3a1fb5b57219d24e8d6","bytes":146570}]],["event-403801-20270721",403801,"Get up nerve in virtual world","event","2027-07-21T00:00:00+00:00","2027-07-28T00:00:00+00:00","99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873","en/images/event/4038/4038_banner.png","a975facb923630c280467f5272902f85a0740f182505ecd10f26efb0def68ff6",67555,"https://d3d7oy0jwbcovx.cloudfront.net/ios-v8-en-1/rotation/event-art/a975facb923630c280467f5272902f85a0740f182505ecd10f26efb0def68ff6/4038_banner.png",[{"path":"en/images/event/4038/4038_banner.png","sha256":"a975facb923630c280467f5272902f85a0740f182505ecd10f26efb0def68ff6","bytes":67555},{"path":"en/images/event/4038/4038_top.png","sha256":"236915258c4c301db1b5c1f74bd6de9e3a935e0f2034e1f3bd44d0684ef825e8","bytes":141981}]]]$schedule$::jsonb) j;

do $$
begin
  if exists (
    select 1 from content_rotation_import d
    join saomd.ios_content_packs p on p.original_content_id = d.event_id and p.kind = d.kind and p.id <> d.id
    where p.enabled and p.status = 'published'
      and tstzrange(d.starts_at,d.ends_at,'[)') && tstzrange(p.starts_at,p.ends_at,'[)')
  ) then
    raise exception 'New event window overlaps an existing season for the same event';
  end if;
end;
$$;

insert into saomd.event_rotation_art(logical_path,sha256,byte_size)
select distinct art_path,art_sha256,art_bytes from content_rotation_import
on conflict (logical_path,sha256) do nothing;

insert into saomd.ios_content_packs(id,revision,kind,original_content_id,source_sha256,
  min_client_build,max_client_build,status,enabled,starts_at,ends_at,dependencies_verified)
select id,1,kind,event_id,source_sha256,61066,2147483647,'published',true,starts_at,ends_at,true
from content_rotation_import
on conflict (id,revision) do nothing;

insert into saomd.ios_content_pack_files(pack_id,revision,logical_path,byte_size,sha256)
select d.id,1,f.path,f.bytes,f.sha256 from content_rotation_import d
cross join lateral jsonb_to_recordset(d.files) as f(path text,bytes bigint,sha256 text)
on conflict (pack_id,revision,logical_path) do nothing;

set constraints all immediate;

lock table saomd.notices in share row exclusive mode;
select setval('saomd.notices_id_seq', greatest(
  (select coalesce(max(id),1) from saomd.notices),
  (select last_value from saomd.notices_id_seq)
));

insert into saomd.notices(rotation_key,title,body_text,category,starts_at,ends_at,published,image_url)
select id,left(title,160),
  case when kind = 'ranking'
    then 'Play this ranking event from Extra Quest. Check Ranking (Group) and Score Rewards for your standing and EP milestones. Final placement rewards are sent to Gift Box after the event closes.'
    else 'Find this limited-time event under Extra Quest.'
  end,
  'event',starts_at,ends_at,true,art_url from content_rotation_import
on conflict (rotation_key) do nothing;
