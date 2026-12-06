import { GuildError } from './guild_repository.mjs';
import { lockGuildForMember } from './guild_features.mjs';
import { guildMissionCondition, evaluateGuildMission } from './guild_mission_rules.mjs';

const missionHash = '0b9757215e94723f1fcec980bccee5dc4ee5b913f3e27b7a4305f6e93802281a';
const rewardsHash = '16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf';
const bonusGroup = tier => 9411099 + tier;
const epoch = time => Math.floor(new Date(time).getTime() / 1000);

export async function recordGuildLogin(db, player) {
  await db`insert into saomd.mission_login_days(player_id,day)
    select ${player}::uuid,(now() at time zone 'Asia/Singapore')::date
    where exists (select 1 from saomd.guild_members where player_id=${player})
    on conflict do nothing`;
}

async function activeCard(db, player) {
  const [active] = await db`select w.id,w.card,w.starts_at,w.ends_at,m.guild_id
    from saomd.guild_mission_windows w cross join saomd.guild_members m
    where m.player_id=${player} and now()>=w.starts_at and now()<w.ends_at`;
  if (!active) return null;
  const start = String(active.card * 100);
  const finish = String(active.card * 100 + 99);
  const rows = await db`select r.payload from saomd.master_records r
    join saomd.asset_sources s on s.name=r.source_name and s.source_sha256=${missionHash}
    where r.source_name='mission' and r.payload->>'master_mission_id' between ${start} and ${finish}
    order by r.payload->>'master_mission_id'`;
  const masters = new Map(rows.map(row => [row.payload.master_mission_id, row.payload]));
  const squares = [...masters.values()].filter(m => m.name !== '-' && m.master_mission_id % 100 <= 16);
  if (squares.length !== 16 || squares.some((m, i) => m.master_mission_id !== active.card * 100 + i + 1))
    throw new GuildError(503, 'Guild mission catalog unavailable');
  return { ...active, squares, masters };
}

async function verifiedContributions(db, card) {
  return db`select m.player_id,i.native_user_id as user_id,p.display_name as name,r.player_rank as rank,
    (select count(*)::integer from saomd.mission_login_days d where d.player_id=m.player_id
      and d.day>= (greatest(m.joined_at,${card.starts_at}::timestamptz) at time zone 'Asia/Singapore')::date
      and d.day< ( ${card.ends_at}::timestamptz at time zone 'Asia/Singapore')::date + 1) as login_days,
    (select count(*)::integer from saomd.guild_activity_runs q
      where q.guild_id=m.guild_id and q.player_id=m.player_id
        and q.cleared_at>=greatest(m.joined_at,${card.starts_at}::timestamptz)
        and q.cleared_at<${card.ends_at}) as extra_count
    from saomd.guild_members m join saomd.players p on p.id=m.player_id
    join saomd.player_progress r on r.player_id=m.player_id
    join saomd.multiplayer_identities i on i.player_id=m.player_id
    where m.guild_id=${card.guild_id}`;
}

export function completedGuildLines(positions) {
  const line = (start, step) => [0, 1, 2, 3].every(i => positions.has(start + i * step));
  const complete = (start, step, spacing) => [1, 2, 3, 4].filter(i => line(start + (i - 1) * spacing, step));
  return { col: complete(1, 4, 1), row: complete(1, 1, 4),
    diagonal: [line(1, 5) ? 1 : 0, line(4, 3) ? 2 : 0].filter(Boolean) };
}

const lineCount = lines => lines.col.length + lines.row.length + lines.diagonal.length;

async function missionState(db, player, card) {
  const actors = await verifiedContributions(db, card);
  const battles = await db`select b.player_id,b.quest_id,b.difficulty,b.elapsed_ms,b.parries,b.combo,b.deaths,
      b.max_rarity,b.defeated_master_ids,b.coop_session_id
    from saomd.guild_mission_battles b join saomd.guild_members m
      on m.guild_id=b.guild_id and m.player_id=b.player_id and m.joined_at<=b.cleared_at
    where b.guild_id=${card.guild_id} and b.cleared_at>=${card.starts_at} and b.cleared_at<${card.ends_at}`;
  const awards = await db`select award_kind,award_id from saomd.guild_mission_awards
    where window_id=${card.id} and player_id=${player}`;
  const claimed = new Set(awards.filter(a => a.award_kind === 'square').map(a => a.award_id));
  const tiers = new Set(awards.filter(a => a.award_kind === 'line').map(a => a.award_id));
  const contributions = new Map();
  const records = card.squares.map(mission => {
    const id = mission.master_mission_id;
    const rule = guildMissionCondition(mission, card.masters);
    const { current, values: counts } = evaluateGuildMission(rule, actors, battles);
    const values = actors.map(actor => ({
      user_id: actor.user_id, name: actor.name, rank: actor.rank,
      value: counts.get(actor.player_id) ?? 0,
    })).filter(actor => actor.value > 0).sort((a, b) => b.value - a.value || a.user_id - b.user_id);
    contributions.set(id, values);
    const eligible = current >= rule.target;
    return { group_id: card.card, position: id % 100, master_mission_id: id,
      start_date: epoch(card.starts_at), expire_date: epoch(card.ends_at), expire_date_guild_mission: epoch(card.ends_at),
      best_contribution_user: values[0] ?? { user_id: 0, name: '', rank: 0 },
      target_value: rule.target, current_value: current, progress: Math.min(current, rule.target),
      status: claimed.has(id) ? 2 : eligible ? 1 : 0, bingo_status: 0 };
  });
  return { records, contributions, claimed, tiers };
}

