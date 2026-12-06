create function saomd.extend_scheduled_event_builds()
returns trigger language plpgsql set search_path = '' as $$
begin
  new.max_client_build := 2147483647;
  return new;
end;
$$;

create trigger ios_scheduled_event_builds
before insert or update of kind, status, enabled, dependencies_verified, max_client_build, ends_at
on saomd.ios_content_packs
for each row
when (new.kind in ('event', 'ranking') and new.status = 'published'
  and new.enabled and new.dependencies_verified and new.ends_at > now())
execute function saomd.extend_scheduled_event_builds();

update saomd.ios_content_packs
set max_client_build = 2147483647
where kind in ('event', 'ranking') and status = 'published'
  and enabled and dependencies_verified and ends_at > now()
  and max_client_build <> 2147483647;
