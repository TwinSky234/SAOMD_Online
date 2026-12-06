export function guildMissionCondition(mission, masters) {
  const rules = mission.clear_conditions.split(',');
  const [first, second, third] = rules.map(Number);
  if (mission.mission_type === 95) {
    const reference = masters.get(first);
    const [quest, limit] = (reference?.clear_conditions ?? '').split(',').map(Number);
    switch (reference?.mission_type) {
      case 137: return { kind: 'login', target: second, days: quest };
      case 128: return { kind: 'team', target: second, quest, timeMs: limit * 1000 };
      case 132: return { kind: 'team', target: second, quest, rarity: limit };
    }
  }
  switch (mission.mission_type) {
    case 101: return { kind: 'coop', target: first };
    case 115: return { kind: 'extra', target: first };
    case 118: return { kind: 'parry', target: first };
    case 119: return { kind: 'combo', target: first };
    case 121: return { kind: 'no-down', target: third, quest: first, difficulty: second };
    case 138: return { kind: 'team', target: second, quest: first, timeMs: third * 1000 };
    case 139: return { kind: 'team', target: second, quest: first, combo: third };
    case 140: return { kind: 'defeat', target: second, enemyIds: new Set(rules[0].split('-').map(Number)) };
    default: throw new Error('Unrecognized archived Guild mission');
  }
}

export function evaluateGuildMission(rule, actors, battles) {
  const values = new Map();
  const add = (player, value) => {
    if (value > 0) values.set(player, (values.get(player) ?? 0) + value);
  };
  if (rule.kind === 'login' || rule.kind === 'extra') {
    for (const actor of actors) add(actor.player_id, rule.kind === 'login' ? actor.login_days : actor.extra_count);
    const amounts = [...values.values()];
    const current = rule.kind === 'login' ? amounts.filter(n => n >= rule.days).length : sum(amounts);
    return { current, values };
  }
  if (rule.kind === 'team') {
    const sessions = new Map();
    for (const row of battles) {
      if (!row.coop_session_id || row.quest_id !== rule.quest ||
          rule.timeMs !== undefined && row.elapsed_ms >= rule.timeMs ||
          rule.rarity !== undefined && (row.max_rarity === null || row.max_rarity > rule.rarity)) continue;
      if (!sessions.has(row.coop_session_id)) sessions.set(row.coop_session_id, []);
      sessions.get(row.coop_session_id).push(row);
    }
    let current = 0;
    for (const team of sessions.values()) {
      if (rule.combo !== undefined && !team.some(row => row.combo >= rule.combo)) continue;
      current = Math.max(current, team.length);
      for (const row of team) add(row.player_id, 1);
    }
    return { current, values };
  }
  const sessionKills = new Map();
  let soloKills = 0;
  for (const row of battles) {
    let value;
    switch (rule.kind) {
      case 'coop': value = Number(!!row.coop_session_id); break;
      case 'parry': value = row.parries; break;
      case 'combo': value = row.combo; break;
      case 'no-down':
        value = Number(row.quest_id === rule.quest && row.difficulty === rule.difficulty && row.deaths === 0);
        break;
      case 'defeat':
        value = row.defeated_master_ids.filter(id => rule.enemyIds.has(id)).length;
        if (row.coop_session_id) sessionKills.set(row.coop_session_id, Math.max(sessionKills.get(row.coop_session_id) ?? 0, value));
        else soloKills += value;
        break;
    }
    add(row.player_id, value);
  }
  return { current: rule.kind === 'defeat' ? soloKills + sum(sessionKills.values()) : sum(values.values()), values };
}

const sum = values => [...values].reduce((total, value) => total + value, 0);
