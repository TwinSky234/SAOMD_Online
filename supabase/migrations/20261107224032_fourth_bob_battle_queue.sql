-- Keep battle tickets separate from the Test 79/80 pairing preview.
create table saomd.fourth_bob_battles (
  id integer generated always as identity primary key,
  host_id uuid not null unique references saomd.players(id) on delete cascade,
  host_session uuid not null,
  guest_id uuid unique references saomd.players(id) on delete cascade,
  guest_session uuid,
  room_key uuid not null unique default gen_random_uuid(),
  host_room_ready boolean not null default false,
  guest_room_joined boolean not null default false,
  expires_at timestamptz not null,
  check ((guest_id is null) = (guest_session is null)),
  check (host_id <> guest_id),
  check (guest_id is not null or not host_room_ready),
  check (not guest_room_joined or host_room_ready)
);
alter table saomd.fourth_bob_battles enable row level security;
revoke all on saomd.fourth_bob_battles from public, anon, authenticated, service_role;

create function saomd.fourth_bob_battle_ticket(p_player uuid, p_session uuid, p_action text)
returns jsonb
language plpgsql
set search_path = ''
as $$
declare
  ticket saomd.fourth_bob_battles%rowtype;
  is_host boolean;
  opponent integer;
  stamp timestamptz;
begin
  if p_player is null or p_session is null or p_action is null
     or p_action not in ('match', 'poll', 'room_ready', 'room_joined', 'cancel', 'finish') then
    raise exception 'Invalid battle queue action';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(460401, 2);
  stamp := pg_catalog.clock_timestamp();
  delete from saomd.fourth_bob_battles where expires_at <= stamp;
  select * into ticket from saomd.fourth_bob_battles
    where host_id = p_player or guest_id = p_player;
  if found then
    is_host := ticket.host_id = p_player;
    if p_session <> (case when is_host then ticket.host_session else ticket.guest_session end) then
      return null;
    end if;
  end if;

  if p_action in ('cancel', 'finish') then
    delete from saomd.fourth_bob_battles where id = ticket.id;
    return jsonb_build_object('state', case when p_action = 'finish' then 'finished' else 'cancelled' end);
  end if;
  if p_action = 'room_ready' then
    if is_host is distinct from true or ticket.guest_id is null then
      return null;
    end if;
    update saomd.fourth_bob_battles set host_room_ready = true
      where id = ticket.id returning * into ticket;
  elsif p_action = 'room_joined' then
    if is_host is distinct from false or not ticket.host_room_ready then
      return null;
    end if;
    if not ticket.guest_room_joined then
      update saomd.fourth_bob_battles
        set guest_room_joined = true, expires_at = stamp + interval '15 minutes'
        where id = ticket.id returning * into ticket;
    end if;
  elsif ticket.id is null then
    if p_action <> 'match' then
      return null;
    end if;
    select * into ticket from saomd.fourth_bob_battles
      where guest_id is null and host_id <> p_player order by id limit 1;
    is_host := ticket.id is null;
    if is_host then
      insert into saomd.fourth_bob_battles(host_id, host_session, expires_at)
        values (p_player, p_session, stamp + interval '40 seconds') returning * into ticket;
    else
      update saomd.fourth_bob_battles
        set guest_id = p_player, guest_session = p_session, expires_at = stamp + interval '75 seconds'
        where id = ticket.id returning * into ticket;
    end if;
  elsif ticket.guest_id is null then
    update saomd.fourth_bob_battles set expires_at = stamp + interval '40 seconds' where id = ticket.id;
  end if;

  if ticket.guest_id is null then
    return jsonb_build_object('state', 'waiting');
  end if;
  select native_user_id::integer into opponent from saomd.multiplayer_identities
    where player_id = (case when is_host then ticket.guest_id else ticket.host_id end);
  if opponent is null then
    return null;
  end if;
  return jsonb_build_object(
    'id', ticket.id, 'state', 'paired', 'host', is_host, 'room_key', ticket.room_key,
    'opponent_user_id', opponent, 'host_room_ready', ticket.host_room_ready,
    'guest_room_joined', ticket.guest_room_joined
  );
end;
$$;

revoke all on function saomd.fourth_bob_battle_ticket(uuid, uuid, text)
  from public, anon, authenticated, service_role;
