create temporary table content_rotation_import on commit drop as
select j->>0 as id,(j->>1)::bigint as event_id,j->>2 as title,j->>3 as kind,
  (j->>4)::timestamptz as starts_at,(j->>5)::timestamptz as ends_at,
  j->>6 as source_sha256,j->>7 as art_path,j->>8 as art_sha256,
  (j->>9)::integer as art_bytes,j->>10 as art_url,j->11 as files
from jsonb_array_elements($schedule$[
["ranking-416801-20261202",416801,"The Twisted Emperor and Phantom Knights: Part 1","ranking","2026-12-02T00:00:00+00:00","2026-12-09T00:00:00+00:00","fa368c850e43757d488e033c8ff93b5b4b86f27790f2660253c04ed63f5ce10b","en/images/event/4168/4168_banner.png","37ea07bc24ce5bdc9c8107e65e7728276a9bbf9c81f0f9675630c1017a431e10",75248,"https://d3d7oy0jwbcovx.cloudfront.net/ios-v8-en-1/rotation/event-art/37ea07bc24ce5bdc9c8107e65e7728276a9bbf9c81f0f9675630c1017a431e10/4168_banner.png",[{"bytes":75248,"path":"en/images/event/4168/4168_banner.png","sha256":"37ea07bc24ce5bdc9c8107e65e7728276a9bbf9c81f0f9675630c1017a431e10"},{"bytes":75248,"path":"en/images/event/4168/4168_top.png","sha256":"37ea07bc24ce5bdc9c8107e65e7728276a9bbf9c81f0f9675630c1017a431e10"}]],
["ranking-417001-20261209",417001,"The Twisted Emperor and Phantom Knights: Part 2","ranking","2026-12-09T00:00:00+00:00","2026-12-16T00:00:00+00:00","fa368c850e43757d488e033c8ff93b5b4b86f27790f2660253c04ed63f5ce10b","en/images/event/4170/4170_banner.png","eeac43b2ad7249f72a3d257d09c3070555ca38a36418576087a6a9dbbc5b07fc",75439,"https://d3d7oy0jwbcovx.cloudfront.net/ios-v8-en-1/rotation/event-art/eeac43b2ad7249f72a3d257d09c3070555ca38a36418576087a6a9dbbc5b07fc/4170_banner.png",[{"bytes":75439,"path":"en/images/event/4170/4170_banner.png","sha256":"eeac43b2ad7249f72a3d257d09c3070555ca38a36418576087a6a9dbbc5b07fc"},{"bytes":75439,"path":"en/images/event/4170/4170_top.png","sha256":"eeac43b2ad7249f72a3d257d09c3070555ca38a36418576087a6a9dbbc5b07fc"}]],
["ranking-420301-20261216",420301,"Enduring Bonds: Rosario of Awakening","ranking","2026-12-16T00:00:00+00:00","2026-12-23T00:00:00+00:00","fa368c850e43757d488e033c8ff93b5b4b86f27790f2660253c04ed63f5ce10b","en/images/event/4203/4203_banner.png","8c06993a86141d26b2d22cb9e381e142b7a3203c6a388e387beac492efa3400e",88325,"https://d3d7oy0jwbcovx.cloudfront.net/ios-v8-en-1/rotation/event-art/8c06993a86141d26b2d22cb9e381e142b7a3203c6a388e387beac492efa3400e/4203_banner.png",[{"bytes":88325,"path":"en/images/event/4203/4203_banner.png","sha256":"8c06993a86141d26b2d22cb9e381e142b7a3203c6a388e387beac492efa3400e"},{"bytes":88325,"path":"en/images/event/4203/4203_top.png","sha256":"8c06993a86141d26b2d22cb9e381e142b7a3203c6a388e387beac492efa3400e"}]],
["ranking-421401-20261223",421401,"Wavering Red-Eyes Black Tiger","ranking","2026-12-23T00:00:00+00:00","2026-12-30T00:00:00+00:00","fa368c850e43757d488e033c8ff93b5b4b86f27790f2660253c04ed63f5ce10b","en/images/event/4214/4214_banner.png","43a724719025f47a1f0f0cf2c658bb538f31438f7b4dc7d87f3650e27c587358",78505,"https://d3d7oy0jwbcovx.cloudfront.net/ios-v8-en-1/rotation/event-art/43a724719025f47a1f0f0cf2c658bb538f31438f7b4dc7d87f3650e27c587358/4214_banner.png",[{"bytes":78505,"path":"en/images/event/4214/4214_banner.png","sha256":"43a724719025f47a1f0f0cf2c658bb538f31438f7b4dc7d87f3650e27c587358"},{"bytes":78505,"path":"en/images/event/4214/4214_top.png","sha256":"43a724719025f47a1f0f0cf2c658bb538f31438f7b4dc7d87f3650e27c587358"}]],
["ranking-423201-20261230",423201,"Defiant June Bride","ranking","2026-12-30T00:00:00+00:00","2027-01-06T00:00:00+00:00","fa368c850e43757d488e033c8ff93b5b4b86f27790f2660253c04ed63f5ce10b","en/images/event/4232/4232_banner.png","4f30c0b2510fa0179814f641522db5d2a42ca9e16aeaf9083a75265a708d3f30",95959,"https://d3d7oy0jwbcovx.cloudfront.net/ios-v8-en-1/rotation/event-art/4f30c0b2510fa0179814f641522db5d2a42ca9e16aeaf9083a75265a708d3f30/4232_banner.png",[{"bytes":95959,"path":"en/images/event/4232/4232_banner.png","sha256":"4f30c0b2510fa0179814f641522db5d2a42ca9e16aeaf9083a75265a708d3f30"},{"bytes":95959,"path":"en/images/event/4232/4232_top.png","sha256":"4f30c0b2510fa0179814f641522db5d2a42ca9e16aeaf9083a75265a708d3f30"}]],
["ranking-423801-20270106",423801,"Aincrad 100th Floor \"Ruby Palace\"","ranking","2027-01-06T00:00:00+00:00","2027-01-13T00:00:00+00:00","fa368c850e43757d488e033c8ff93b5b4b86f27790f2660253c04ed63f5ce10b","en/images/event/4238/4238_banner.png","ab2db8e51f3e25405eb97df37df28972d4a67f405529aa3d5aab16802995c1d1",80011,"https://d3d7oy0jwbcovx.cloudfront.net/ios-v8-en-1/rotation/event-art/ab2db8e51f3e25405eb97df37df28972d4a67f405529aa3d5aab16802995c1d1/4238_banner.png",[{"bytes":80011,"path":"en/images/event/4238/4238_banner.png","sha256":"ab2db8e51f3e25405eb97df37df28972d4a67f405529aa3d5aab16802995c1d1"},{"bytes":80011,"path":"en/images/event/4238/4238_top.png","sha256":"ab2db8e51f3e25405eb97df37df28972d4a67f405529aa3d5aab16802995c1d1"}]]
]$schedule$::jsonb) j;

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
    then 'Play this ranking event from Extra Quest. Check Ranking (Group) and Score Rewards for your standing and EP milestones. Final placement rewards are sent to Gift Box after the event closes. The header uses the original event banner.'
    else 'Find this limited-time event under Extra Quest.'
  end,
  'event',starts_at,ends_at,true,art_url from content_rotation_import
on conflict (rotation_key) do nothing;
