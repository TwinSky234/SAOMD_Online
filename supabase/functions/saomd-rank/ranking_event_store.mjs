const hashes = {
 event: '99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873',
 event_quest_2: '8dd51db8cc2c222992e270eb32485b1737a9623200e3cd6b3b4d17860c4b45c4',
 event_quest_score: 'fa368c850e43757d488e033c8ff93b5b4b86f27790f2660253c04ed63f5ce10b',
 event_point_reward: 'fce6fcbacdb97fe9c8a1f6145d4e4bf86e68130647197fcdd02144e854179d34',
 event_score_reward: '245f8d91b7b5ff906183f1e1574e239487a92f33c8d7cd570221069357b5442f',
 event_ranking_reward: '192ceee623558699d5e64450cf87eb2338657b25c2f556dec96e665d9abe53ed',
 reward_content: '16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf'
};
const int = (value, low, high) => Number.isSafeInteger(value) && value >= low && value <= high;
export const rankingPilot = {
 event:402702, pack:'ranking-os-episode-0-pilot', revision:1, quest:4027011, difficulty:1,
 ep:50, scoreRewardGroup:3001901, scoreRewardTarget:20000
};
function pilotRule(event, window) {
 if (event.master.id !== rankingPilot.event || window?.id !== rankingPilot.pack ||
     window.revision !== rankingPilot.revision) return null;
 const rules = event.scores.filter(r => r.event_id === rankingPilot.event &&
  r.quest_id === rankingPilot.quest && r.quest_difficulty === rankingPilot.difficulty);
 const [rule] = rules;
 return rules.length === 1 && rule.clear_score === rankingPilot.scoreRewardTarget &&
  rule.clear_max_time_bonus === 180000 && rule.clear_bonus_time === 120 &&
  event.quests.some(q => q.event_id === rankingPilot.event && q.quest_id === rankingPilot.quest) ? rule : null;
}
function seasonRewards(event, pilot) {
 return pilot ? [
  ...event.rewards.filter(r => r.kind !== 'place'),
  {kind:'score', key:'pilot-first', target:rankingPilot.scoreRewardTarget, group:rankingPilot.scoreRewardGroup}
 ] : event.rewards;
}

export function validRankingEvidence(e) {
 return e && Object.keys(e).sort().join(',') === 'enemy_damage,event_id,event_points,native_score,player_damage'
  && int(e.event_id, 1, 4294967295) && int(e.event_points, 0, 1000000)
  && int(e.enemy_damage, 1, 2147483647) && [e.player_damage, e.native_score].every(n => int(n, 0, 2147483647));
}

// Preserve the damage component calculated by the pinned native battle code.
// The elapsed-time component is a reconstruction from the archived ceiling
// and cutoff. Seasons opt into this policy explicitly in the content plan.
function scoreParts(rule, elapsedMs, evidence) {
 if (!validRankingEvidence(evidence) || !int(elapsedMs, 1, 86400000) ||
   !['clear_score','clear_max_time_bonus','clear_bonus_time','received_damage_multiplier','dealt_damage_multiplier']
     .every(key => int(rule[key], 0, 4294967295))) return null;
 const dealt = BigInt(evidence.enemy_damage), taken = BigInt(evidence.player_damage);
 const penalty = taken * BigInt(rule.received_damage_multiplier) / 10000n;
 if ((dealt > penalty ? dealt - penalty : 0n) !== BigInt(evidence.native_score)) return null;
 const cutoff = BigInt(rule.clear_bonus_time) * 1000n;
 const time = cutoff > elapsedMs ? BigInt(rule.clear_max_time_bonus) * (cutoff - BigInt(elapsedMs)) / cutoff : 0n;
 const damage = dealt * BigInt(rule.dealt_damage_multiplier) / 10000n - penalty;
 const score = BigInt(rule.clear_score) + time + (damage > 0n ? damage : 0n);
 if (score > 2147483647n) return null;
 return {score:Number(score), damageScore:Number(damage > 0n ? damage : 0n)};
}
export function eventScore(rule, elapsedMs, evidence) {
 return scoreParts(rule, elapsedMs, evidence)?.score ?? null;
}

function rewardRows(event, originals) {
 return [
  ...(originals.event_point_reward?.points ?? []).filter(r => r.event_id === event)
   .map((r, i) => ({kind: 'ep', key: String(i), target: r.points, group: r.reward_group_id})),
  ...(originals.event_score_reward?.rewards ?? []).flatMap(track => track.scores.filter(r => r.event_id === event)
   .map(r => ({kind: 'score', key: String(r.f000), track: track.local_id, target: r.score, group: r.reward_group_id}))),
  ...(originals.event_ranking_reward?.rewards ?? []).filter(r => r.event_id === event)
   .map(r => ({kind: 'place', key: String(r.local_id), bracket: r.f003, target: r.minimum_required_rank,
    maximum: r.maximum_required_rank, group: r.reward_group_id}))
 ].filter(r => int(r.target, 1, 2147483647) && int(r.group, 1, 4294967295));
}

