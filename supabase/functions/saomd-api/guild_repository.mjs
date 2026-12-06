import { GUILD_UNLOCK_QUEST_ID } from './story_progression.mjs';

const guildSizeLimit = 10;
const requestLimit = 10;
const officerRoles = ['commander', 'vice_commander'];

export class GuildError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

async function lockPlayer(tx, player) {
  const [row] = await tx`select p.id, exists (
    select 1 from saomd.story_quest_clears c where c.player_id=p.id and c.quest_id=${GUILD_UNLOCK_QUEST_ID}
  ) as unlocked from saomd.players p where p.id=${player} and p.player_code is not null for update of p`;
  if (!row?.unlocked) throw new GuildError(403, 'Clear Quest 2-8 to unlock Guilds');
}

async function lockGuild(tx, id) {
  const [row] = await tx`select * from saomd.guilds where id=${id} for update`;
  if (!row) throw new GuildError(404, 'Guild unavailable');
  return row;
}

async function membership(tx, player) {
  const [row] = await tx`select guild_id, role from saomd.guild_members where player_id=${player}`;
  return row;
}

async function spendMembershipChange(tx, player) {
  const result = await tx`insert into saomd.guild_membership_changes(player_id,membership_day,used)
    values(${player}, ((now() at time zone 'UTC') - interval '6 hours')::date,1)
    on conflict (player_id,membership_day) do update set used=saomd.guild_membership_changes.used+1
    where saomd.guild_membership_changes.used<2 returning used`;
  if (!result.length) throw new GuildError(409, 'Daily Guild join and creation limit reached');
}

async function addMembership(tx, player, guild, role) {
  await spendMembershipChange(tx, player);
  await tx`insert into saomd.guild_members (player_id,guild_id,role) values(${player},${guild},${role})`;
  await tx`delete from saomd.guild_join_requests where player_id=${player}`;
  await tx`delete from saomd.guild_invitations where player_id=${player}`;
}

export async function guildMembershipState(db, player) {
  const [proof] = await db`select exists (
    select 1 from saomd.story_quest_clears where player_id=${player} and quest_id=${GUILD_UNLOCK_QUEST_ID}
  ) as unlocked, (select guild_id from saomd.guild_members where player_id=${player}) as guild_id`;
  return { unlocked: proof.unlocked, guild_id: proof.unlocked ? proof.guild_id ?? 0 : 0 };
}

export async function guildDirectory(db, player, query, id = null, friendsOnly = false) {
  const state = await guildMembershipState(db, player);
  if (!state.unlocked) return { unlocked: false, membership: null, guilds: [] };
  const current = state.guild_id ? await membership(db, player) : null;
  const ids = id === null || Array.isArray(id) ? id : [id];
  const guilds = await db`select g.id,g.name,g.icon_id,g.mood,g.requires_approval,g.description,
      leader.display_name as leader_name, leader_identity.native_user_id as leader_native_user_id,
      coalesce(profile.favorite_character_id,slot.character_id) as leader_character_id,
      (select count(*)::int from saomd.guild_members m where m.guild_id=g.id) as member_count,
      coalesce((select jsonb_agg(jsonb_build_object('user_id',i.native_user_id,'user_name',p.display_name)
        order by i.native_user_id) from saomd.guild_members m
        join saomd.players p on p.id=m.player_id
        join saomd.multiplayer_identities i on i.player_id=m.player_id
        join saomd.player_follows outgoing on outgoing.player_id=${player} and outgoing.followed_player_id=m.player_id
        join saomd.player_follows incoming on incoming.player_id=m.player_id and incoming.followed_player_id=${player}
        where m.guild_id=g.id),'[]'::jsonb) as friends
    from saomd.guilds g
    left join saomd.guild_members commander on commander.guild_id=g.id and commander.role='commander'
    left join saomd.players leader on leader.id=commander.player_id
    left join saomd.multiplayer_identities leader_identity on leader_identity.player_id=leader.id
    left join saomd.player_profile profile on profile.player_id=leader.id
    left join saomd.player_party_slots slot on slot.player_id=leader.id and slot.slot=1
    where (${query}::text='' or position(lower(${query}) in lower(g.name))>0)
      and (${ids}::bigint[] is null or g.id=any(${ids}::bigint[]))
      and (not ${friendsOnly} or exists (
        select 1 from saomd.guild_members friend
        join saomd.player_follows following on following.player_id=${player} and following.followed_player_id=friend.player_id
        join saomd.player_follows follower on follower.player_id=friend.player_id and follower.followed_player_id=${player}
        where friend.guild_id=g.id
      ))
    order by case when g.id=${current?.guild_id ?? 0} then 0 else 1 end,g.id desc limit ${ids?.length ?? 30}`;
  return { unlocked: true, membership: current ?? null, guilds };
}

