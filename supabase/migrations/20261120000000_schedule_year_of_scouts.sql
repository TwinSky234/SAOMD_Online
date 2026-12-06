-- First full week starts Monday, November 23 at 08:00 Singapore time.
-- Only banners with an original image and a validated playable pool are scheduled.
create table saomd.annual_character_scout_windows (
  starts_at timestamptz not null,
  ends_at timestamptz not null check (ends_at > starts_at),
  banner_id text not null references saomd.banners(id),
  primary key (starts_at, banner_id)
);
alter table saomd.annual_character_scout_windows enable row level security;
revoke all on saomd.annual_character_scout_windows from public, anon, authenticated;

with weeks as (
  select n, timestamptz '2026-11-23 00:00:00+00' + n * interval '168 hours' as starts_at,
    case when n = 51 then timestamptz '2027-11-23 00:00:00+00'
         else timestamptz '2026-11-23 00:00:00+00' + (n + 1) * interval '168 hours' end as ends_at
  from generate_series(0, 51) n
), plan as (
  select starts_at, ends_at,
    (array['historical-start-dash-20011-v1',
      'personal-standard-20012-normal-v1','personal-standard-20013-normal-v1',
      'personal-standard-20014-normal-v1'])[1 + n % 4] as start_dash,
    case n % 3 when 0 then 'historical-refreshing-wind-20033-v1'
      when 1 then 'historical-alo-reborn-20023-v1'
      else (array['personal-standard-20043-normal-v1','personal-standard-20041-normal-v1',
        'personal-standard-20042-normal-v1'])[1 + (n / 3) % 3] end as featured,
    case n % 3 when 0 then
      (array['personal-standard-20034-normal-v1','personal-standard-20031-normal-v1',
        'personal-standard-20035-normal-v1','personal-standard-20032-normal-v1',
        'personal-standard-20036-normal-v1','personal-standard-20037-normal-v1',
        'personal-standard-20038-normal-v1'])[1 + (n / 3) % 7]
      when 1 then (array['personal-standard-20021-normal-v1','personal-standard-20022-normal-v1'])[1 + (n / 3) % 2]
      else (array['personal-standard-20041-normal-v1','personal-standard-20042-normal-v1',
        'personal-standard-20043-normal-v1'])[1 + (n / 3) % 3] end as rate_up
  from weeks
)
insert into saomd.annual_character_scout_windows (starts_at,ends_at,banner_id)
select p.starts_at,p.ends_at,id
from plan p cross join lateral unnest(array[p.start_dash,p.featured,p.rate_up]) id;

do $$
begin
  if (select count(*) from saomd.annual_character_scout_windows) <> 156
    or (select count(distinct banner_id) from saomd.annual_character_scout_windows) <> 18
    or exists (
      select 1
      from (select distinct banner_id from saomd.annual_character_scout_windows) scheduled
      join saomd.banners b on b.id=scheduled.banner_id
      left join saomd.scout_rotation_variants v on v.banner_id=b.id
      cross join lateral (
        select count(*) as entries,sum(p.weight) as total_weight
        from saomd.banner_pool p where p.banner_id=b.id
      ) pool
      where not b.registered_live_draw_enabled or b.step_rules is not null or b.draw_options is null
        or pool.entries not between 1 and 4096 or pool.total_weight not between 1 and 2147483647
        or (b.provenance='personal_standard_fallback' and (
          pool.entries is distinct from v.pool_size or pool.total_weight is distinct from v.total_weight
        ))
        or not exists (
          select 1 from saomd.content_source_assets a
          where a.art_file=b.historical_art_file and a.data is not null and a.mime_type='image/png'
            and a.size_bytes between 1 and 4194304 and (v.art_sha256 is null or a.sha256=v.art_sha256)
        )
        or not exists (
          select 1 from saomd.town_promo_catalog t
          where t.source_target_id=b.historical_source_id
            and (exists (select 1 from saomd.scout_archive_urls a where
                  a.archive_path=replace(t.image_path,'images/lottery/','') and a.byte_size between 1 and 4194304)
              or exists (select 1 from saomd.content_assets a
                  where a.path='banner-preview/'||t.image_file and a.active and a.data is not null))
        )
    ) then
    raise exception 'Annual Scout calendar is incomplete or contains an invalid Scout';
  end if;
end $$;

-- Wind uses the Refreshing Wind character window. ALfheim and Halloween
-- also have dedicated website/weapon windows with the exact same dates.
do $$
begin
  if exists (
    select 1 from saomd.weapon_scout_windows
    where starts_at < timestamptz '2027-11-23 00:00:00+00'
      and ends_at > timestamptz '2026-11-23 00:00:00+00'
  ) then
    raise exception 'An existing weapon window overlaps the annual Scout rotation';
  end if;
end $$;
insert into saomd.weapon_scout_windows (client_id,starts_at,ends_at)
select case when banner_id = 'historical-alo-reborn-20023-v1' then 1555102 else 1555103 end,
  starts_at,ends_at
