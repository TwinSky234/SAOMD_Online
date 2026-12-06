-- Apply after stage_restored_weapon_step_up_windows.sql for build 61106.
begin;

create temporary table restored_weapon_step_up_windows(
  client_id integer primary key, banner_id text not null unique, title text not null,
  archive_path text not null, starts_at timestamptz not null, ends_at timestamptz not null,
  featured integer[] not null, posters jsonb not null
) on commit drop;

insert into restored_weapon_step_up_windows values
 (1710551,'archived-step-up-weapons-10551-v1','White Christmas Footsteps in the Snow Weapons Step-Up','055/10551_weapon_top_s.png',
  '2026-12-28 08:00:00+08','2027-01-04 08:00:00+08',array[1800364,1300564,1100994,1100984],
  '[{"path":"055/10551_weapon_top_s.png","sha256":"d4be7d6a2631b24c2570c4063da2b43cf5bcba1b8061a983f30e4b076f1f5175","bytes":251146}]'),
 (1711211,'archived-step-up-weapons-11211-v1','The Snowy Gunners Weapons Step-Up','121/11211_weapon_top_s.png',
  '2027-01-04 08:00:00+08','2027-01-11 08:00:00+08',array[1600364,4000094],
  '[{"path":"121/11211_weapon_top_s.png","sha256":"dfd052f69571f29be6c181f262e64e9121921ecca423f8b247aa2ad9aac024fd","bytes":240192}]'),
 (1711201,'archived-step-up-weapons-11201-v1','Pure-Hearted Novice Trainee Weapons Step-Up','120/11201_weapon_top_s.png',
  '2027-01-11 08:00:00+08','2027-01-18 08:00:00+08',array[1101574,1101584],
  '[{"path":"120/11201_weapon_top_s.png","sha256":"07b72e14529f4d16c49ae84176cad660f1a6ce8668204383be59ab912631c249","bytes":213705}]'),
 (1715361,'archived-step-up-weapons-15361-v1','Nostalgic Memories -GGO- Weapons Step-Up','536/15361_weapon_top_s.png',
  '2027-01-18 08:00:00+08','2027-01-25 08:00:00+08',array[1600524],
  '[{"path":"536/15361_weapon_top_s.png","sha256":"926efbd1c93f715aca1e444d4db6aa355b66f1fd66f4a037e39f48f7159e812f","bytes":204584}]'),
 (1713291,'archived-step-up-weapons-13291-v1','Hero Rises Highflying Prayer Weapons Step-Up','329/13291_weapon_top_s.png',
  '2027-01-25 08:00:00+08','2027-02-01 08:00:00+08',array[1200654,1301224,1102284,1102274],
  '[{"path":"329/13291_weapon_top_s.png","sha256":"cf8baeec043e2fb22ef7f3e3bb019d4055e4a0c09cbdaadac1a94fd25c6cfa13","bytes":219227}]');

do $guard$
begin
  if exists (
    select 1 from restored_weapon_step_up_windows w
    cross join lateral jsonb_to_recordset(w.posters) p(path text,sha256 text,bytes integer)
    where not exists (select 1 from saomd.scout_archive_urls a
       where (a.archive_path,a.sha256,a.byte_size)=(p.path,p.sha256,p.bytes))
  ) or exists (
    select 1 from restored_weapon_step_up_windows w
    cross join lateral unnest(w.featured) gear(id)
    where not exists (select 1 from saomd.master_records m join saomd.asset_sources s on s.name=m.source_name
      where m.source_name='equipment' and m.collection='equipments' and m.record_key=gear.id::text
        and s.source_sha256='749cbd7d70ebc7ef56fe14c96f72568172d4b809cd09448dbe1a1dba066c7feb'
        and m.payload->>'rarity'='4' and m.payload->>'category'='1')
  ) then raise exception 'Original Weapon Step-Up artwork or featured gear is missing'; end if;
  if exists (
    select 1 from restored_weapon_step_up_windows w
    join saomd.website_weapon_scout_catalog c on c.client_id=w.client_id or c.id=w.banner_id
    where (c.client_id,c.id,c.name,c.archive_path) is distinct from (w.client_id,w.banner_id,w.title,w.archive_path)
  ) or exists (
    select 1 from restored_weapon_step_up_windows w join saomd.weapon_scout_windows a on a.client_id=w.client_id
      and tstzrange(a.starts_at,a.ends_at,'[)')&&tstzrange(w.starts_at,w.ends_at,'[)')
    where (a.starts_at,a.ends_at) is distinct from (w.starts_at,w.ends_at)
  ) or exists (
    select 1 from restored_weapon_step_up_windows w join saomd.weapon_scout_windows a
      on a.client_id between 1710000 and 1799999 and a.client_id<>w.client_id
      and tstzrange(a.starts_at,a.ends_at,'[)')&&tstzrange(w.starts_at,w.ends_at,'[)')
  ) or exists (
    select 1 from restored_weapon_step_up_windows w join restored_weapon_step_up_windows other
      on w.client_id<other.client_id
      and tstzrange(w.starts_at,w.ends_at,'[)')&&tstzrange(other.starts_at,other.ends_at,'[)')
  ) then raise exception 'A Weapon Step-Up publication conflicts with a scheduled campaign'; end if;
end
$guard$;

insert into saomd.website_weapon_scout_catalog (client_id,id,name,archive_path)
select client_id,banner_id,title,archive_path from restored_weapon_step_up_windows
on conflict (client_id) do nothing;

insert into saomd.weapon_scout_windows (client_id,starts_at,ends_at)
select client_id,starts_at,ends_at from restored_weapon_step_up_windows
on conflict (client_id,starts_at) do nothing;

set constraints all immediate;
select title,starts_at at time zone 'Asia/Singapore' starts_sgt,ends_at at time zone 'Asia/Singapore' ends_sgt,
       cardinality(featured) featured_r4
from restored_weapon_step_up_windows order by starts_at;

commit;