async function originalEvent(tx, id) {
 const sources = Object.keys(hashes).filter(name => name !== 'reward_content');
 const rows = await tx`select m.source_name, m.payload, s.source_sha256
  from saomd.master_records m join saomd.asset_sources s on s.name=m.source_name
  where m.source_name=any(${sources}) and m.collection='items'
    and m.record_key=${String(id)}`;
 if (rows.some(row => hashes[row.source_name] !== row.source_sha256) ||
     new Set(rows.map(r => r.source_name)).size !== rows.length) return null;
 const originals = Object.fromEntries(rows.map(row => [row.source_name, row.payload]));
 if (originals.event?.id !== id || originals.event?.is_ranking !== 1 || !originals.event_quest_score?.quest_scores?.length) return null;
 return {master: originals.event, quests: originals.event_quest_2?.quests ?? [],
  scores: originals.event_quest_score.quest_scores, rewards: rewardRows(id, originals)};
}

async function season(tx, event) {
 // A withdrawal at a newer revision must not fall back to an earlier season.
 // The source hash binds an enabled season to the exact original score master.
 return (await tx`with latest as (
  select distinct on (id) id, revision, original_content_id, status, enabled, dependencies_verified,
    source_sha256, starts_at, ends_at from saomd.ios_content_packs
  where kind='ranking' and original_content_id=${event} order by id, revision desc
 )
 select id, revision, starts_at, ends_at, (statement_timestamp() < ends_at) as open,
   greatest(0,floor(extract(epoch from ends_at-statement_timestamp())))::integer as seconds_left
 from latest where status='published' and enabled and dependencies_verified and source_sha256=${hashes.event_quest_score}
 and starts_at <= statement_timestamp() order by starts_at desc, id limit 1`)[0];
}

async function rewardContents(tx, rewards) {
 const groups = [...new Set(rewards.map(r => String(r.group)))];
 const contents = groups.length ? await tx`select m.payload from saomd.master_records m
  join saomd.asset_sources s on s.name=m.source_name
  where m.source_name='reward_content' and m.collection='items' and s.source_sha256=${hashes.reward_content}
   and m.payload->>'group_id'=any(${groups})` : [];
 const byGroup = new Map(contents.map(r => [r.payload.group_id, r.payload.contents.map(c => ({
  content_id:c.content_id, id:c.reward_id, type:c.reward_type, amount:c.amount, name:c.description
 }))]));
 return byGroup;
}

// Retain the clear and time score on earlier clients' acknowledged clears.
// Combat is available only when the matching attempt has native counters.
async function pilotStandings(tx, window, rule, player, requestedRun = null) {
 return tx`with completed as (
  select r.player_id, r.run_id, r.completed_at, (r.receipt#>>'{identity,duration_ms}')::integer as duration_ms,
    a.score as verified_score, a.damage_dealt, a.damage_taken, a.damage_score,
    g.receipt#>'{awards,characters}' as deployed_characters
  from saomd.quest_rank_runs r
  join saomd.gameplay_receipts g on g.player_id=r.player_id and g.request_key=r.run_id and g.operation='quest'
  join saomd.players p on p.id=r.player_id and p.player_code is not null
  left join saomd.ranking_event_attempts a on a.player_id=r.player_id and a.run_id=r.run_id
    and a.pack_id=${window.id} and a.revision=${window.revision} and a.damage_dealt is not null
  where r.quest_id=${rule.quest_id} and r.difficulty=${rule.quest_difficulty}
    and r.started_at>=${window.starts_at} and r.completed_at<${window.ends_at}
    and g.acknowledged_at>=r.completed_at and g.acknowledged_at<${window.ends_at}
    and r.receipt#>>'{identity,outcome}'='success'
    and r.receipt#>>'{identity,quest_id}'=r.quest_id::text
    and r.receipt#>>'{identity,difficulty}'=r.difficulty::text
 ), timed as (
  select *, (${rule.clear_max_time_bonus}::bigint *
     greatest(0,${rule.clear_bonus_time * 1000}::integer-duration_ms)/${rule.clear_bonus_time * 1000}::integer)::integer as time_bonus
  from completed where duration_ms between 1 and 86400000
 ), scored as (
  select *, coalesce(verified_score,${rule.clear_score}::integer+time_bonus) as score from timed
 ), best as (
  select *, count(*) over(partition by player_id)*${rankingPilot.ep}::bigint as event_points,
    row_number() over(partition by player_id order by score desc,duration_ms,completed_at,run_id) as attempt
  from scored
 ), standings as (
  select *,
    (row_number() over(order by score desc,duration_ms,completed_at,run_id,player_id))::integer as place
  from best where attempt=1
 )
 select s.place, p.display_name as name, s.score::integer, s.event_points::integer, s.duration_ms,
   (select count(*)::integer from standings) as group_size,
   coalesce(g.player_rank,1)::integer as user_rank, m.native_user_id::integer,
   ${rule.clear_score}::integer as clear_bonus, s.time_bonus, s.damage_dealt, s.damage_taken, s.damage_score,
   (select jsonb_agg(jsonb_build_object('master_character_id',c.value->'master_character_id',
      'level',c.value#>'{before,level}') order by c.slot)
    from jsonb_array_elements(case when jsonb_typeof(s.deployed_characters)='array'
      then s.deployed_characters else '[]'::jsonb end) with ordinality c(value,slot)
    where c.slot<=3) as characters,
   (s.player_id=${player}) as mine,
   case when s.player_id=${player} then (
     select jsonb_build_object('run_id',c.run_id,'duration_ms',c.duration_ms,'earned_ep',${rankingPilot.ep}::integer,
       'clear_bonus',${rule.clear_score}::integer,'time_bonus',c.time_bonus,'score',c.score,
       'damage_dealt',c.damage_dealt,'damage_taken',c.damage_taken,'damage_score',c.damage_score)
     from scored c where c.player_id=s.player_id and c.run_id=${requestedRun}::uuid
   ) end as requested_attempt
 from standings s join saomd.players p on p.id=s.player_id
 left join saomd.player_progress g on g.player_id=p.id
 left join saomd.multiplayer_identities m on m.player_id=p.id
 where s.place<=50 or s.player_id=${player}
 order by s.place`;
}

