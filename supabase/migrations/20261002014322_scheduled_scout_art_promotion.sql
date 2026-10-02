create table if not exists saomd.content_source_assets (
  art_file text primary key
    check (art_file ~ '^[A-Za-z0-9._-]+[.]png$'),
  sha256 text not null
    check (sha256 ~ '^[0-9a-f]{64}$'),
  size_bytes integer not null
    check (size_bytes > 0 and size_bytes <= 8388608),
  mime_type text not null default 'image/png'
    check (mime_type = 'image/png'),
  data bytea not null,
  source_archive text,
  source_entry text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (octet_length(data) = size_bytes),
  check (substring(data from 1 for 8) = decode('89504e470d0a1a0a','hex'))
);

alter table saomd.content_source_assets enable row level security;
revoke all on table saomd.content_source_assets from anon, authenticated;

create table if not exists saomd.content_asset_schedule_status (
  banner_id text primary key references saomd.banners(id) on delete cascade,
  art_file text not null,
  status text not null check (status in ('ready','missing-source','inactive')),
  manifest_path text,
  source_sha256 text,
  manifest_revision bigint,
  checked_at timestamptz not null default now()
);

alter table saomd.content_asset_schedule_status enable row level security;
revoke all on table saomd.content_asset_schedule_status from anon, authenticated;

create sequence if not exists saomd.content_manifest_revision_seq as bigint minvalue 1;

select setval(
  'saomd.content_manifest_revision_seq',
  greatest((select coalesce(max(revision),1) from saomd.content_assets),1),
  true
);

insert into saomd.content_source_assets(
  art_file,sha256,size_bytes,mime_type,data,source_archive,source_entry
)
select
  regexp_replace(path,'^banner-preview/',''),
  sha256,size_bytes,mime_type,data,
  'p4.25-seeded-content-assets',
  path
from saomd.content_assets
where path ~ '^banner-preview/[A-Za-z0-9._-]+[.]png$'
  and data is not null
on conflict (art_file) do update
set sha256=excluded.sha256,
    size_bytes=excluded.size_bytes,
    mime_type=excluded.mime_type,
    data=excluded.data,
    source_archive=coalesce(saomd.content_source_assets.source_archive,excluded.source_archive),
    source_entry=coalesce(saomd.content_source_assets.source_entry,excluded.source_entry),
    updated_at=now();

create or replace function saomd.sync_scheduled_banner_art(p_banner_id text)
returns void
language plpgsql
security invoker
set search_path = ''
as $$
declare
  b saomd.banners%rowtype;
  src saomd.content_source_assets%rowtype;
  current_asset saomd.content_assets%rowtype;
  manifest_path text;
  next_revision bigint;
begin
  select * into b from saomd.banners where id=p_banner_id;
  if not found then return; end if;

  if not b.active
     or b.provenance not in ('historical_verified','personal_standard_fallback')
     or b.starts_at is null
     or b.ends_at is null
     or b.ends_at <= now()
     or b.ends_at <= b.starts_at
     or b.historical_art_file is null
     or b.historical_art_file !~ '^[A-Za-z0-9._-]+[.]png$'
  then
    insert into saomd.content_asset_schedule_status(
      banner_id,art_file,status,manifest_path,source_sha256,manifest_revision,checked_at
    ) values (
      b.id,coalesce(b.historical_art_file,''),'inactive',null,null,null,now()
    )
    on conflict (banner_id) do update
      set art_file=excluded.art_file,status='inactive',manifest_path=null,
          source_sha256=null,manifest_revision=null,checked_at=now();
    return;
  end if;

  manifest_path := 'banner-preview/' || b.historical_art_file;

  select * into src
  from saomd.content_source_assets
  where art_file=b.historical_art_file;

  if not found then
    insert into saomd.content_asset_schedule_status(
      banner_id,art_file,status,manifest_path,source_sha256,manifest_revision,checked_at
    ) values (
      b.id,b.historical_art_file,'missing-source',manifest_path,null,null,now()
    )
    on conflict (banner_id) do update
      set art_file=excluded.art_file,status='missing-source',
          manifest_path=excluded.manifest_path,source_sha256=null,
          manifest_revision=null,checked_at=now();
    return;
  end if;

  select * into current_asset
  from saomd.content_assets
  where path=manifest_path;

  if not found
     or current_asset.sha256 <> src.sha256
     or current_asset.size_bytes <> src.size_bytes
     or current_asset.mime_type <> src.mime_type
     or current_asset.data is null
     or not current_asset.active
  then
    next_revision := nextval('saomd.content_manifest_revision_seq');
    insert into saomd.content_assets(
      path,sha256,size_bytes,mime_type,revision,active,data,updated_at
    ) values (
      manifest_path,src.sha256,src.size_bytes,src.mime_type,next_revision,true,src.data,now()
    )
    on conflict (path) do update
      set sha256=excluded.sha256,size_bytes=excluded.size_bytes,
          mime_type=excluded.mime_type,revision=excluded.revision,
          active=true,data=excluded.data,updated_at=now();
  else
    next_revision := current_asset.revision;
  end if;

  insert into saomd.content_asset_schedule_status(
    banner_id,art_file,status,manifest_path,source_sha256,manifest_revision,checked_at
  ) values (
    b.id,b.historical_art_file,'ready',manifest_path,src.sha256,next_revision,now()
  )
  on conflict (banner_id) do update
    set art_file=excluded.art_file,status='ready',
        manifest_path=excluded.manifest_path,source_sha256=excluded.source_sha256,
        manifest_revision=excluded.manifest_revision,checked_at=now();
end
$$;

revoke all on function saomd.sync_scheduled_banner_art(text) from public, anon, authenticated;

create or replace function saomd.trg_sync_scheduled_banner_art()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  perform saomd.sync_scheduled_banner_art(new.id);
  return new;
end
$$;

revoke all on function saomd.trg_sync_scheduled_banner_art() from public, anon, authenticated;

drop trigger if exists sync_scheduled_banner_art on saomd.banners;
create trigger sync_scheduled_banner_art
after insert or update of active,provenance,historical_art_file,starts_at,ends_at,draw_options,step_rules
on saomd.banners
for each row execute function saomd.trg_sync_scheduled_banner_art();

create or replace function saomd.trg_promote_source_art()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
declare
  r record;
begin
  for r in
    select id from saomd.banners
    where historical_art_file=new.art_file
      and starts_at is not null
      and ends_at is not null
  loop
    perform saomd.sync_scheduled_banner_art(r.id);
  end loop;
  return new;
end
$$;

revoke all on function saomd.trg_promote_source_art() from public, anon, authenticated;

drop trigger if exists promote_source_art on saomd.content_source_assets;
create trigger promote_source_art
after insert or update of sha256,size_bytes,mime_type,data
on saomd.content_source_assets
for each row execute function saomd.trg_promote_source_art();

do $$
declare r record;
begin
  for r in
    select id from saomd.banners
    where starts_at is not null and ends_at is not null
  loop
    perform saomd.sync_scheduled_banner_art(r.id);
  end loop;
end
$$;
