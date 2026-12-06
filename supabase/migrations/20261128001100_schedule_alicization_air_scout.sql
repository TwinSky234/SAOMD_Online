-- The original Alicization Goes on the Air artwork lists these nine characters.
do $guard$
begin
  if not exists (
    select 1 from saomd.scout_archive_urls a
    where (a.archive_path,a.sha256,a.byte_size)=
      ('047/20471_scout_banner.png','eb7a3e18bcd9a2a818e3bd0f700ce6430ad1902f7f6a071fcd714da9077d245d',108000)
  ) or not exists (
    select 1 from saomd.content_source_assets a
    where (a.art_file,a.sha256) = ('20471_scout_top_s.png','aea0a68a772d0553edf7b5b8ad63fad8f06f4d326bb3c3b075e42670703f500f')
      and a.mime_type='image/png' and octet_length(a.data)=275664
  ) or not exists (
    select 1 from saomd.banners b
    where b.id='personal-standard-20471-normal-v1' and b.historical_source_id=20471
      and b.historical_art_file='20471_scout_top_s.png' and b.provenance='personal_standard_fallback'
      and b.draw_options is not null and b.step_rules is null and not b.registered_live_draw_enabled
  ) or exists (
    select 1 from unnest(array[25004,15001,14008,24019,14017,24042,14016,24044,24035]) f(id)
    where not exists (
      select 1 from saomd.banner_pool p join saomd.characters c on c.id=p.character_id
      where p.banner_id='personal-standard-20471-normal-v1' and p.character_id=f.id and p.weight>0
    )
  ) then raise exception 'Alicization Goes on the Air featured roster or original artwork is missing'; end if;
end;
$guard$;

update saomd.banners
set name='Alicization Goes on the Air',registered_live_draw_enabled=true,active=false,starts_at=null,ends_at=null,
  rules_note='Rates reconstructed for this release. The verified featured characters appear in Scout Details and Skill Trial.',
  draw_options=draw_options||jsonb_build_object(
    'revision',coalesce((draw_options->>'revision')::integer,0)+1,
    'featured_character_ids',jsonb_build_array(25004,15001,14008,24019,14017,24042,14016,24044,24035))
where id='personal-standard-20471-normal-v1';

insert into saomd.scout_rotation_variants(week_slot,banner_id,art_sha256,pool_size,total_weight)
select 1054,banner_id,'aea0a68a772d0553edf7b5b8ad63fad8f06f4d326bb3c3b075e42670703f500f',count(*)::integer,sum(weight)
from saomd.banner_pool where banner_id='personal-standard-20471-normal-v1' group by banner_id;

insert into saomd.annual_character_scout_windows(starts_at,ends_at,banner_id)
 values ('2026-12-07 08:00:00+08','2026-12-14 08:00:00+08','personal-standard-20471-normal-v1');