export async function readRankingEvent(tx, player, id, requestedRun = null) {
 const event = await originalEvent(tx, id);
 if (!event) return null;
 const scheduled = await season(tx, id);
 const pilot = pilotRule(event, scheduled);
 const window = scheduled?.id===rankingPilot.pack&&!pilot ? null : scheduled;
 const rows = pilot ? await pilotStandings(tx, window, pilot, player, requestedRun) : window ? await tx`select s.place::integer, p.display_name as name, s.score,
   s.total_ep as event_points, s.duration_ms, (s.player_id=${player}) as mine
  from saomd.ranking_event_standings s join saomd.players p on p.id=s.player_id
  where s.pack_id=${window.id} and s.revision=${window.revision} and (s.place<=50 or s.player_id=${player})
  order by s.place` : [];
 const rewards = seasonRewards(event, pilot);
 const byGroup = await rewardContents(tx, rewards);
 const mine = rows.find(row => row.mine);
 const attempt = mine?.requested_attempt ?? null;
 const publicRows = pilot ? rows.map(({requested_attempt, ...row}) => row) : rows;
 return {version:1, scope:'registered-ranking-event', player_id:player, event_id:id, name:event.master.name,
  mode:event.master.type, ep_source:pilot?'pilot-50-per-clear':'native-drop-event-point', season:window ?? null, rows:publicRows, my_result:publicRows.find(row => row.mine) ?? null,
  ...(pilot ? {requested_attempt:attempt, quest_id:pilot.quest_id, difficulty:pilot.quest_difficulty,
    placement_preview:event.rewards.filter(r=>r.kind==='place')} : {}),
  milestones:rewards.map(r => ({...r, rewards:byGroup.get(r.group) ?? []}))};
}