from saomd.annual_character_scout_windows
where banner_id in ('historical-alo-reborn-20023-v1','personal-standard-20041-normal-v1',
  'personal-standard-20042-normal-v1','personal-standard-20043-normal-v1')
group by 1,2,3;

-- Keep the prior recurring schedule available when the annual calendar ends.
alter function saomd.refresh_restored_scout_rotation() rename to refresh_previous_scout_rotation;

create function saomd.refresh_restored_scout_rotation()
returns void language plpgsql set search_path = '' as $$
declare
  now_time timestamptz := statement_timestamp();
  calendar_start constant timestamptz := '2026-11-23 00:00:00+00';
  calendar_end constant timestamptz := '2027-11-23 00:00:00+00';
  step_anchor constant timestamptz := '2026-11-26 00:00:00+00';
  step_banner constant text := 'personal-stepup-archive-21181-v3';
  slot_start timestamptz;
  step_week integer;
  step_start timestamptz;
  step_end timestamptz;
begin
  if now_time >= calendar_end then
    perform saomd.refresh_previous_scout_rotation();
    return;
  end if;
  if not pg_catalog.pg_try_advisory_xact_lock(31761,1) then return; end if;

  -- Pre-stage the first week immediately and each rollover up to 15 minutes
  -- early. Banners repeated later keep only the nearest window in the live table.
  select max(w.starts_at) into slot_start
  from saomd.annual_character_scout_windows w
  where w.starts_at <= greatest(calendar_start,now_time + interval '15 minutes')
    and w.ends_at > now_time;

  update saomd.banners b
    set active = true, starts_at = w.starts_at, ends_at = w.ends_at
  from saomd.annual_character_scout_windows w
  where w.starts_at = slot_start and w.banner_id = b.id
    and (b.starts_at,b.ends_at) is distinct from (w.starts_at,w.ends_at)
    and (b.ends_at is null or b.ends_at <= w.starts_at)
    and b.registered_live_draw_enabled and b.step_rules is null and b.draw_options is not null
    and (
      b.provenance = 'historical_verified'
      and exists (select 1 from saomd.banner_pool p where p.banner_id=b.id and p.weight>0)
      or b.provenance = 'personal_standard_fallback' and exists (
        select 1 from saomd.scout_rotation_variants v
        join saomd.content_source_assets a on a.art_file=b.historical_art_file and a.sha256=v.art_sha256
        where v.banner_id=b.id and exists (
          select 1 from saomd.banner_pool p where p.banner_id=b.id
          having count(*)=v.pool_size and sum(p.weight)=v.total_weight
        )
      )
    );

  insert into saomd.notices (rotation_key,title,body_text,category,starts_at,ends_at,published,image_url)
  select 'annual-scout-2026:' || b.id || ':' || extract(epoch from w.starts_at)::bigint,
    b.name,
    case when b.provenance='personal_standard_fallback' then b.rules_note
      else 'Open Scout for the featured characters, prices and draw rates.' end,
    'event',w.starts_at,w.ends_at,true,
    coalesce(saomd.unique_scout_archive_art(b.historical_art_file),
      'https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-content/asset?path=banner-preview%2F' || b.historical_art_file)
  from saomd.annual_character_scout_windows w
  join saomd.banners b on b.id=w.banner_id and (b.starts_at,b.ends_at)=(w.starts_at,w.ends_at)
  where w.starts_at=slot_start and b.active and b.registered_live_draw_enabled
  on conflict (rotation_key) do nothing;

  -- Retain the existing step-up cadence without overwriting normal banners.
  if now_time + interval '15 minutes' >= step_anchor then
    step_week := floor(extract(epoch from now_time+interval '15 minutes'-step_anchor)/604800)::integer;
    if step_week % 3 = 2 then
      step_start := step_anchor + step_week * interval '168 hours';
      step_end := step_start + interval '168 hours';
      update saomd.banners b set starts_at=step_start,ends_at=step_end
      where b.id=step_banner and b.active and b.registered_live_draw_enabled and b.step_rules is not null
        and (b.starts_at,b.ends_at) is distinct from (step_start,step_end)
        and exists (select 1 from saomd.content_assets
            where path='banner-preview/21181_scout_top_s.png' and active and data is not null);
      insert into saomd.notices (rotation_key,title,body_text,category,starts_at,ends_at,published,image_url)
      select b.id || ':' || step_week,b.name,'Open Scout for the featured characters, prices and draw rates.',
        'event',step_start,step_end,true,
        'https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-content/asset?path=banner-preview%2F21181_scout_top_s.png'
      from saomd.banners b where b.id=step_banner and (b.starts_at,b.ends_at)=(step_start,step_end)
      on conflict (rotation_key) do nothing;
    end if;
  end if;
end $$;
revoke all on function saomd.refresh_restored_scout_rotation() from public, anon, authenticated, service_role;

select saomd.refresh_restored_scout_rotation();
