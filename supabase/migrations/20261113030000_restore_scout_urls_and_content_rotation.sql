create table saomd.scout_archive_urls (
  archive_path text primary key check (
    archive_path ~ '^(?:[A-Za-z0-9_.-]+/)*[A-Za-z0-9_.-]+[.]png$'
    and archive_path !~ '(^|/)[.]{1,2}(/|$)'
  ),
  sha256 text not null check (sha256 ~ '^[a-f0-9]{64}$'),
  byte_size integer not null check (byte_size between 8 and 8388608),
  origin text not null check (origin in ('database', 'storage')),
  location text not null check (
    (origin = 'database' and location ~ '^[A-Za-z0-9_.-]+[.]png$')
    or (origin = 'storage' and location ~ (
      '^lottery/' || sha256 || '/(?:[A-Za-z0-9_.-]+/)*[A-Za-z0-9_.-]+[.]png$'
    ) and location !~ '(^|/)[.]{1,2}(/|$)')
  ),
  url text generated always as (
    'https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-content/archive?path='
    || replace(archive_path, '/', '%2F') || '&sha256=' || sha256
  ) stored
);
alter table saomd.scout_archive_urls enable row level security;
revoke all on saomd.scout_archive_urls from public, anon, authenticated;

-- Static copies of the exact banners in the installed resource manifest.
create table saomd.event_rotation_art (
  logical_path text not null check (logical_path ~ '^en/images/event/[0-9]+/[A-Za-z0-9_.-]+[.]png$'),
  sha256 text not null check (sha256 ~ '^[a-f0-9]{64}$'),
  byte_size integer not null check (byte_size between 8 and 8388608),
  primary key (logical_path, sha256)
);
alter table saomd.event_rotation_art enable row level security;
revoke all on saomd.event_rotation_art from public, anon, authenticated;

create or replace function saomd.require_published_event_banner()
returns trigger language plpgsql set search_path = '' as $$
begin
  if not exists (
    select 1 from saomd.ios_content_packs p
    where (p.id,p.revision) = (new.id,new.revision)
      and p.kind in ('event', 'ranking') and p.status = 'published'
      and p.enabled and p.dependencies_verified
  ) then
    return null;
  end if;

  if not exists (
    select 1
    from saomd.ios_content_packs p
    join saomd.master_records m on m.source_name = 'event' and m.collection = 'items'
      and m.record_key = p.original_content_id::text
    join saomd.ios_content_pack_files f on (f.pack_id,f.revision) = (p.id,p.revision)
      and f.logical_path = 'en/' || (m.payload->>'banner_image')
    where (p.id,p.revision) = (new.id,new.revision)
      and (exists (
        select 1 from saomd.event_rotation_art cdn
        where (cdn.logical_path,cdn.sha256,cdn.byte_size) = (f.logical_path,f.sha256,f.byte_size)
      ) or exists (
        select 1 from saomd.content_assets a
        where a.sha256 = f.sha256 and a.size_bytes = f.byte_size
          and a.active and a.data is not null and a.mime_type = 'image/png'
          and a.path ~ '^banner-preview/[A-Za-z0-9._-]+[.]png$'
          and pg_catalog.octet_length(a.data) = f.byte_size
          and pg_catalog.encode(pg_catalog.sha256(a.data), 'hex') = f.sha256
      ))
  ) then
    raise exception 'Event pack % revision % requires its verified original public banner', new.id, new.revision
      using errcode = 'check_violation';
  end if;
  return null;
end;
$$;

alter table saomd.notices add column rotation_key text unique;

create function saomd.refresh_restored_scout_rotation()
returns void language plpgsql set search_path = '' as $$
declare
  anchor constant timestamptz := '2026-11-26 00:00:00+00';
  at_time timestamptz := statement_timestamp() + interval '15 minutes';
  week_number integer;
  week_start timestamptz;
  week_end timestamptz;
  normal_id text;
  step_id constant text := 'personal-stepup-archive-21181-v3';
  scout record;
