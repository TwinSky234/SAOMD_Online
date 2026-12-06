import { SocialError, friendProfiles, updateFollow, removeFollower, supporterProfiles,
  followNotifications, markAllFollowNotificationsRead, socialCounts, peerProfiles,
  recordCoopHistory } from './social_repository.mjs';
import { guildMembershipState, guildDirectory, guildHome, createGuild, joinGuild, decideGuildRequest, leaveGuild,
  changeGuildRole, editGuild, removeGuildMember, guildChat, postGuildChat, cancelGuildRequest,
  changeGuildInvitation, acceptGuildInvitation, guildRequests } from './guild_repository.mjs';
import { guildHomeFeatures, guildShop, guildBackgrounds, investGuildCol, setGuildBackground,
  upgradeGuildBackground } from './guild_features.mjs';
import { guildMissionList, guildMissionContributions, guildBingoRewards, claimGuildMissions } from './guild_missions.mjs';
import { collectLoginBonus } from './login_bonus.mjs';
import { GuildCastleError, prepareCastleLoadout, queueClosedCastleRewards, readCastleStatuses, resetGuildCastle,
  sendCastleInvite, readCastleInvites } from '../_shared/guild_castles.mjs';

const roleIds = { commander: 1, vice_commander: 2, member: 3 };
const safeInteger = (value, min, max) => Number.isSafeInteger(value) && value >= min && value <= max;

function integer(value, min, max) {
  if (!safeInteger(value, min, max)) throw new SocialError(422, 'Invalid numeric selection');
  return value;
}

function string(value, max, empty = false) {
  if (typeof value !== 'string' || /[\p{Cc}\p{Cs}]/u.test(value))
    throw new SocialError(422, 'Invalid text');
  const trimmed = value.trim();
  if ((!trimmed && !empty) || [...trimmed].length > max)
    throw new SocialError(422, 'Invalid text length');
  return trimmed;
}

function boolean(value) {
  if (typeof value === 'boolean') return value;
  return integer(value, 0, 1) === 1;
}

function nativeUser(value) {
  return integer(value, 100000000, 2147483647);
}

function requestUUID(value) {
  if (typeof value !== 'string' || !/^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/.test(value))
    throw new SocialError(422, 'Invalid investment request');
  return value;
}

function unixSeconds(value) {
  return Math.floor(new Date(value).getTime() / 1000);
}

function guildSummary(row) {
  return {
    id: row.id,
    name: row.name,
    description: row.description ?? '',
    icon: row.icon_id,
    atmosphere_type: row.mood,
    is_required_approval: row.requires_approval,
    leader_user_id: row.leader_native_user_id ?? 0,
    leader_user_name: row.leader_name ?? '',
    leader_main_master_character_id: row.leader_character_id ?? 0,
    member_count: row.member_count ?? row.members?.length ?? 0,
    max_member_amount: 10,
    friends: row.friends ?? [],
  };
}

function publicProfile(row) {
  return {
    info: { id: row.native_user_id, name: row.display_name, rank: row.player_rank,
      comment: row.profile_comment ?? '', main_title_id: row.display_title_id ?? 0,
      guild_id: row.guild_id ?? 0 },
    character: { id: row.owned_character_id, user_id: row.native_user_id,
      master_character_id: row.master_character_id, level: row.level },
    equipment: [],
    sub_character: [],
  };
}

export async function nativeSocial(db, player, action, input) {
  const payload = await dispatchSocial(db, player, action, input);
  if (['guild-create', 'guild-join', 'guild-leave', 'guild-accept-invite'].includes(action)) {
    const state = await guildMembershipState(db, player);
    return { ...payload, guild_membership_id: state.guild_id };
  }
  return payload;
}

