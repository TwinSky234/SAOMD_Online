-- Publish only after the Scout runtime and exact artwork have been verified.
do $publish$
declare
  expected text[] := ARRAY['shop-crystal-scout-30012','shop-crystal-scout-30013','shop-crystal-scout-30098'];
  matches integer;
begin
  update saomd.ios_content_packs p set status='published',enabled=true
    where p.id=any(expected) and p.revision=1 and p.kind='scout'
    and p.min_client_build=61114 and p.dependencies_verified and cardinality(p.dependencies)=0
    and p.starts_at>now() and p.ends_at>p.starts_at
    and (p.status='draft' and not p.enabled or p.status='published' and p.enabled)
    and p.source_sha256='16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf'
    and not exists(select 1 from saomd.ios_content_packs v where v.id=p.id and v.revision>p.revision)
    and exists(select 1 from saomd.ios_content_pack_files f join saomd.scout_archive_urls a
      on ('en/images/lottery/'||a.archive_path,a.sha256,a.byte_size)=(f.logical_path,f.sha256,f.byte_size)
      where (f.pack_id,f.revision)=(p.id,p.revision));
  get diagnostics matches=row_count;
  if matches<>cardinality(expected) then raise exception 'Shop Record Crystal release no longer matches its approved draft'; end if;
end;
$publish$;
