-- Build 61106 recognizes these original Weapon Step-Up campaigns and price quotes.
-- The Accelerating Reality's two covers share a single per-window purchase ladder.
begin;

create temporary table restored_weapon_step_up_windows(
  client_id integer primary key, banner_id text not null unique, title text not null,
  archive_path text not null, starts_at timestamptz not null, ends_at timestamptz not null,
  featured integer[] not null, posters jsonb not null
) on commit drop;

insert into restored_weapon_step_up_windows values
 (1711181,'archived-step-up-weapons-11181-v1','Promised Sword Weapons Step-Up','118/11181_weapon_top_s.png',
  '2026-12-07 08:00:00+08','2026-12-14 08:00:00+08',array[1101554,1101564],
  '[{"path":"118/11181_weapon_top_s.png","sha256":"24de591e39253934c98782c41ffa93ab2ac3353221226266526eaf3986818a12","bytes":223433}]'),
 (1710132,'archived-step-up-weapons-10132-v1','The Accelerating Reality Weapons Step-Up','013/10132_weapon_top_s.png',
  '2026-12-14 08:00:00+08','2026-12-21 08:00:00+08',array[1100514,1300254,1600214,1400344,1500324],
  '[{"path":"013/10132_weapon_top_s.png","sha256":"793c91944da644687d7241523f551db49574abd8e499248a7ad2273e0ca5dbcf","bytes":222291},{"path":"013/10134_weapon_top_s.png","sha256":"d15332dbd113795e2ece018ed42e8a19bb632644122d8c4ec7beb9cb092d0adc","bytes":222818}]'),
 (1711301,'archived-step-up-weapons-11301-v1','Eternal Singing Voice Weapons Step-Up','130/11301_weapon_top_s.png',
  '2026-12-21 08:00:00+08','2026-12-28 08:00:00+08',array[1300854,1101704,1101714],
  '[{"path":"130/11301_weapon_top_s.png","sha256":"55983127bb1e386ac6156698fe5445bc3e77dd5d006aa19bc7c1dac49efae780","bytes":219781}]'),
 (1711591,'archived-step-up-weapons-11591-v1','Hand in Hand Children''s Day Weapons Step-Up','159/11591_weapon_top_s.png',
  '2027-05-03 08:00:00+08','2027-05-10 08:00:00+08',array[1400764,1101974],
  '[{"path":"159/11591_weapon_top_s.png","sha256":"65d7f026f45f26cf37d2dc8f034ec2a5eca214dd53412a9dfb27657c47949829","bytes":246187}]');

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
  ) then raise exception 'A Weapon Step-Up publication conflicts with a scheduled campaign'; end if;
end
$guard$;

alter table saomd.weapon_scout_windows
  drop constraint weapon_scout_windows_client_id_check,
  add constraint weapon_scout_windows_client_id_check
    check (client_id in (1555102,1555103) or client_id between 1610000 and 1799999);

create index if not exists weapon_scout_step_window_progress
  on saomd.weapon_scout_draws(player_id, (request->>'catalog_digest'), (request->'step_up'->>'window_start'))
  where request ? 'step_up';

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