export async function guildHome(db, player, requestedGuild = null) {
  const state = requestedGuild === null ? null : await guildMembershipState(db, player);
  if (state && !state.unlocked) throw new GuildError(403, 'Clear Quest 2-8 to unlock Guilds');
  const [home] = await db`select g.id,g.name,g.icon_id,g.mood,g.requires_approval,
      case when self.player_id is not null then g.board else '' end as board,g.description,self.role,g.created_at,
      leader.display_name as leader_name, leader_identity.native_user_id as leader_native_user_id,
      coalesce(profile.favorite_character_id,slot.character_id) as leader_character_id,
      (select count(*)::int from saomd.guild_members m where m.guild_id=g.id) as member_count,
      coalesce((
        select jsonb_agg(jsonb_build_object('native_user_id',i.native_user_id,'display_name',p.display_name,
          'player_rank',r.player_rank,'role',m.role,'joined_at',m.joined_at) order by m.joined_at,m.player_id)
        from saomd.guild_members m join saomd.players p on p.id=m.player_id
        join saomd.multiplayer_identities i on i.player_id=p.id
        join saomd.player_progress r on r.player_id=p.id
        where m.guild_id=g.id
      ),'[]'::jsonb) as members,
      case when self.role in ('commander','vice_commander') then coalesce((
        select jsonb_agg(jsonb_build_object('native_user_id',i.native_user_id,'display_name',p.display_name,
          'player_rank',r.player_rank,'requested_at',q.requested_at) order by q.requested_at,q.player_id)
        from saomd.guild_join_requests q join saomd.players p on p.id=q.player_id
        join saomd.multiplayer_identities i on i.player_id=p.id
        join saomd.player_progress r on r.player_id=p.id
        where q.guild_id=g.id
      ),'[]'::jsonb) else '[]'::jsonb end as join_requests
    from saomd.guilds g
    left join saomd.guild_members self on self.guild_id=g.id and self.player_id=${player}
    left join saomd.guild_members commander on commander.guild_id=g.id and commander.role='commander'
    left join saomd.players leader on leader.id=commander.player_id
    left join saomd.multiplayer_identities leader_identity on leader_identity.player_id=leader.id
    left join saomd.player_profile profile on profile.player_id=leader.id
    left join saomd.player_party_slots slot on slot.player_id=leader.id and slot.slot=1
    where g.id=coalesce(${requestedGuild}::bigint,
      (select guild_id from saomd.guild_members where player_id=${player}))`;
  if (!home) {
    if (requestedGuild !== null) throw new GuildError(404, 'Guild unavailable');
    throw new GuildError(403, 'Guild membership required');
  }
  return home;
}

export function createGuild(db, player, request) {
  return db.begin(async tx => {
    await lockPlayer(tx, player);
    if (await membership(tx, player)) throw new GuildError(409, 'Leave your current Guild first');
    const [guild] = await tx`insert into saomd.guilds (name,icon_id,mood,requires_approval,description)
      values(${request.name},${request.icon_id},${request.mood},${request.requires_approval},${request.description ?? ''})
      returning id,name,icon_id,mood,requires_approval`;
    await addMembership(tx, player, guild.id, 'commander');
    return { guild, role: 'commander' };
  });
}

export function joinGuild(db, player, guildId) {
  return db.begin(async tx => {
    await lockPlayer(tx, player);
    const current = await membership(tx, player);
    if (current?.guild_id === guildId) return { guild_id: guildId, role: current.role, requested: false };
    if (current) throw new GuildError(409, 'Leave your current Guild first');
    const guild = await lockGuild(tx, guildId);
    const [{ members }] = await tx`select count(*)::int as members from saomd.guild_members where guild_id=${guildId}`;
    if (members >= guildSizeLimit) throw new GuildError(409, 'Guild is full');
    if (!guild.requires_approval) {
      await addMembership(tx, player, guildId, 'member');
      return { guild_id: guildId, role: 'member', requested: false };
    }
    const pending = await tx`select guild_id from saomd.guild_join_requests where player_id=${player}`;
    if (pending.some(row => row.guild_id === guildId)) return { guild_id: guildId, role: null, requested: true };
    if (pending.length >= requestLimit) throw new GuildError(409, 'Guild join request limit reached');
    await tx`insert into saomd.guild_join_requests (player_id,guild_id) values(${player},${guildId})`;
    return { guild_id: guildId, role: null, requested: true };
  });
}

