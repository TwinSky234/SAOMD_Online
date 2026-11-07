-- Short-lived reservations for The 4th Bullet of Bullets (460401).
create table saomd.fourth_bob_tickets (
  id integer generated always as identity primary key,
  player_id uuid not null unique references saomd.players(id) on delete cascade,
  session_id uuid not null,
  peer_id uuid references saomd.players(id) on delete cascade,
  room_key uuid not null default gen_random_uuid(),
  host boolean not null default true,
  acknowledged boolean not null default false,
  expires_at timestamptz not null,
  check (peer_id is null or peer_id <> player_id),
  check (host or peer_id is not null)
);

alter table saomd.fourth_bob_tickets enable row level security;
revoke all on saomd.fourth_bob_tickets from public, anon, authenticated, service_role;

create function saomd.fourth_bob_ticket(p_player uuid, p_session uuid, p_action text)
returns jsonb
language plpgsql
set search_path = ''
as $$
declare
  mine saomd.fourth_bob_tickets%rowtype;
  peer saomd.fourth_bob_tickets%rowtype;
  stamp timestamptz;
begin
  if p_player is null or p_session is null or p_action is null
     or p_action not in ('match', 'poll', 'cancel', 'finish') then
    raise exception 'Invalid matchmaking action';
  end if;

  -- Serialize pairing, expiry, and cancellation, even for absent tickets.
  perform pg_catalog.pg_advisory_xact_lock(460401, 1);
  stamp := pg_catalog.clock_timestamp();
  delete from saomd.fourth_bob_tickets where expires_at <= stamp;

  select * into mine from saomd.fourth_bob_tickets where player_id = p_player;
  if found and mine.session_id <> p_session then
    return null;
  end if;
  if p_action = 'cancel' then
    if mine.id is not null then
      delete from saomd.fourth_bob_tickets where room_key = mine.room_key;
    end if;
    return jsonb_build_object('state', 'cancelled');
  end if;
  if p_action = 'finish' then
    if mine.peer_id is not null then
      update saomd.fourth_bob_tickets set acknowledged = true where id = mine.id;
      if not exists (select from saomd.fourth_bob_tickets
                     where room_key = mine.room_key and not acknowledged) then
        delete from saomd.fourth_bob_tickets where room_key = mine.room_key;
      end if;
    end if;
    return jsonb_build_object('state', 'finished');
  end if;
  if mine.id is null then
    if p_action = 'poll' then
      return null;
    end if;
    select * into peer from saomd.fourth_bob_tickets
      where peer_id is null and player_id <> p_player order by id limit 1;
    if peer.id is null then
      insert into saomd.fourth_bob_tickets(player_id, session_id, expires_at)
        values(p_player, p_session, stamp + interval '40 seconds') returning * into mine;
    else
      update saomd.fourth_bob_tickets
        set peer_id = p_player, expires_at = stamp + interval '2 minutes' where id = peer.id;
      insert into saomd.fourth_bob_tickets(player_id, session_id, peer_id, room_key, host, expires_at)
        values(p_player, p_session, peer.player_id, peer.room_key, false, stamp + interval '2 minutes')
        returning * into mine;
    end if;
  elsif mine.peer_id is null then
    update saomd.fourth_bob_tickets set expires_at = stamp + interval '40 seconds' where id = mine.id;
  end if;

  return jsonb_build_object(
    'id', mine.id, 'state', case when mine.peer_id is null then 'waiting' else 'paired' end,
    'host', mine.host, 'room_key', mine.room_key,
    'opponent_user_id', (select native_user_id::integer from saomd.multiplayer_identities
                          where player_id = mine.peer_id)
  );
end;
$$;

revoke all on function saomd.fourth_bob_ticket(uuid, uuid, text)
  from public, anon, authenticated, service_role;
