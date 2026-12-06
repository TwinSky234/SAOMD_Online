-- Schedule Series 2 for the existing Fairyland Saga season. The source pack
-- and its original dates, ranking rewards, and artwork remain in place.
begin;

do $stage$
declare
  companion saomd.ios_content_packs%rowtype;
  banner saomd.ios_content_pack_files%rowtype;
  scout_id constant text := 'countdown-ticket-scout-2';
begin
  select p.* into strict companion
  from saomd.ios_content_packs p
  join saomd.master_records event on event.source_name = 'event' and event.collection = 'items'
    and event.record_key = p.original_content_id::text
  where p.id = 'ranking-410501-20270326' and p.original_content_id = 410501
    and p.revision = (select max(newer.revision) from saomd.ios_content_packs newer where newer.id = p.id)
    and p.kind = 'ranking' and p.status = 'published' and p.enabled and p.dependencies_verified
    and p.source_sha256 = 'fa368c850e43757d488e033c8ff93b5b4b86f27790f2660253c04ed63f5ce10b'
    and 61099 between p.min_client_build and p.max_client_build
    and p.starts_at > statement_timestamp()
    and event.payload->>'store_label' = 'Ticket Scout'
  for share of p;

  select f.* into strict banner
  from saomd.ios_content_pack_files f
  join saomd.event_rotation_art a on (a.logical_path, a.byte_size, a.sha256) = (f.logical_path, f.byte_size, f.sha256)
  where (f.pack_id, f.revision) = (companion.id, companion.revision)
    and f.logical_path = 'en/images/event/4105/4105_banner.png'
    and f.byte_size = 91964
    and f.sha256 = 'c17c6225dfefe2ae69f8a7a734c8c603268f00f6ace12f47b081c90d17f5b3af';

  if (select count(*) from saomd.banners
      where id in ('reconstructed-item-scout-60181', 'reconstructed-item-scout-60182', 'reconstructed-item-scout-60183')
        and not active and not registered_live_draw_enabled) <> 3 then
    raise exception 'The three Fairyland Scouts must have reserved receipt IDs';
  end if;

  -- This source hash pins the archived event score master. Draw odds are the
  -- separately documented reconstruction in item_scout_rules.mjs.
  insert into saomd.ios_content_packs
    (id, revision, kind, original_content_id, source_sha256, min_client_build, max_client_build,
     status, enabled, starts_at, ends_at, dependencies_verified, dependencies)
  select scout_id, 1, 'scout', companion.original_content_id, companion.source_sha256, 61099, companion.max_client_build,
         'published', true, companion.starts_at, companion.ends_at, true, array[companion.id]
  where not exists (select 1 from saomd.ios_content_packs p where p.id = scout_id)
  on conflict (id, revision) do nothing;

  if not exists (
    select 1 from saomd.ios_content_packs p
    where p.id = scout_id and p.revision = 1 and p.kind = 'scout' and p.status = 'published'
      and p.enabled and p.dependencies_verified and p.dependencies = array[companion.id]
      and p.original_content_id = companion.original_content_id and p.source_sha256 = companion.source_sha256
      and (p.starts_at, p.ends_at, p.min_client_build, p.max_client_build) =
          (companion.starts_at, companion.ends_at, 61099, companion.max_client_build)
      and not exists (select 1 from saomd.ios_content_packs newer where newer.id = p.id and newer.revision > p.revision)
  ) then
    raise exception 'An incompatible Series 2 Scout schedule already exists';
  end if;

  insert into saomd.ios_content_pack_files (pack_id, revision, logical_path, byte_size, sha256)
  values (scout_id, 1, banner.logical_path, banner.byte_size, banner.sha256)
  on conflict (pack_id, revision, logical_path) do nothing;

  if not exists (
    select 1 from saomd.ios_content_pack_files f
    where (f.pack_id, f.revision, f.logical_path, f.byte_size, f.sha256) =
          (scout_id, 1, banner.logical_path, banner.byte_size, banner.sha256)
  ) then
    raise exception 'The Series 2 Scout artwork does not match Fairyland Saga';
  end if;
end;
$stage$;

select id, revision, original_content_id, starts_at, ends_at, dependencies
from saomd.ios_content_packs
where id = 'countdown-ticket-scout-2' and revision = 1;

commit;
