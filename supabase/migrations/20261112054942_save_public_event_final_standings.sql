create table saomd.public_event_final_standings (
  event_id text not null,
  revision bigint not null,
  kind text not null check (kind in ('ranking', 'pvp')),
  name text not null,
  ends_at timestamptz not null,
  entries jsonb not null check (jsonb_typeof(entries) = 'array'),
  saved_at timestamptz not null default now(),
  primary key (event_id, revision)
);
alter table saomd.public_event_final_standings enable row level security;
revoke all on saomd.public_event_final_standings from public, anon, authenticated, service_role;

create function saomd.save_public_event_final_standings()
returns void language plpgsql set search_path = '' as $$
declare
  pack record;
begin
  for pack in
    select p.id, p.revision, p.original_content_id, p.ends_at
    from saomd.ios_content_packs p
    where p.kind = 'ranking' and p.dependencies_verified and p.ends_at <= statement_timestamp()
      and ((p.status = 'published' and p.enabled)
        or (p.status in ('published', 'retired') and exists (
          select 1 from saomd.ranking_event_attempts a where (a.pack_id, a.revision) = (p.id, p.revision)
        )))
      and not exists (select 1 from saomd.public_event_final_standings f
        where (f.event_id, f.revision) = (p.id, p.revision))
    order by p.id, p.revision
    for update of p skip locked
  loop
    insert into saomd.public_event_final_standings(event_id, revision, kind, name, ends_at, entries)
    select pack.id, pack.revision, 'ranking',
      coalesce((select nullif(m.payload->>'name', '') from saomd.master_records m
        where m.source_name = 'event' and m.collection = 'items'
          and m.record_key = pack.original_content_id::text order by m.ordinal limit 1), pack.id),
      pack.ends_at,
      to_jsonb(array(select to_jsonb(entry) from (
        select s.place, p.display_name as name, s.score, s.total_ep as event_points
        from saomd.ranking_event_standings s
        join saomd.players p on p.id = s.player_id
        where (s.pack_id, s.revision) = (pack.id, pack.revision) and s.place <= 50
        order by s.place
      ) entry))
    on conflict (event_id, revision) do nothing;
  end loop;

  insert into saomd.public_event_final_standings(event_id, revision, kind, name, ends_at, entries)
  select 'fourth-bullet-of-bullets', 1, 'pvp', 'The 4th Bullet of Bullets',
    least(s.ends_at, f.closed_at),
    to_jsonb(array(select to_jsonb(entry) from (
      select p.display_name as name, 1 + r.stars / 3 as rank, r.stars as crowns
      from saomd.fourth_bob_ranks r join saomd.players p on p.id = r.player_id
      order by r.stars desc, p.display_name, p.id limit 50
    ) entry))
  from saomd.fourth_bob_schedule s
  join saomd.fourth_bob_finalization f on f.event_id = s.event_id
  where s.event_id = 460401 and not exists (
    select 1 from saomd.public_event_final_standings
    where event_id = 'fourth-bullet-of-bullets' and revision = 1
  )
  on conflict (event_id, revision) do nothing;
end;
$$;
revoke all on function saomd.save_public_event_final_standings() from public, anon, authenticated, service_role;

select saomd.save_public_event_final_standings();
select cron.schedule('save-public-event-final-standings', '* * * * *',
  'select saomd.save_public_event_final_standings()');
