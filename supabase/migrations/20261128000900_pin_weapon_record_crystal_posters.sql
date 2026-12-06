-- The artwork itself is served by the existing verified Scout archive.
alter table saomd.event_weapon_crystal_offers
  add column poster_path text references saomd.scout_archive_urls(archive_path),
  add column poster_sha256 text,
  add constraint event_weapon_crystal_offers_poster_check
    check (num_nonnulls(poster_path,poster_sha256)=0 or
           (num_nonnulls(poster_path,poster_sha256)=2 and poster_sha256 ~ '^[0-9a-f]{64}$'));