export function decideGuildRequest(db, officer, applicant, guildId, approve) {
  return db.begin(async tx => {
    const initial = await membership(tx, officer);
    if (initial?.guild_id !== guildId || !officerRoles.includes(initial.role))
      throw new GuildError(403, 'Guild officer required');
    await lockPlayer(tx, applicant);
    await lockGuild(tx, guildId);
    const current = await membership(tx, officer);
    if (current?.guild_id !== guildId || !officerRoles.includes(current.role))
      throw new GuildError(403, 'Guild officer required');
    const pending = await tx`select 1 from saomd.guild_join_requests where player_id=${applicant} and guild_id=${guildId}`;
    if (!pending.length) throw new GuildError(404, 'Guild join request unavailable');
    if (!approve) {
      await tx`delete from saomd.guild_join_requests where player_id=${applicant} and guild_id=${guildId}`;
      return { approved: false };
    }
    if (await membership(tx, applicant)) throw new GuildError(409, 'Applicant already joined a Guild');
    const [{ members }] = await tx`select count(*)::int as members from saomd.guild_members where guild_id=${guildId}`;
    if (members >= guildSizeLimit) throw new GuildError(409, 'Guild is full');
    await addMembership(tx, applicant, guildId, 'member');
    return { approved: true };
  });
}

export function cancelGuildRequest(db, player, guildId) {
  return db.begin(async tx => {
    await lockPlayer(tx, player);
    await tx`delete from saomd.guild_join_requests where player_id=${player} and guild_id=${guildId}`;
  });
}

export function changeGuildInvitation(db, officer, player, guildId, invite) {
  return db.begin(async tx => {
    await lockPlayer(tx, player);
    await lockGuild(tx, guildId);
    const actor = await membership(tx, officer);
    if (actor?.guild_id !== guildId || !officerRoles.includes(actor.role))
      throw new GuildError(403, 'Guild officer required');
    if (!invite) {
      await tx`delete from saomd.guild_invitations where guild_id=${guildId} and player_id=${player}`;
      return;
    }
    if (await membership(tx, player)) throw new GuildError(409, 'Player already joined a Guild');
    const [{ members }] = await tx`select count(*)::int as members from saomd.guild_members where guild_id=${guildId}`;
    if (members >= guildSizeLimit) throw new GuildError(409, 'Guild is full');
    await tx`insert into saomd.guild_invitations(guild_id,player_id,invited_by) values(${guildId},${player},${officer})
      on conflict (guild_id,player_id) do nothing`;
  });
}

export function acceptGuildInvitation(db, player, guildId) {
  return db.begin(async tx => {
    await lockPlayer(tx, player);
    const current = await membership(tx, player);
    if (current?.guild_id === guildId) return;
    if (current) throw new GuildError(409, 'Leave your current Guild first');
    await lockGuild(tx, guildId);
    const [invitation] = await tx`select id from saomd.guild_invitations where player_id=${player} and guild_id=${guildId}`;
    if (!invitation) throw new GuildError(404, 'Guild invitation unavailable');
    const [{ members }] = await tx`select count(*)::int as members from saomd.guild_members where guild_id=${guildId}`;
    if (members >= guildSizeLimit) throw new GuildError(409, 'Guild is full');
    await addMembership(tx, player, guildId, 'member');
  });
}

export async function guildRequests(db, player, view) {
  const state = await guildMembershipState(db, player);
  if (!state.unlocked) throw new GuildError(403, 'Clear Quest 2-8 to unlock Guilds');
  if (view === 'legacy') view = state.guild_id ? 'management' : 'invitations';
  // The original client uses 1 for invitations and 2 for join applications.
  if (view === 'invitations') return db`select q.id, q.guild_id, i.native_user_id, q.invited_at as requested_at, 1 as type
    from saomd.guild_invitations q join saomd.multiplayer_identities i on i.player_id=q.player_id
    where q.player_id=${player} order by q.id desc limit 50`;
  if (view === 'own') return db`select q.id, q.guild_id, i.native_user_id, q.requested_at, 2 as type
    from saomd.guild_join_requests q join saomd.multiplayer_identities i on i.player_id=q.player_id
    where q.player_id=${player} order by q.id desc limit 10`;
  return db`with officer_guild as (
      select guild_id from saomd.guild_members where player_id=${player} and role in ('commander','vice_commander')
    ), requests as (
      select q.id, q.guild_id, q.player_id, q.requested_at, 2 as type
      from saomd.guild_join_requests q join officer_guild using (guild_id)
      union all
      select q.id, q.guild_id, q.player_id, q.invited_at, 1 as type
      from saomd.guild_invitations q join officer_guild using (guild_id)
    )
    select q.id, q.guild_id, i.native_user_id, q.requested_at, q.type
    from requests q join saomd.multiplayer_identities i on i.player_id=q.player_id
    order by q.type desc, q.requested_at desc, q.id desc limit 50`;
}

