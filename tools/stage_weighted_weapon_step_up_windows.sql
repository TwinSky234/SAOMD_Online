-- Apply after stage_restored_weapon_step_up_windows.sql for build 61106.
-- Under Sunny Skies has the exact guaranteed featured blade. The older five R4s
-- are a reconstruction from earlier Weapon Step-Ups 11181, 11211, 11301 and 11591.
-- Anniversary uses the two covers of one finite track. The four upper pictured
-- weapons receive twice the 40-basis-point reconstructed base weight of each
-- of the six lower pictured weapons. Its 150-diamond first 11x is reconstructed.
begin;

create temporary table restored_weapon_step_up_windows(
  client_id integer primary key, banner_id text not null unique, title text not null,
  archive_path text not null, starts_at timestamptz not null, ends_at timestamptz not null,
  pool integer[] not null, posters jsonb not null
) on commit drop;

insert into restored_weapon_step_up_windows values
 (1712791,'archived-step-up-weapons-12791-v1','Under Sunny Skies Weapons Step-Up','279/12791_weapon_top_s.png',
  '2027-06-07 08:00:00+08','2027-06-14 08:00:00+08',array[1102354,1101554,1101564,1600364,1300854,1400764],
  '[{"path":"279/12791_weapon_top_s.png","sha256":"dc6e6ba7613d54862fb40712e577d15d793c33053fc7e83baf8d4dbe139c2058","bytes":206360}]'),
 (1710381,'archived-step-up-weapons-10381-v1','1st Anniversary Weapons Step-Up','038/10381_weapon_top_s.png',
  '2027-08-30 08:00:00+08','2027-09-06 08:00:00+08',array[1700304,1100874,1200254,1300514,1400324,1300364,1100614,1500374,1900024,1200164],
  '[{"path":"038/10381_weapon_top_s.png","sha256":"f6cf9a1e7699691fb99f7454eef8abc8428f08bf9d842b91d0ff5a510cb0151d","bytes":268070},{"path":"038/10382_weapon_top_s.png","sha256":"85e6a865c7647774a67a3a5ad8455ab4afff0d0e2f5e415a7ed9c0c015845831","bytes":272209}]');

do $guard$
begin
  if exists (
    select 1 from restored_weapon_step_up_windows w
    cross join lateral jsonb_to_recordset(w.posters) p(path text,sha256 text,bytes integer)
    where not exists (select 1 from saomd.scout_archive_urls a
       where (a.archive_path,a.sha256,a.byte_size)=(p.path,p.sha256,p.bytes))
  ) or exists (
    select 1 from restored_weapon_step_up_windows w
    cross join lateral unnest(w.pool) gear(id)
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
       cardinality(pool) total_r4
from restored_weapon_step_up_windows order by starts_at;

commit;