async function dispatchSocial(db, player, action, input) {
  const target = () => nativeUser(input.user_id);
  const profiles = async view => friendProfiles(db, player, view, 0, 100, 0);
  const guildId = () => integer(input.guild_id, 1, Number.MAX_SAFE_INTEGER);
  const currentGuildId = async () => (await guildHome(db, player)).id;
  const playerID = async () => {
    const [other] = await db`select player_id from saomd.multiplayer_identities where native_user_id=${target()}`;
    if (!other) throw new SocialError(404, 'Player unavailable');
    return other.player_id;
  };
  const successful = async promise => { await promise; return {}; };
  const notifications = async () => (await followNotifications(db, player, 50, 0)).map(row => ({
    sourceUserId: row.native_user_id, messageType: 1, value: 1,
    created_at: unixSeconds(row.created_at), read_status: row.read_at !== null,
    elapsed_time: Math.max(0, Math.floor(Date.now() / 1000) - unixSeconds(row.created_at)),
  }));
  switch (action) {
    case 'login-bonus':
      if (Object.keys(input).length) throw new SocialError(422, 'Invalid login bonus request');
      return collectLoginBonus(db, player);
    case 'following':
    case 'followers':
    case 'recommended':
      return { list: (await profiles(action)).map(row => row.native_user_id) };
    case 'playable-friends':
    case 'coop-history':
      return { user_ids: (await profiles(action === 'coop-history' ? 'history' : 'friends')).map(row => row.native_user_id) };
    case 'follow':
    case 'unfollow':
      return successful(updateFollow(db, player, nativeUser(input.following_user_id), action === 'follow'));
    case 'remove-follower':
      return successful(removeFollower(db, player, nativeUser(input.follower_user_id)));
    case 'counts':
      return socialCounts(db, player);
    case 'supporters':
      return { list: (await supporterProfiles(db, player, 30, 0))
        .map(row => ({ user_id: row.native_user_id, isFriend: row.friend })) };
    case 'profiles': {
      if (!Array.isArray(input.user_ids) || input.user_ids.length > 100)
        throw new SocialError(422, 'Invalid player list');
      return { profile: (await peerProfiles(db, player, [...new Set(input.user_ids.map(nativeUser))])).map(publicProfile) };
    }
    case 'follow-notifications':
      return { notification: await notifications() };
    case 'notifications':
      return { data: { guild: [], user: await notifications() } };
    case 'read-notifications':
      return successful(markAllFollowNotificationsRead(db, player));
    case 'guild-castle-status': {
      await queueClosedCastleRewards(db,player);
      return {data:{},castle_statuses:await readCastleStatuses(db,player,input.build)};
    }
    case 'guild-castle-ready':
    case 'guild-castle-reset':
    case 'guild-castle-invite':
      try {
        if(action==='guild-castle-invite')return await sendCastleInvite(db,player,input);
        return await (action==='guild-castle-ready'?prepareCastleLoadout(db,player,input):resetGuildCastle(db,player,input.event_id));
      } catch (error) {
        if (error instanceof GuildCastleError) throw new SocialError(error.status,error.message);
        throw error;
      }
    case 'guild-castle-depart':
    case 'record-coop-history': {
      if (typeof input.room_number !== 'string' || !/^\d{5}$/.test(input.room_number) ||
          typeof input.session_id !== 'string' || !/^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/.test(input.session_id) ||
          !Array.isArray(input.peer_ids) || input.peer_ids.length < 1 || input.peer_ids.length > 2 ||
          new Set(input.peer_ids).size !== input.peer_ids.length)
        throw new SocialError(422, 'Invalid co-op session');
      try {
        return await recordCoopHistory(db, player, input.room_number, input.session_id, input.peer_ids.map(nativeUser), action==='guild-castle-depart');
      } catch (error) {
        if (action==='guild-castle-depart'&&error.code==='P0001') throw new SocialError(409,error.message);
        throw error;
      }
    }
    case 'guild-directory':
    case 'guild-search':
    case 'friend-guilds': {
      const id = action === 'guild-search' && typeof input.id === 'number' ? guildIdFromSearch(input.id) : null;
      const name = action === 'guild-search' && typeof input.id === 'string' ? string(input.id, 10, true) : '';
      const directory = await guildDirectory(db, player, name, id, action === 'friend-guilds' || input.category === 1);
      if (!directory.unlocked) throw new SocialError(403, 'Clear Quest 2-8 to unlock Guilds');
      return { data: directory.guilds.map(guildSummary) };
    }
    case 'guild-directory-by-id': {
      if (typeof input.id !== 'string' || input.id.length > 850 || !/^[1-9]\d*(?:,[1-9]\d*)*$/.test(input.id))
        throw new SocialError(422, 'Invalid guild list');
      const ids = [...new Set(input.id.split(',').map(value => guildIdFromSearch(Number(value))))];
      if (ids.length > 50) throw new SocialError(422, 'Too many guilds');
      const directory = await guildDirectory(db, player, '', ids);
      if (!directory.unlocked) throw new SocialError(403, 'Clear Quest 2-8 to unlock Guilds');
      return { data: directory.guilds.map(guildSummary) };
    }
    case 'guild-home': {
      const home = await guildHome(db, player, input.guild_id === undefined ? null : guildId());
      const features = input.guild_features === 1 && home.role ? await guildHomeFeatures(db, player) : {};
      return { data: { ...guildSummary(home), board: home.board, guild_background: {}, guild_background_img: {},
        ...features,
        role_id: roleIds[home.role] ?? 0, members: home.members.map(member => ({ user_id: member.native_user_id,
          guild_id: home.id, role_id: roleIds[member.role], created_at: unixSeconds(member.joined_at),
          updated_at: unixSeconds(member.joined_at) })) } };
    }
    case 'guild-shop':
      return guildShop(db, player);
    case 'guild-invest':
      return investGuildCol(db, player, integer(input.item_id, 1, 2147483647),
        integer(input.investment_count, 1, 10), integer(input.expected_col, 0, 2147483647),
        requestUUID(input.request_key));
    case 'guild-backgrounds':
      return guildBackgrounds(db, player);
    case 'guild-background-set':
      return setGuildBackground(db, player, integer(input.master_guild_background_id, 1, 2147483647),
        integer(input.level, 1, 255));
    case 'guild-background-upgrade':
      return upgradeGuildBackground(db, player, integer(input.master_guild_background_id, 1, 2147483647),
        integer(input.level, 2, 255));
    case 'guild-missions':
      return guildMissionList(db, player);
    case 'guild-mission-contributions':
      return guildMissionContributions(db, player, integer(input.route_id, 1, 2147483647));
    case 'guild-bingo-rewards':
      return guildBingoRewards(db, player, integer(input.route_id, 1, 2147483647));
    case 'guild-mission-claim':
      return claimGuildMissions(db, player);
    case 'guild-state': {
      const state=await guildMembershipState(db,player);
      if(input.castle_invites!==true||!state.guild_id)return state;
      return {...state,castle_invites:await readCastleInvites(db,player)};
    }
    case 'guild-create':
      return successful(createGuild(db, player, { name: string(input.name, 10), icon_id: integer(input.icon, 1, 3),
        mood: integer(input.atmosphere_type, 0, 255),
        requires_approval: input.is_required_approval === undefined ? false : boolean(input.is_required_approval) }));
    case 'guild-edit':
      return successful(editGuild(db, player, await currentGuildId(), { name: string(input.name, 10),
        icon_id: integer(input.icon, 1, 3), mood: integer(input.atmosphere_type, 0, 255),
        description: string(input.description ?? '', 256, true), requires_approval: boolean(input.is_required_approval) }));
    case 'guild-board':
      return successful(editGuild(db, player, await currentGuildId(), { board: string(input.value, 256, true) }));
    case 'guild-join': {
      const joined = await joinGuild(db, player, guildId());
      return { data: { is_required_approval: joined.requested } };
    }
    case 'guild-leave':
      return successful(leaveGuild(db, player));
    case 'guild-kick':
      return successful(removeGuildMember(db, player, await playerID(), await currentGuildId()));
    case 'guild-decide':
      return successful(decideGuildRequest(db, player, await playerID(), await currentGuildId(), boolean(input.status)));
    case 'guild-cancel-join':
      return successful(cancelGuildRequest(db, player, guildId()));
    case 'guild-invite':
    case 'guild-cancel-invite':
      return successful(changeGuildInvitation(db, player, await playerID(), await currentGuildId(), action === 'guild-invite'));
    case 'guild-accept-invite':
      return successful(acceptGuildInvitation(db, player, guildId()));
    case 'guild-role': {
      const role = Object.keys(roleIds).find(key => roleIds[key] === integer(input.role_id, 1, 3));
      return successful(changeGuildRole(db, player, await playerID(), await currentGuildId(), role));
    }
    case 'guild-chat':
      return { data: (await guildChat(db, player, 50, null)).map(row => ({
        id: row.id, user_id: row.native_user_id, text: row.message, created_at: unixSeconds(row.sent_at),
      })) };
    case 'guild-chat-send':
      return successful(postGuildChat(db, player, string(input.request_key, 80), string(input.text, 256)));
    case 'guild-requests':
    case 'guild-management':
    case 'guild-own-requests':
    case 'guild-invitations': {
      const view = { 'guild-requests': 'legacy', 'guild-management': 'management',
        'guild-own-requests': 'own', 'guild-invitations': 'invitations' }[action];
      return { data: (await guildRequests(db, player, view)).map(row => ({
        id: row.id, guild_id: row.guild_id, user_id: row.native_user_id, type: row.type,
        created_at: unixSeconds(row.requested_at), updated_at: unixSeconds(row.requested_at),
      })) };
    }
    default: throw new SocialError(422, 'Unsupported social operation');
  }
}

function guildIdFromSearch(id) {
  return integer(id, 1, Number.MAX_SAFE_INTEGER);
}