begin
  if at_time < anchor then
    return;
  end if;
  if not pg_catalog.pg_try_advisory_xact_lock(31761, 1) then
    return;
  end if;

  week_number := floor(extract(epoch from at_time - anchor) / 604800)::integer;
  week_start := anchor + week_number * interval '168 hours';
  week_end := week_start + interval '168 hours';
  normal_id := (array['historical-refreshing-wind-20033-v1',
                      'historical-start-dash-20011-v1',
                      'historical-alo-reborn-20023-v1'])[1 + week_number % 3];

  update saomd.banners b set active = true, starts_at = week_start, ends_at = week_end
  where b.id = normal_id and b.provenance = 'historical_verified'
    and b.registered_live_draw_enabled and b.draw_options is not null and b.step_rules is null
    and exists (select 1 from saomd.banner_pool p where p.banner_id = b.id and p.weight > 0)
    and exists (select 1 from saomd.content_source_assets a where a.art_file = b.historical_art_file)
    and (b.starts_at,b.ends_at) is distinct from (week_start,week_end);

  if week_number % 3 = 2 then
    update saomd.banners b set starts_at = week_start, ends_at = week_end
    where b.id = step_id and b.active and b.registered_live_draw_enabled and b.step_rules is not null
      and exists (select 1 from saomd.content_assets
        where path = 'banner-preview/21181_scout_top_s.png' and active and data is not null)
      and (b.starts_at,b.ends_at) is distinct from (week_start,week_end);
  end if;

  for scout in
    select b.id, b.name, a.path
    from saomd.banners b
    join saomd.content_assets a on a.path = 'banner-preview/' ||
      case when b.id = step_id then '21181_scout_top_s.png' else b.historical_art_file end
    where b.id in (normal_id, step_id) and b.active and b.registered_live_draw_enabled
      and (b.starts_at,b.ends_at) = (week_start,week_end) and a.active and a.data is not null
  loop
    insert into saomd.notices (rotation_key,title,body_text,category,starts_at,ends_at,published,image_url)
    values (
      scout.id || ':' || week_number, scout.name,
      'Open Scout for the featured characters, prices, and draw rates.', 'event',
      week_start, week_end, true,
      'https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-content/asset?path=' ||
      replace(scout.path,'/','%2F')
    ) on conflict (rotation_key) do nothing;
  end loop;
end;
$$;
revoke all on function saomd.refresh_restored_scout_rotation() from public, anon, authenticated, service_role;

create table saomd.ranking_rotation_finalized (
  pack_id text not null,
  revision bigint not null,
  finalized_at timestamptz not null default statement_timestamp(),
  primary key (pack_id, revision),
  foreign key (pack_id, revision) references saomd.ios_content_packs(id, revision)
);
alter table saomd.ranking_rotation_finalized enable row level security;
revoke all on saomd.ranking_rotation_finalized from public, anon, authenticated;

create function saomd.award_closed_rotation_rankings()
returns void language plpgsql set search_path = '' as $$
declare
  pack record;
begin
  for pack in
    select p.id,p.revision,p.original_content_id
    from saomd.ios_content_packs p
    where p.kind = 'ranking' and p.status = 'published' and p.enabled and p.dependencies_verified
      and p.source_sha256 = 'fa368c850e43757d488e033c8ff93b5b4b86f27790f2660253c04ed63f5ce10b'
      and p.ends_at <= statement_timestamp()
      and p.id <> 'ranking-os-episode-0-pilot'
      and not exists (select 1 from saomd.ranking_rotation_finalized f
        where (f.pack_id,f.revision) = (p.id,p.revision))
    order by p.id,p.revision
    for update of p skip locked
  loop
    with placements as (
      select s.player_id, r.local_id, r.reward_group_id,
        count(*) over (partition by s.player_id) as matching_brackets
      from saomd.ranking_event_standings s
      join saomd.master_records m on m.source_name = 'event_ranking_reward'
        and m.collection = 'items' and m.record_key = pack.original_content_id::text
      join saomd.asset_sources a on a.name = m.source_name
        and a.source_sha256 = '192ceee623558699d5e64450cf87eb2338657b25c2f556dec96e665d9abe53ed'
      cross join lateral jsonb_to_recordset(m.payload->'rewards') as r(
        local_id integer, event_id integer, reward_group_id bigint, f003 integer,
        minimum_required_rank integer, maximum_required_rank integer
      )
      where (s.pack_id,s.revision) = (pack.id,pack.revision)
        and r.event_id = pack.original_content_id and r.f003 = 3
        and s.place between r.minimum_required_rank and r.maximum_required_rank
    )
    insert into saomd.gifts (player_id,source_key,reason_id,reward_type,reward_id,amount)
    select p.player_id,
      'ranking:' || pack.id || ':' || pack.revision || ':place:' || p.local_id || ':' || c.content_id,
      4001,c.reward_type,c.reward_id,c.amount
    from placements p
    join saomd.master_records m on m.source_name = 'reward_content'
      and m.collection = 'items' and m.payload->>'group_id' = p.reward_group_id::text
    join saomd.asset_sources a on a.name = m.source_name
      and a.source_sha256 = '16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf'
    cross join lateral jsonb_to_recordset(m.payload->'contents') as c(
      content_id bigint, reward_type smallint, reward_id bigint, amount bigint
    )
    where p.matching_brackets = 1 and c.reward_type in (1,3,4,101)
      and c.content_id between 1 and 4294967295
      and c.reward_id between 0 and 4294967295 and c.amount between 1 and 2147483647
    on conflict (player_id,source_key) do nothing;

    insert into saomd.ranking_rotation_finalized (pack_id,revision) values (pack.id,pack.revision)
    on conflict (pack_id,revision) do nothing;
  end loop;
end;
$$;
revoke all on function saomd.award_closed_rotation_rankings() from public, anon, authenticated, service_role;
