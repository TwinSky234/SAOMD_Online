create temporary table release_ranking_windows on commit drop as
select * from jsonb_to_recordset($release$[{"id":404301,"name":"Bridal Competition","mode":6,"kind":"ranking","banner":"en/images/event/4043/4043_banner.png","files":[{"path":"en/images/event/4043/4043_banner.png","sha256":"e45636c212565ca4aef33ff931115ec714961ac6128d47ec875a2aca706f013f","bytes":69977},{"path":"en/images/event/4043/4043_top.png","sha256":"a541c8a2edad7480140361cb50eca785a8c3769561e449f36af0543091f088c0","bytes":141648}],"quest_count":22,"problems":["reward group 9800801 not fully supported","reward group 9800802 not fully supported","reward group 9800803 not fully supported","reward group 9800804 not fully supported","reward group 9800805 not fully supported","reward group 9800806 not fully supported","reward group 9800807 not fully supported","reward group 9800808 not fully supported","reward group 9800809 not fully supported","reward group 9800810 not fully supported","reward group 9800811 not fully supported","reward group 9800812 not fully supported"],"source_sha256":"fa368c850e43757d488e033c8ff93b5b4b86f27790f2660253c04ed63f5ce10b","pack":"ranking-404301-20261113-release","starts":"2026-11-13T03:35:00+08:00","ends":"2026-11-20T03:35:00+08:00","art_url":"https://d3d7oy0jwbcovx.cloudfront.net/ios-v8-en-1/rotation/event-art/e45636c212565ca4aef33ff931115ec714961ac6128d47ec875a2aca706f013f/4043_banner.png","body":"Earn Event Points in Bridal Competition to unlock the original story chapters. The first chapter opens at 100 EP. Check Score Rewards for the other milestones."},{"id":422701,"name":"Big Fish in Muddy Waters","mode":3,"kind":"ranking","banner":"en/images/event/4227/4227_banner.png","files":[{"path":"en/images/event/4227/4227_banner.png","sha256":"7b507e95dc924b7918cbe8319b86dd02a6509e8f9057817a1cdc1f2ed6ff0b53","bytes":72029},{"path":"en/images/event/4227/4227_top.png","sha256":"7b507e95dc924b7918cbe8319b86dd02a6509e8f9057817a1cdc1f2ed6ff0b53","bytes":72029}],"quest_count":6,"problems":["missing top_image","reward group 8422701 not fully supported","reward group 8422702 not fully supported","reward group 8422703 not fully supported","reward group 8422704 not fully supported","reward group 8422705 not fully supported","reward group 8422706 not fully supported","reward group 8422707 not fully supported","reward group 8422708 not fully supported","reward group 8422709 not fully supported","reward group 8422710 not fully supported","reward group 8422711 not fully supported","reward group 8422712 not fully supported"],"source_sha256":"fa368c850e43757d488e033c8ff93b5b4b86f27790f2660253c04ed63f5ce10b","pack":"ranking-422701-20261113-release","starts":"2026-11-13T03:35:00+08:00","ends":"2026-11-15T03:35:00+08:00","art_url":"https://d3d7oy0jwbcovx.cloudfront.net/ios-v8-en-1/rotation/event-art/7b507e95dc924b7918cbe8319b86dd02a6509e8f9057817a1cdc1f2ed6ff0b53/4227_banner.png","body":"Play Big Fish in Muddy Waters to compete for the original ranking rewards. Final placement rewards, including equipment for eligible placements, are sent to Gift Box after the event ends."}]$release$::jsonb)
 as r(id integer,name text,pack text,starts timestamptz,ends timestamptz,source_sha256 text,files jsonb,banner text,art_url text,body text);
do $$
begin
 if exists(select 1 from release_ranking_windows r join saomd.ios_content_packs p
  on p.original_content_id=r.id and p.kind='ranking' and p.id<>r.pack
  where p.status='published' and p.enabled and tstzrange(r.starts,r.ends,'[)') && tstzrange(p.starts_at,p.ends_at,'[)'))
 then raise exception 'The release overlaps an existing season of the same event'; end if;
end;
$$;
insert into saomd.event_rotation_art(logical_path,sha256,byte_size)
select r.banner,r.files->0->>'sha256',(r.files->0->>'bytes')::integer from release_ranking_windows r
on conflict (logical_path,sha256) do nothing;
insert into saomd.ios_content_packs(id,revision,kind,original_content_id,source_sha256,min_client_build,max_client_build,status,enabled,starts_at,ends_at,dependencies_verified)
select pack,1,'ranking',id,source_sha256,61067,2147483647,'published',true,starts,ends,true from release_ranking_windows
on conflict (id,revision) do nothing;
insert into saomd.ios_content_pack_files(pack_id,revision,logical_path,byte_size,sha256)
select r.pack,1,f.path,f.bytes,f.sha256 from release_ranking_windows r
cross join lateral jsonb_to_recordset(r.files) f(path text,bytes bigint,sha256 text)
on conflict (pack_id,revision,logical_path) do nothing;
insert into saomd.weapon_scout_windows(client_id,starts_at,ends_at)
values(1555102,'2026-11-13T03:35:00+08:00','2026-11-20T08:00:00+08:00'),(1555103,'2026-11-13T03:35:00+08:00','2026-11-20T08:00:00+08:00')
on conflict (client_id,starts_at) do nothing;
set constraints all immediate;
insert into saomd.notices(rotation_key,title,body_text,category,starts_at,ends_at,published,image_url)
select pack,name,body,'event',starts,ends,true,art_url from release_ranking_windows
on conflict(rotation_key) do nothing;
