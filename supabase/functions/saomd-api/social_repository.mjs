export class SocialError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

export async function friendProfiles(db, player, view, nativeId, limit, offset) {
  return db`select i.native_user_id, p.display_name, r.player_rank, f.display_title_id,
       outgoing.player_id is not null as following, incoming.player_id is not null as follower
    from saomd.multiplayer_identities i
    join saomd.players p on p.id=i.player_id and p.player_code is not null
    join saomd.player_progress r on r.player_id=p.id
    left join saomd.player_profile f on f.player_id=p.id
    left join saomd.player_follows outgoing on outgoing.player_id=${player} and outgoing.followed_player_id=p.id
    left join saomd.player_follows incoming on incoming.player_id=p.id and incoming.followed_player_id=${player}
    left join saomd.coop_history history on history.player_id=${player} and history.peer_id=p.id
    where p.id<>${player} and case ${view}::text
      when 'search' then i.native_user_id=${nativeId}
      when 'friends' then outgoing.player_id is not null and incoming.player_id is not null
      when 'following' then outgoing.player_id is not null
      when 'followers' then incoming.player_id is not null
      when 'recommended' then outgoing.player_id is null
      when 'history' then history.peer_id is not null
      else false end
    order by case when ${view}='history' then history.last_played_at end desc nulls last,
      i.native_user_id limit ${limit} offset ${offset}`;
}

export async function peerProfiles(db, player, ids) {
  if (!ids.length) return [];
  return db`select i.native_user_id,p.display_name,p.profile_comment,r.player_rank,f.display_title_id,
       member.guild_id, c.native_id as owned_character_id,c.character_id as master_character_id,c.level
    from saomd.multiplayer_identities i
    join saomd.players p on p.id=i.player_id and p.player_code is not null
    join saomd.player_progress r on r.player_id=p.id
    left join saomd.player_profile f on f.player_id=p.id
    left join saomd.guild_members member on member.player_id=p.id
    left join saomd.player_party_slots s on s.player_id=p.id and s.slot=1
    join lateral (
      select native_id,character_id,level from saomd.inventory
      where player_id=p.id and native_id is not null
      order by case when character_id=f.favorite_character_id then 0
                    when character_id=s.character_id then 1 else 2 end, native_id limit 1
    ) c on true
    where p.id<>${player} and i.native_user_id in ${db(ids)} order by i.native_user_id`;
}

export async function removeFollower(db, player, nativeId) {
  await db`delete from saomd.player_follows f using saomd.multiplayer_identities i
     where i.native_user_id=${nativeId} and f.player_id=i.player_id and f.followed_player_id=${player}`;
}

export async function socialCounts(db, player) {
  const [counts] = await db`select
     (select count(*)::int from saomd.player_follows where player_id=${player}) as follow_count,
     (select count(*)::int from saomd.player_follows where followed_player_id=${player}) as follower_count`;
  return counts;
}

export async function recordCoopHistory(db, player, roomNumber, sessionId, nativePeerIds, castleDeparture = false) {
  return db.begin(async tx => {
    const [room] = await tx`select host_player_id,quest_id,difficulty,native_difficulty,guild_castle_window_id,guild_castle_guild_id from saomd.coop_rooms
      where room_number=${roomNumber} and host_player_id=${player} and session_id=${sessionId}
        and phase='open' and expires_at>now() for update`;
    if (!room) throw new SocialError(409, 'Active co-op room required');
    const peers = await tx`select member.player_id from saomd.coop_members member
      join saomd.multiplayer_identities i on i.player_id=member.player_id
      where member.room_number=${roomNumber} and member.expires_at>now() and member.player_id<>${player}
        and i.native_user_id in ${tx(nativePeerIds)}`;
    if (peers.length !== nativePeerIds.length) throw new SocialError(409, 'Co-op membership changed');
    const peerIds = peers.map(row => row.player_id);
    const participants = [player,...peerIds];
    if ((room.guild_castle_window_id !== null) !== castleDeparture)
      throw new SocialError(409, 'Invalid route for this room');
    if (castleDeparture) {
      // Serialize departures within a guild, including two rooms attempting
      // to advance the same member's checkpoint.
      await tx`select id from saomd.guilds where id=${room.guild_castle_guild_id} for update`;
      const [existing] = await tx`select d.session_id,array_agg(p.player_id::text order by p.player_id) participants
        from saomd.guild_coop_departures d join saomd.guild_coop_participants p using(session_id)
        where d.session_id=${sessionId} group by d.session_id`;
      if (existing) {
        if (JSON.stringify(existing.participants)!==JSON.stringify([...participants].sort()))
          throw new SocialError(409, 'Guild departure team changed');
        return { recorded:0, approved:true };
      }
      const eligible = await tx`select m.player_id,e.checkpoint,e.gate from saomd.guild_members m
        cross join lateral saomd.guild_castle_room_eligibility(m.player_id,${room.quest_id}) e
        where m.player_id in ${tx(participants)} and e.window_id=${room.guild_castle_window_id}
          and e.guild_id=${room.guild_castle_guild_id} order by m.player_id for share of m`;
      if (room.difficulty!==2 || room.native_difficulty!==1 || eligible.length!==participants.length)
        throw new SocialError(409, 'Guild members must be on the same castle checkpoint');
      await tx`insert into saomd.guild_castle_progress(window_id,player_id,guild_id)
        select ${room.guild_castle_window_id},m.player_id,${room.guild_castle_guild_id}
        from saomd.guild_members m where m.player_id in ${tx(participants)}
        on conflict do nothing`;
    }
    await tx`with departure as (
        insert into saomd.guild_coop_departures(session_id,host_player_id,room_number,quest_id,difficulty,guild_castle_window_id)
        values(${sessionId},${player},${roomNumber},${room.quest_id},${room.difficulty},${room.guild_castle_window_id})
        on conflict do nothing returning session_id
      ), players as (
        select ${player}::uuid as player_id,${sessionId}::uuid as local_session_id
        union all
        select p.player_id,p.session_id from saomd.coop_members p
        where p.room_number=${roomNumber} and p.player_id in ${tx(peerIds)}
      )
      insert into saomd.guild_coop_participants(session_id,player_id,local_session_id,guild_id)
      select departure.session_id,p.player_id,p.local_session_id,m.guild_id from departure cross join players p
      left join saomd.guild_members m on m.player_id=p.player_id`;
    if (castleDeparture) await tx`insert into saomd.guild_castle_gate_entries(window_id,player_id,gate,session_id)
      select d.guild_castle_window_id,p.player_id,f.gate,d.session_id from saomd.guild_coop_departures d
      join saomd.guild_coop_participants p using(session_id)
      join saomd.guild_castle_floors f on f.quest_id=d.quest_id
      where d.session_id=${sessionId} on conflict do nothing`;
    const recorded = await tx`with participants as (
        select ${player}::uuid as id union all
        select player_id from saomd.coop_members where room_number=${roomNumber} and player_id in ${tx(peerIds)}
      ), first_departure as (
        insert into saomd.coop_history_departures(host_player_id,session_id) values(${player},${sessionId})
        on conflict do nothing returning session_id
      )
      insert into saomd.coop_history (player_id,peer_id,last_played_at)
      select a.id,b.id,now() from participants a cross join participants b cross join first_departure
        where a.id<>b.id order by a.id,b.id
      on conflict (player_id,peer_id) do update set last_played_at=greatest(
        excluded.last_played_at,saomd.coop_history.last_played_at)
      returning player_id`;
    return { recorded:recorded.length,...(castleDeparture?{approved:true}:{}) };
  });
}