export async function guildMissionList(db, player) {
  const card = await activeCard(db, player);
  return { data: card ? (await missionState(db, player, card)).records : [] };
}

export async function guildMissionContributions(db, player, mission) {
  const card = await activeCard(db, player);
  if (!card || !card.squares.some(m => m.master_mission_id === mission))
    throw new GuildError(404, 'Guild mission unavailable');
  const state = await missionState(db, player, card);
  return { data: state.contributions.get(mission) };
}

export async function guildBingoRewards(db, player, group) {
  const card = await activeCard(db, player);
  if (!card || card.card !== group) throw new GuildError(404, 'Guild bingo unavailable');
  const state = await missionState(db, player, card);
  const lines = completedGuildLines(new Set(state.records.filter(r => r.status === 2).map(r => r.position)));
  return { data: { bingo_count: lineCount(lines), reward: Array.from({ length: 10 }, (_, index) => ({
    id: index + 1, line_count: index + 1, master_reward_group_id: bonusGroup(index + 1),
    is_completed: Number(state.tiers.has(index + 1)),
  })) } };
}

async function queueRewards(tx, player, card, kind, awardId, group) {
  const [row] = await tx`select r.payload->'contents' as contents from saomd.master_records r
    join saomd.asset_sources s on s.name=r.source_name and s.source_sha256=${rewardsHash}
    where r.source_name='reward_content' and r.payload->>'group_id'=${String(group)}`;
  if (!row?.contents?.length) throw new GuildError(503, 'Guild reward unavailable');
  let gifts = 0;
  for (const reward of row.contents) {
    const { reward_type: type, reward_id: id, amount } = reward;
    if (!Number.isSafeInteger(amount) || amount < 1) throw new GuildError(503, 'Invalid Guild reward');
    if (type === 16 && id === 300001 && kind === 'line') {
      await tx`update saomd.guilds set building_points=building_points+${amount} where id=${card.guild_id}`;
      continue;
    }
    if (![1, 3, 4, 101].includes(type)) throw new GuildError(503, 'Unsupported Guild reward');
    const inserted = await tx`insert into saomd.gifts(player_id,source_key,reason_id,reward_type,reward_id,amount)
      values(${player},${'guild-mission:'+card.id+':'+kind+':'+awardId+':'+reward.content_id},
      ${kind === 'square' ? 410 : 411},${type},${id},${amount}) on conflict(player_id,source_key) do nothing returning id`;
    gifts += inserted.length;
  }
  return gifts;
}

export async function claimGuildMissions(db, player) {
  return db.begin(async tx => {
    const guild = await lockGuildForMember(tx, player);
    const card = await activeCard(tx, player);
    if (!card || card.guild_id !== guild.id) throw new GuildError(404, 'Guild missions unavailable');
    const state = await missionState(tx, player, card);
    const eligible = state.records.filter(row => row.status === 1);
    const previouslyClaimed = new Set(state.records.filter(row => row.status === 2).map(row => row.position));
    const previousLines = completedGuildLines(previouslyClaimed);
    const lines = completedGuildLines(new Set([...previouslyClaimed, ...eligible.map(row => row.position)]));
    const ids = [], bonuses = [];
    let gifts = 0;
    const award = async (kind, id, group) => {
      await tx`insert into saomd.guild_mission_awards(window_id,guild_id,player_id,award_kind,award_id)
        values(${card.id},${guild.id},${player},${kind},${id})`;
      gifts += await queueRewards(tx, player, card, kind, id, group);
    };
    for (const row of eligible) {
      const id = row.master_mission_id;
      await award('square', id, card.masters.get(id).reward_id);
      ids.push(id);
    }
    for (let tier = 1; tier <= lineCount(lines); ++tier) {
      if (state.tiers.has(tier)) continue;
      const group = bonusGroup(tier);
      await award('line', tier, group);
      bonuses.push(group);
    }
    return { data: { ids, received_bingo_reward_group_ids: bonuses, bingo_status: lineCount(lines),
      new_bingo_line: Object.fromEntries(Object.entries(lines).map(([key, value]) =>
        [key, value.filter(line => !previousLines[key].includes(line))])),
      new_added_gift_count: gifts, received_rewards: [] } };
  });
}