export function editGuild(db, officer, guildId, details) {
  return db.begin(async tx => {
    const guild = await lockGuild(tx, guildId);
    const acting = await membership(tx, officer);
    if (acting?.guild_id !== guildId || !officerRoles.includes(acting.role))
      throw new GuildError(403, 'Guild officer required');
    const [updated] = await tx`update saomd.guilds set name=${details.name??guild.name},
      icon_id=${details.icon_id??guild.icon_id}, mood=${details.mood??guild.mood},
      requires_approval=${details.requires_approval??guild.requires_approval}, board=${details.board??guild.board}
      ,description=${details.description??guild.description}
      where id=${guildId} returning id,name,icon_id,mood,requires_approval,board`;
    return { guild: updated };
  });
}

export function removeGuildMember(db, officer, member, guildId) {
  return db.begin(async tx => {
    await lockPlayer(tx, member);
    await lockGuild(tx, guildId);
    const acting = await membership(tx, officer);
    const target = await membership(tx, member);
    if (acting?.guild_id !== guildId || !officerRoles.includes(acting.role))
      throw new GuildError(403, 'Guild officer required');
    if (target?.guild_id !== guildId) return { removed: true };
    if (target.role === 'commander' || (acting.role === 'vice_commander' && target.role !== 'member'))
      throw new GuildError(403, 'You cannot remove this Guild member');
    await tx`delete from saomd.guild_members where player_id=${member} and guild_id=${guildId}`;
    return { removed: true };
  });
}

export function guildChat(db, player, limit, before) {
  return db.begin(async tx => {
    const current = await membership(tx, player);
    if (!current) throw new GuildError(403, 'Guild membership required');
    await lockGuild(tx, current.guild_id);
    const confirmed = await membership(tx, player);
    if (confirmed?.guild_id !== current.guild_id) throw new GuildError(403, 'Guild membership required');
    return tx`select c.id,c.message,c.sent_at,p.display_name,i.native_user_id
      from saomd.guild_chat_messages c join saomd.players p on p.id=c.player_id
      join saomd.multiplayer_identities i on i.player_id=p.id
      where c.guild_id=${current.guild_id} and c.sent_at>=now()-interval '3 days'
        and (${before}::bigint is null or c.id<${before})
      order by c.id desc limit ${limit}`;
  });
}

export function postGuildChat(db, player, requestKey, message) {
  return db.begin(async tx => {
    await lockPlayer(tx, player);
    const current = await membership(tx, player);
    if (!current) throw new GuildError(403, 'Guild membership required');
    await lockGuild(tx, current.guild_id);
    const confirmed = await membership(tx, player);
    if (confirmed?.guild_id !== current.guild_id) throw new GuildError(403, 'Guild membership required');
    const [saved] = await tx`insert into saomd.guild_chat_messages(guild_id,player_id,request_key,message)
      values(${current.guild_id},${player},${requestKey},${message})
      on conflict (guild_id,player_id,request_key) do nothing returning id,message,sent_at`;
    if (saved) return saved;
    const [previous] = await tx`select id,message,sent_at from saomd.guild_chat_messages
      where guild_id=${current.guild_id} and player_id=${player} and request_key=${requestKey}`;
    if (previous?.message !== message) throw new GuildError(409, 'Message retry changed');
    return previous;
  });
}

export function leaveGuild(db, player) {
  return db.begin(async tx => {
    await lockPlayer(tx, player);
    const current = await membership(tx, player);
    if (!current) return { left: true };
    await lockGuild(tx, current.guild_id);
    const confirmed = await membership(tx, player);
    if (confirmed?.role === 'commander') {
      const [{ members }] = await tx`select count(*)::int as members from saomd.guild_members where guild_id=${current.guild_id}`;
      if (members > 1) throw new GuildError(409, 'Transfer the Commander role first');
      await tx`delete from saomd.guilds where id=${current.guild_id}`;
    } else {
      await tx`delete from saomd.guild_members where player_id=${player} and guild_id=${current.guild_id}`;
    }
    return { left: true };
  });
}

export function changeGuildRole(db, commander, member, guildId, role) {
  return db.begin(async tx => {
    await lockPlayer(tx, commander);
    await lockGuild(tx, guildId);
    const acting = await membership(tx, commander);
    if (acting?.guild_id !== guildId || acting.role !== 'commander')
      throw new GuildError(403, 'Guild Commander required');
    const target = await membership(tx, member);
    if (commander === member || target?.guild_id !== guildId)
      throw new GuildError(422, 'Choose another Guild member');
    if (role === 'commander')
      await tx`update saomd.guild_members set role='member' where player_id=${commander}`;
    if (role === 'vice_commander')
      await tx`update saomd.guild_members set role='member' where guild_id=${guildId} and role='vice_commander'`;
    await tx`update saomd.guild_members set role=${role} where player_id=${member} and guild_id=${guildId}`;
    return { role };
  });
}