export function updateFollow(db, player, nativeId, follow) {
  return db.begin(async tx => {
    const [actor] = await tx`select id from saomd.players where id=${player} and player_code is not null for no key update`;
    const [target] = await tx`select i.player_id from saomd.multiplayer_identities i
      join saomd.players p on p.id=i.player_id where i.native_user_id=${nativeId} and p.player_code is not null`;
    if (!actor || !target || target.player_id === player)
      throw new SocialError(404, 'Player unavailable');
    if (!follow) {
      await tx`delete from saomd.player_follows where player_id=${player} and followed_player_id=${target.player_id}`;
    } else {
      const following = await tx`select followed_player_id from saomd.player_follows where player_id=${player}`;
      if (!following.some(row => row.followed_player_id === target.player_id)) {
        if (following.length >= 100) throw new SocialError(409, 'Follow limit reached');
        await tx`insert into saomd.player_follows (player_id,followed_player_id) values(${player},${target.player_id})`;
        await tx`insert into saomd.friend_notifications (player_id,follower_id) values(${target.player_id},${player})
          on conflict (player_id,follower_id) do nothing`;
      }
    }
    const reciprocal = await tx`select 1 from saomd.player_follows where player_id=${target.player_id} and followed_player_id=${player}`;
    return { native_user_id:nativeId, following:follow, follower:reciprocal.length>0, friend:follow&&reciprocal.length>0 };
  });
}

export async function supporterProfiles(db, player, limit, offset) {
  return db`select i.native_user_id, p.display_name, r.player_rank, f.display_title_id,
       c.native_id as owned_character_id, c.character_id as master_character_id, c.level,
       outgoing.player_id is not null and incoming.player_id is not null as friend
    from saomd.multiplayer_identities i
    join saomd.players p on p.id=i.player_id and p.player_code is not null
    join saomd.player_progress r on r.player_id=p.id
    left join saomd.player_profile f on f.player_id=p.id
    left join saomd.player_party_slots s on s.player_id=p.id and s.slot=1
    join lateral (
      select native_id,character_id,level from saomd.inventory
      where player_id=p.id and native_id is not null
      order by case when character_id=f.favorite_character_id then 0
                    when character_id=s.character_id then 1 else 2 end, native_id limit 1
    ) c on true
    left join saomd.player_follows outgoing on outgoing.player_id=${player} and outgoing.followed_player_id=p.id
    left join saomd.player_follows incoming on incoming.player_id=p.id and incoming.followed_player_id=${player}
    where p.id<>${player} order by friend desc, i.native_user_id limit ${limit} offset ${offset}`;
}

export async function followNotifications(db, player, limit, offset) {
  return db`select n.id,n.created_at,n.read_at,i.native_user_id,p.display_name
    from saomd.friend_notifications n join saomd.players p on p.id=n.follower_id
    join saomd.multiplayer_identities i on i.player_id=p.id
    where n.player_id=${player} order by n.id desc limit ${limit} offset ${offset}`;
}

export async function markAllFollowNotificationsRead(db, player) {
  const result = await db`update saomd.friend_notifications set read_at=now()
    where player_id=${player} and read_at is null returning id`;
  return { marked:result.length };
}

export async function markFollowNotificationsRead(db, player, ids) {
  if(!ids.length)return { marked:0 };
  const result = await db`update saomd.friend_notifications set read_at=now() where
    player_id=${player} and id in ${db(ids)} and read_at is null returning id`;
  return { marked:result.length };
}
