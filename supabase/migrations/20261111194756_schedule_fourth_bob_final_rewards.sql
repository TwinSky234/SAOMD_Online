create extension if not exists pg_cron;

create table saomd.fourth_bob_schedule (
  event_id integer primary key check (event_id = 460401),
  ends_at timestamptz not null
);
alter table saomd.fourth_bob_schedule enable row level security;
revoke all on saomd.fourth_bob_schedule from public, anon, authenticated, service_role;

create function saomd.fourth_bob_is_open()
returns boolean language sql set search_path = '' as $$
  select not exists (select 1 from saomd.fourth_bob_finalization)
     and not exists (
       select 1 from saomd.fourth_bob_schedule
       where event_id = 460401 and ends_at <= pg_catalog.clock_timestamp()
     )
$$;
revoke all on function saomd.fourth_bob_is_open() from public, anon, authenticated, service_role;

create or replace function saomd.fourth_bob_ticket(p_player uuid, p_session uuid, p_action text)
returns jsonb language plpgsql set search_path = '' as $$
begin
  perform pg_catalog.pg_advisory_xact_lock(460401, 1);
  if p_action not in ('cancel', 'finish') and not saomd.fourth_bob_is_open() then
    return null;
  end if;
  return saomd.fourth_bob_open_ticket(p_player, p_session, p_action);
end;
$$;

create or replace function saomd.fourth_bob_battle_ticket(p_player uuid, p_session uuid, p_action text)
returns jsonb language plpgsql set search_path = '' as $$
begin
  perform pg_catalog.pg_advisory_xact_lock(460401, 2);
  if p_action not in ('cancel', 'finish') and not saomd.fourth_bob_is_open() then
    return null;
  end if;
  return saomd.fourth_bob_open_battle_ticket(p_player, p_session, p_action);
end;
$$;

-- The minute job can retry until all already admitted matches settle or expire.
-- The existing close function commits final standings and Gift Box prizes together.
create function saomd.finalize_scheduled_fourth_bob()
returns bigint language plpgsql set search_path = '' as $$
declare
  queued bigint;
begin
  if not exists (
    select 1 from saomd.fourth_bob_schedule
    where event_id = 460401 and ends_at <= pg_catalog.clock_timestamp()
  ) or exists (
    select 1 from saomd.fourth_bob_results
    where host_stars is null and expires_at > pg_catalog.clock_timestamp()
  ) then
    return null;
  end if;

  queued := saomd.close_fourth_bob_season();
  if exists (select 1 from cron.job where jobname = 'fourth-bob-final-rank-rewards') then
    perform cron.unschedule('fourth-bob-final-rank-rewards');
  end if;
  return queued;
end;
$$;
revoke all on function saomd.finalize_scheduled_fourth_bob() from public, anon, authenticated, service_role;
