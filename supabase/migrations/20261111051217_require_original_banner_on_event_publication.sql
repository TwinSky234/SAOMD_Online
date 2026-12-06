create function saomd.require_published_event_banner()
returns trigger language plpgsql set search_path = '' as $$
begin
  if not exists (
    select 1 from saomd.ios_content_packs p
    where p.id = new.id and p.revision = new.revision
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
    join saomd.ios_content_pack_files f on f.pack_id = p.id and f.revision = p.revision
      and f.logical_path = 'en/' || (m.payload->>'banner_image')
    join saomd.content_assets a on a.sha256 = f.sha256 and a.size_bytes = f.byte_size
      and a.active and a.data is not null and a.mime_type = 'image/png'
      and a.path ~ '^banner-preview/[A-Za-z0-9._-]+[.]png$'
    where p.id = new.id and p.revision = new.revision
      and pg_catalog.octet_length(a.data) = f.byte_size
      and pg_catalog.encode(pg_catalog.sha256(a.data), 'hex') = f.sha256
  ) then
    raise exception 'Event pack % revision % requires its verified original public banner', new.id, new.revision
      using errcode = 'check_violation', hint = 'Publish the staged revision with tools/publish_ios_event.py.';
  end if;
  return null;
end;
$$;

create constraint trigger ios_event_publication_banner
after insert or update of kind, original_content_id, status, enabled, dependencies_verified
on saomd.ios_content_packs
deferrable initially deferred
for each row
when (new.kind in ('event', 'ranking') and new.status = 'published'
  and new.enabled and new.dependencies_verified)
execute function saomd.require_published_event_banner();