export async function saveRankingResult(tx, player, run, evidence) {
 if (!validRankingEvidence(evidence)) return null;
 const previous = (await tx`select a.score, a.event_points
  from saomd.ranking_event_attempts a join saomd.ios_content_packs p
    on p.id=a.pack_id and p.revision=a.revision
  where a.player_id=${player} and a.run_id=${run} and p.original_content_id=${evidence.event_id}`)[0];
 if (previous) return previous;
 const event = await originalEvent(tx, evidence.event_id);
 if (!event || ![3,6].includes(event.master.type)) return null;
 const window = await season(tx, evidence.event_id);
 if (!window?.open) return null;
 const pilot=pilotRule(event,window);
 if(window.id===rankingPilot.pack&&!pilot)return null;
 const locked = (await tx`select enabled and status='published' and clock_timestamp()<ends_at as open
  from saomd.ios_content_packs where id=${window.id} and revision=${window.revision} for share`)[0];
 if (!locked?.open) return null;
 const owned = (await tx`select r.quest_id, r.difficulty, r.completed_at,
    (r.receipt#>>'{identity,duration_ms}')::integer as elapsed
   from saomd.quest_rank_runs r join saomd.gameplay_receipts g
     on g.player_id=r.player_id and g.request_key=r.run_id and g.operation='quest' and g.acknowledged_at is not null
   where r.player_id=${player} and r.run_id=${run} and r.started_at>=${window.starts_at}
     and r.completed_at<${window.ends_at} and g.acknowledged_at>=r.completed_at
     and g.acknowledged_at<${window.ends_at} and r.receipt#>>'{identity,outcome}'='success'`)[0];
 if (!owned || !event.quests.some(q => q.quest_id === owned.quest_id)) return null;
 if(pilot&&(pilot.quest_id!==owned.quest_id||pilot.quest_difficulty!==owned.difficulty))return null;
 const rules = event.scores.filter(q => q.event_id === evidence.event_id &&
  q.quest_id === owned.quest_id && q.quest_difficulty === owned.difficulty);
 if (rules.length !== 1) return null;
 const score = scoreParts(rules[0], owned.elapsed, evidence);
 if (!score) return null;
 const points = pilot ? rankingPilot.ep : evidence.event_points;
 // Ranking uses only a matched settlement; the older practice endpoint
 // cannot create a row here. Retried native callbacks never count EP twice.
 await tx`insert into saomd.ranking_event_attempts(player_id, run_id, pack_id, revision,
    score, event_points, duration_ms, finished_at, damage_dealt, damage_taken, damage_score)
  select ${player}, ${run}, p.id, p.revision, ${score.score}, ${points},
    ${owned.elapsed}, ${owned.completed_at}, ${evidence.enemy_damage}, ${evidence.player_damage}, ${score.damageScore}
  from saomd.ios_content_packs p
  where p.id=${window.id} and p.revision=${window.revision} and p.enabled and p.status='published'
    and clock_timestamp()<p.ends_at
  on conflict(player_id,run_id) do nothing`;
 return (await tx`select score, event_points from saomd.ranking_event_attempts
  where player_id=${player} and run_id=${run} and pack_id=${window.id} and revision=${window.revision}`)[0] ?? null;
}


export function eligibleRankingMilestones(milestones, standing, closed) {
 if (!standing) return [];
 const immediate = milestones.filter(r => (r.kind === 'ep' && standing.total_ep >= r.target) ||
  (r.kind === 'score' && r.key === 'pilot-first' && standing.score >= r.target));
 // Bracket 3 is the ordinary placement table. Other original tables encode
 // team/percent conditions and stay visible in the archive without a payout.
 const placement = closed ? milestones.filter(r => r.kind === 'place' && r.bracket === 3 &&
   standing.place >= r.target && standing.place <= r.maximum) : [];
 return placement.length === 1 ? [...immediate, placement[0]] : immediate;
}

export async function queueRankingRewards(tx, player, id) {
 const event = await originalEvent(tx, id);
 if (!event || ![3,6].includes(event.master.type)) return 0;
 const window = await season(tx, id);
 if (!window) return 0;
 // Wait for any last in-flight score before using the final placement.
 const state = (await tx`select enabled and status='published' as enabled, clock_timestamp()>=ends_at as closed
  from saomd.ios_content_packs where id=${window.id} and revision=${window.revision} for update`)[0];
 if (!state?.enabled) return 0;
 const pilot = pilotRule(event, window);
 if (window.id===rankingPilot.pack && !pilot) return 0;
 const standing = pilot ? (await pilotStandings(tx, window, pilot, player)).find(row => row.mine) : (await tx`select place, total_ep from saomd.ranking_event_standings
  where pack_id=${window.id} and revision=${window.revision} and player_id=${player}`)[0];
 const milestones = eligibleRankingMilestones(seasonRewards(event, pilot),
  pilot && standing ? {...standing,total_ep:standing.event_points} : standing, state.closed);
 const contents = await rewardContents(tx, milestones);
 const gifts = milestones.flatMap(row => (contents.get(row.group) ?? []).filter(r =>
   [1,3,4,101].includes(r.type) && int(r.content_id, 1, 4294967295) &&
   int(r.id, 0, 4294967295) && int(r.amount, 1, 2147483647)).map(r => ({
    source_key:`ranking:${window.id}:${window.revision}:${row.kind}:${row.key}:${r.content_id}`,
    reason_id:row.kind==='place'?4001:3001, reward_type:r.type, reward_id:r.id, amount:r.amount
 })));
 if (!gifts.length) return 0;
 const inserted = await tx`insert into saomd.gifts (player_id,source_key,reason_id,reward_type,reward_id,amount)
  select ${player}, g.source_key, g.reason_id, g.reward_type, g.reward_id, g.amount
  from jsonb_to_recordset(${tx.json(gifts)}) as g(source_key text,reason_id integer,reward_type smallint,reward_id bigint,amount bigint)
  on conflict(player_id,source_key) do nothing returning id`;
 return inserted.length;
}
