import {guildRankingBoard,guildRankingBuild,guildRankingEvent,hasGuildRankingDeparture,queueGuildRankingRewards} from './guild_ranking_store.mjs';

const hashes = {
 event: '99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873',
 event_quest_2: '8dd51db8cc2c222992e270eb32485b1737a9623200e3cd6b3b4d17860c4b45c4',
 event_quest_score: 'fa368c850e43757d488e033c8ff93b5b4b86f27790f2660253c04ed63f5ce10b',
 event_point_reward: 'fce6fcbacdb97fe9c8a1f6145d4e4bf86e68130647197fcdd02144e854179d34',
 event_score_reward: '245f8d91b7b5ff906183f1e1574e239487a92f33c8d7cd570221069357b5442f',
 event_ranking_reward: '192ceee623558699d5e64450cf87eb2338657b25c2f556dec96e665d9abe53ed',
 reward_content: '16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf'
};
const storyQuestMaster = 'c308f44c2e126305e6ad7017be00ab0f0888a63a6a0f90fbb405503ce2349e6b';
const storyQuestLevelMaster = 'a7753d5314997ad4e50b5e1bd8b439c3b840f8ef5d93707e9acdb148bbc685bc';
const int = (value, low, high) => Number.isSafeInteger(value) && value >= low && value <= high;
const festRankingEvents = new Set([409901,410601,412901]);

// The recovered Fest tiers use hundredths of a percent with 0.1% boundaries.
// Use the player's position among eligible entrants, rounded up to that precision.
export function festRankingPercentile(place, count) {
 if (!int(count,1,2147483647) || !int(place,1,count)) return null;
 return 10*Math.max(1,Math.ceil(1000*(place-1)/count));
}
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
  ...event.rewards,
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
 const credited = dealt * BigInt(rule.dealt_damage_multiplier) / 10000n;
 const damage = credited > penalty ? credited - penalty : 0n;
 if (damage !== BigInt(evidence.native_score)) return null;
 const cutoff = BigInt(rule.clear_bonus_time) * 1000n;
 const time = cutoff > elapsedMs ? BigInt(rule.clear_max_time_bonus) * (cutoff - BigInt(elapsedMs)) / cutoff : 0n;
 const score = BigInt(rule.clear_score) + time + damage;
 if (score > 2147483647n) return null;
 return {score:Number(score), damageScore:Number(damage)};
}
export function eventScore(rule, elapsedMs, evidence) {
 return scoreParts(rule, elapsedMs, evidence)?.score ?? null;
}

// Reconstructed awards for verified clears whose native result contains zero EP.
// Clear-score bands distinguish stages that share the same native difficulty ID.
function reconstructedEventPoints(clearScore) {
 if (clearScore >= 500000) return 500;
 if (clearScore >= 300000) return 400;
 if (clearScore >= 200000) return 300;
 if (clearScore >= 100000) return 150;
 if (clearScore >= 50000) return 100;
 if (clearScore >= 20000) return 50;
 return 25;
}

function rewardRows(event, originals) {
 return [
  ...(originals.event_point_reward?.points ?? []).filter(r => r.event_id === event)
   .map((r, i) => ({kind: 'ep', key: String(i), target: r.points, group: r.reward_group_id})),
  ...(originals.event_score_reward?.rewards ?? []).flatMap(track => track.scores.filter(r => r.event_id === event)
   .map(r => ({kind: 'score', key: String(r.f000), track: track.local_id, target: r.score, group: r.reward_group_id}))),
  ...(originals.event_ranking_reward?.rewards ?? []).filter(r => r.event_id === event)
   .map(r => ({kind: 'place', key: String(r.local_id), bracket: r.f003, target: r.minimum_required_rank,
   maximum: r.maximum_required_rank, group: r.reward_group_id,
   ...(r.f003===4 && festRankingEvents.has(event) ? {appearance:r.f006} : {})}))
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
 const rewards = rewardRows(id, originals);
 if (id===100000002 && !rewards.some(row=>row.kind==='place'||row.kind==='ep')) {
  const reconstructed = await tx`select kind, rule_id::text as key, target, maximum, reward_group_id::integer as "group"
   from saomd.reconstructed_event_ranking_rewards where event_id=${id} order by kind,rule_id`;
  rewards.push(...reconstructed.map(row=>row.kind==='place'?{...row,bracket:3}:row));
 }
 return {master: originals.event, quests: originals.event_quest_2?.quests ?? [],
  scores: originals.event_quest_score.quest_scores, rewards};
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

// Each published season selects its own master. A quest ID may occur in
// multiple events, so the client must retain the event ID alongside it.
export async function readRankingCatalog(tx, build) {
 return tx`with latest as (
  select distinct on (id) id, revision, original_content_id, status, enabled,
    dependencies_verified, source_sha256, min_client_build, max_client_build, starts_at, ends_at
  from saomd.ios_content_packs where kind='ranking' order by id, revision desc
 ), active as (
  select distinct on (original_content_id) * from latest where status='published' and enabled
    and dependencies_verified and source_sha256=${hashes.event_quest_score}
    and ${build} between min_client_build and max_client_build
    and starts_at<=statement_timestamp() and ends_at>statement_timestamp()
  order by original_content_id, starts_at desc, id
 )
 select p.original_content_id::integer as event_id, p.id as pack_id, p.revision,
   greatest(0,floor(extract(epoch from p.ends_at-statement_timestamp())))::integer as seconds_left,
   e.payload->>'banner_image' as banner,
   case when exists (
    select 1 from saomd.ios_content_pack_files header
    join saomd.ios_content_pack_files banner on (banner.pack_id,banner.revision)=(header.pack_id,header.revision)
      and (banner.sha256,banner.byte_size)=(header.sha256,header.byte_size)
    join saomd.event_rotation_art verified on (verified.logical_path,verified.sha256,verified.byte_size)=
      (banner.logical_path,banner.sha256,banner.byte_size)
    where (header.pack_id,header.revision)=(p.id,p.revision)
      and header.logical_path='en/'||(e.payload->>'top_image')
      and banner.logical_path='en/'||(e.payload->>'banner_image')
   ) then e.payload->>'banner_image' else e.payload->>'top_image' end as top,
   e.payload->>'store_label' as store_label,
   (e.payload->>'type')::integer as mode, q.payload->'quest_scores' as rules
 from active p
 join saomd.master_records e on e.source_name='event' and e.collection='items'
   and e.record_key=p.original_content_id::text
 join saomd.asset_sources es on es.name=e.source_name and es.source_sha256=${hashes.event}
 join saomd.master_records q on q.source_name='event_quest_score' and q.collection='items'
   and q.record_key=p.original_content_id::text
 join saomd.asset_sources qs on qs.name=q.source_name and qs.source_sha256=${hashes.event_quest_score}
 where e.payload->>'is_ranking'='1' and (
   e.payload->>'type' in ('3','6') or (
    e.payload->>'type'='4' and ${build}>=${guildRankingBuild}
    and p.original_content_id between 490101 and 491601
    and (p.original_content_id-490101)%100=0
   ))
 order by event_id`;
}

// Retain the clear and time score on earlier clients' acknowledged clears.
// Combat is available only when the matching attempt has native counters.
async function pilotStandings(tx, window, rule, player, requestedRun = null, event = null) {
 const rows = await tx`with completed as (
  select r.player_id, r.run_id, r.completed_at, (r.receipt#>>'{identity,duration_ms}')::integer as duration_ms,
    r.quest_id, r.difficulty,
    coalesce(a.event_points,${rankingPilot.ep}::integer) as earned_ep,
    a.score as verified_score, a.damage_dealt, a.damage_taken, a.damage_score,
    g.receipt#>'{awards,characters}' as deployed_characters
  from saomd.quest_rank_runs r
  join saomd.gameplay_receipts g on g.player_id=r.player_id and g.request_key=r.run_id and g.operation='quest'
  join saomd.players p on p.id=r.player_id and p.player_code is not null
  left join saomd.ranking_event_attempts a on a.player_id=r.player_id and a.run_id=r.run_id
    and a.pack_id=${window.id} and a.revision=${window.revision} and a.damage_dealt is not null
  where ((r.quest_id=${rule.quest_id} and r.difficulty=${rule.quest_difficulty}) or a.score is not null)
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
  select *, sum(earned_ep) over(partition by player_id) as event_points,
    row_number() over(partition by player_id order by score desc,duration_ms,completed_at,run_id) as attempt
  from scored
 ), standings as (
  select *,
    (row_number() over(order by score desc,duration_ms,completed_at,run_id,player_id))::integer as place
  from best where attempt=1
 )
 select s.place, p.display_name as name, s.score::integer, s.event_points::integer, s.duration_ms,s.quest_id,s.difficulty,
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
     select jsonb_build_object('run_id',c.run_id,'duration_ms',c.duration_ms,'earned_ep',c.earned_ep,
       'quest_id',c.quest_id,'difficulty',c.difficulty,
       'clear_bonus',${rule.clear_score}::integer,'time_bonus',c.time_bonus,'score',c.score,
       'damage_dealt',c.damage_dealt,'damage_taken',c.damage_taken,'damage_score',c.damage_score)
     from scored c where c.player_id=s.player_id and c.run_id=${requestedRun}::uuid
   ) end as requested_attempt
 from standings s join saomd.players p on p.id=s.player_id
 left join saomd.player_progress g on g.player_id=p.id
 left join saomd.multiplayer_identities m on m.player_id=p.id
 where s.place<=50 or s.player_id=${player}
 order by s.place`;
 return event ? withRankingBonuses(event,rows) : rows;
}

function withRankingBonuses(event, rows) {
 const withBonuses = row => {
  const rule = event.scores.find(q => q.quest_id===row.quest_id && q.quest_difficulty===row.difficulty);
  return rule ? {...row,clear_bonus:rule.clear_score,
   time_bonus:Math.max(0,row.score-rule.clear_score-(row.damage_score??0))} : row;
 };
 return rows.map(row=>({...withBonuses(row),
  requested_attempt:row.requested_attempt?withBonuses(row.requested_attempt):null}));
}

async function rankingStandings(tx, window, event, player, requestedRun) {
 const rows = await tx`with scored as (
  select a.*, r.quest_id, r.difficulty,
    sum(a.event_points) over(partition by a.player_id) as total_ep,
    row_number() over(partition by a.player_id order by a.score desc,a.duration_ms,a.finished_at,a.run_id) as best
  from saomd.ranking_event_attempts a
  join saomd.quest_rank_runs r on r.player_id=a.player_id and r.run_id=a.run_id
  where a.pack_id=${window.id} and a.revision=${window.revision}
 ), standings as (
  select s.*, count(*) over()::integer as group_size,
    row_number() over(order by s.score desc,s.duration_ms,s.finished_at,s.run_id,s.player_id)::integer as place
  from scored s where s.best=1
 )
 select s.place, s.group_size, p.display_name as name, s.score, s.total_ep as event_points,
   s.duration_ms, s.quest_id, s.difficulty, s.damage_dealt, s.damage_taken, s.damage_score,
   coalesce(progress.player_rank,1)::integer as user_rank, m.native_user_id::integer,
   (s.player_id=${player}) as mine,
   (select jsonb_agg(jsonb_build_object('master_character_id',c.value->'master_character_id',
      'level',c.value#>'{before,level}') order by c.slot)
    from jsonb_array_elements(case when jsonb_typeof(g.receipt#>'{awards,characters}')='array'
      then g.receipt#>'{awards,characters}' else '[]'::jsonb end) with ordinality c(value,slot)
    where c.slot<=3) as characters,
   case when s.player_id=${player} then (
     select jsonb_build_object('run_id',a.run_id,'duration_ms',a.duration_ms,'earned_ep',a.event_points,
       'quest_id',a.quest_id,'difficulty',a.difficulty,'score',a.score,'damage_dealt',a.damage_dealt,
       'damage_taken',a.damage_taken,'damage_score',a.damage_score)
     from scored a where a.player_id=s.player_id and a.run_id=${requestedRun}::uuid
   ) end as requested_attempt
 from standings s join saomd.players p on p.id=s.player_id
 left join saomd.player_progress progress on progress.player_id=s.player_id
 left join saomd.multiplayer_identities m on m.player_id=s.player_id
 left join saomd.gameplay_receipts g on g.player_id=s.player_id and g.request_key=s.run_id and g.operation='quest'
 where s.place<=50 or s.player_id=${player}
 order by s.place`;
 return withRankingBonuses(event,rows);
}

// Preserve the best earned EP total for story unlocks across event reruns.
// Only settled battle receipts count. Exchange-only credits never unlock story chapters.
export async function readRankingStoryPoints(tx, player) {
 return tx`with source_pins(name,sha256) as (
  values ('event',${hashes.event}::text), ('event_quest_2',${hashes.event_quest_2}),
    ('event_point_reward',${hashes.event_point_reward}), ('reward_content',${hashes.reward_content}),
    ('quest',${storyQuestMaster}), ('quest_level',${storyQuestLevelMaster})
 ), master_is_current as (
  select count(*)=6 as valid from source_pins p
  where exists (select 1 from saomd.asset_sources s where s.name=p.name and s.source_sha256=p.sha256)
 ), regular_runs as (
  select q.run_id,q.quest_id,q.difficulty,q.started_at,q.completed_at,
    (q.receipt#>>'{identity,duration_ms}')::integer as duration_ms
  from saomd.quest_rank_runs q
  join saomd.gameplay_receipts g on (g.player_id,g.request_key)=(q.player_id,q.run_id)
  where q.player_id=${player} and q.receipt#>>'{identity,outcome}'='success'
    and q.receipt#>>'{identity,duration_ms}' ~ '^[1-9][0-9]{0,7}$'
    and g.operation='quest' and g.receipt->>'scope'='registered-gameplay-reply'
    and g.acknowledged_at>=q.completed_at
 ), candidates as (
  select distinct r.run_id,p.id,p.revision,p.original_content_id as event_id,
   coalesce(rate.points,saomd.regular_event_ep_amount(level.data,r.duration_ms)) as points
  from regular_runs r
  join saomd.ios_content_packs p on p.kind='event' and p.status='published' and p.enabled
    and p.dependencies_verified and p.source_sha256=${hashes.event}
    and r.started_at>=p.starts_at and r.completed_at<p.ends_at
  join saomd.master_records e on e.source_name='event' and e.collection='items' and e.record_key=p.original_content_id::text
    and e.payload->>'is_ranking'='0' and e.payload->>'type' in ('3','6','8')
  join saomd.master_records ep on ep.source_name='event_point_reward' and ep.collection='items' and ep.record_key=e.record_key
  join saomd.master_records members on members.source_name='event_quest_2' and members.collection='items' and members.record_key=e.record_key
    and members.payload->'quests' @> jsonb_build_array(jsonb_build_object('event_id',p.original_content_id,'quest_id',r.quest_id))
  join saomd.master_records quest on quest.source_name='quest' and quest.collection='items' and quest.record_key=r.quest_id::text and lower(quest.payload->>'type')='quest'
  join saomd.master_records levels on levels.source_name='quest_level' and levels.collection='items' and levels.record_key=r.quest_id::text
  cross join lateral jsonb_array_elements(levels.payload->'levels') level(data)
  left join saomd.verified_event_ep_exchange_quest_rates rate on
    (rate.pack_id,rate.revision,rate.quest_id,rate.difficulty)=(p.id,p.revision,r.quest_id,r.difficulty)
  where level.data->'difficulty'=to_jsonb(r.difficulty) and (select valid from master_is_current)
    and exists (
      select 1
      from jsonb_array_elements(ep.payload->'points') milestone
      join saomd.master_records reward on reward.source_name='reward_content' and reward.collection='items'
        and reward.payload->>'group_id'=milestone->>'reward_group_id'
      cross join lateral jsonb_array_elements(reward.payload->'contents') story
      where milestone->'event_id'=to_jsonb(p.original_content_id) and story->>'reward_type'='11'
        and members.payload->'quests' @> jsonb_build_array(jsonb_build_object('event_id',p.original_content_id,'quest_id',story->'reward_id'))
    )
 ), unambiguous as (
  select c.*, count(*) over (partition by run_id) as matches
  from candidates c
 ), regular_totals as (
  select event_id,sum(points) as points from unambiguous where matches=1 group by event_id,id,revision
 ), season_totals as (
  select p.original_content_id as event_id,sum(a.event_points) as points
  from saomd.ranking_event_attempts a join saomd.ios_content_packs p
    on (p.id,p.revision)=(a.pack_id,a.revision)
  where a.player_id=${player} and p.kind='ranking' and p.source_sha256=${hashes.event_quest_score}
  group by p.original_content_id,a.pack_id,a.revision
  union all
  select event_id,points from regular_totals
 )
 select event_id::integer,least(max(points),2147483647)::integer as points
 from season_totals where points>0 group by event_id order by event_id`;
}

export async function readRankingEvent(tx, player, id, requestedRun = null) {
 const event = await originalEvent(tx, id);
 if (!event) return null;
 const scheduled = await season(tx, id);
 if (event.master.type===4&&guildRankingEvent(id)) {
  const guild=await guildRankingBoard(tx,scheduled,player);
  const groups=await rewardContents(tx,event.rewards);
  const rewards=event.rewards.map(r=>({...r,rewards:groups.get(r.group)??[]}));
  return {version:1,scope:'registered-ranking-event',player_id:player,event_id:id,name:event.master.name,
   mode:4,ep_source:'guild-scores',season:scheduled??null,rows:[],my_result:null,...guild,
   placement_preview:rewards.filter(r=>r.kind==='place'&&r.bracket===2),
   milestones:rewards};
 }
 const pilot = pilotRule(event, scheduled);
 const window = scheduled?.id===rankingPilot.pack&&!pilot ? null : scheduled;
 const rows = pilot ? await pilotStandings(tx, window, pilot, player, requestedRun,event) :
  window ? await rankingStandings(tx, window, event, player, requestedRun) : [];
 const rewards = seasonRewards(event, pilot);
 const byGroup = await rewardContents(tx, rewards);
 const mine = rows.find(row => row.mine);
 const attempt = mine?.requested_attempt ?? null;
 const publicRows = rows.map(({requested_attempt, ...row}) => row);
 const myResult = publicRows.find(row => row.mine) ?? null;
 if (myResult && festRankingEvents.has(id))
  myResult.placement_percentile_bps = festRankingPercentile(myResult.place,myResult.group_size);
 return {version:1, scope:'registered-ranking-event', player_id:player, event_id:id, name:event.master.name,
  mode:event.master.type, ep_source:pilot?'pilot-50-per-clear':'native-drop-event-point', season:window ?? null, rows:publicRows, my_result:myResult,
  requested_attempt:attempt, placement_preview:event.rewards.filter(r=>r.kind==='place'),
  ...(pilot ? {quest_id:pilot.quest_id, difficulty:pilot.quest_difficulty} : {}),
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
 const guild=event?.master.type===4&&guildRankingEvent(evidence.event_id);
 if (!event || (!guild&&![3,6].includes(event.master.type))) return null;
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
 if (guild&&!await hasGuildRankingDeparture(tx,player,run,window)) return null;
 const rules = event.scores.filter(q => q.event_id === evidence.event_id &&
  q.quest_id === owned.quest_id && q.quest_difficulty === owned.difficulty);
 if (rules.length !== 1) return null;
 const score = scoreParts(rules[0], owned.elapsed, evidence);
 if (!score) return null;
 const legacyPilotQuest=pilot&&pilot.quest_id===owned.quest_id&&pilot.quest_difficulty===owned.difficulty;
 const points = guild ? 0 : (legacyPilotQuest ? rankingPilot.ep :
  evidence.event_points || reconstructedEventPoints(rules[0].clear_score));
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


export function eligibleRankingMilestones(milestones, standing, closed, eventID) {
 if (!standing) return [];
 const immediate = milestones.filter(r => (r.kind === 'ep' && standing.total_ep >= r.target) ||
  (r.kind === 'score' && r.key === 'pilot-first' && standing.score >= r.target));
 const percentile = festRankingEvents.has(eventID) ? festRankingPercentile(standing.place,standing.group_size) : null;
 const placement = closed ? milestones.filter(r => {
  if (r.kind !== 'place') return false;
  const position = r.bracket === 3 ? standing.place : (r.bracket === 4 ? percentile : null);
  return position !== null && position >= r.target && position <= r.maximum;
 }) : [];
 return placement.length === 1 ? [...immediate, placement[0]] : immediate;
}

async function queueSeasonRewards(tx, player, window, requireClosed) {
 const event = await originalEvent(tx, window.original_content_id);
 if (!event || ![3,6].includes(event.master.type)) return 0;
 // Wait for any last in-flight score before using the final placement.
 const state = (await tx`select enabled and status='published' as enabled, clock_timestamp()>=ends_at as closed
  from saomd.ios_content_packs where id=${window.id} and revision=${window.revision} for update`)[0];
 if (!state?.enabled || (requireClosed && !state.closed)) return 0;
 const pilot = pilotRule(event, window);
 if (window.id===rankingPilot.pack && !pilot) return 0;
 const standing = pilot ? (await pilotStandings(tx, window, pilot, player)).find(row => row.mine) : (await tx`select s.place, s.total_ep,
  case when ${festRankingEvents.has(event.master.id)} then (select count(*) from saomd.ranking_event_standings t
   where (t.pack_id,t.revision)=(s.pack_id,s.revision)) end as group_size
  from saomd.ranking_event_standings s where s.pack_id=${window.id} and s.revision=${window.revision}
  and s.player_id=${player}`)[0];
 const milestones = eligibleRankingMilestones(seasonRewards(event, pilot),
  pilot && standing ? {...standing,total_ep:standing.event_points} : standing, state.closed, event.master.id);
 const contents = await rewardContents(tx, milestones);
 const gifts = milestones.flatMap(row => (contents.get(row.group) ?? []).filter(r =>
   ([1,3,4,101].includes(r.type) || (row.kind==='place' && r.type===2)) && int(r.content_id, 1, 4294967295) &&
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

export async function queueRankingRewards(tx, player, id) {
 const window = await season(tx, id);
 if(guildRankingEvent(id))return queueGuildRankingRewards(tx,window,player);
 return window ? queueSeasonRewards(tx, player, {...window,original_content_id:id},false) : 0;
}

export async function queueClosedRankingRewards(tx, player) {
 const windows = await tx`with latest as (
  select distinct on (id) id,revision,original_content_id::integer,starts_at,ends_at,
    status,enabled,dependencies_verified,source_sha256
  from saomd.ios_content_packs where kind='ranking' order by id,revision desc
 )
 select p.id,p.revision,p.original_content_id,p.starts_at,p.ends_at
 from latest p
 where p.status='published' and p.enabled and p.dependencies_verified and p.source_sha256=${hashes.event_quest_score}
  and p.ends_at<=statement_timestamp()
  and (exists(select 1 from saomd.ranking_event_attempts a
    where (a.pack_id,a.revision,a.player_id)=(p.id,p.revision,${player}))
   or (p.id=${rankingPilot.pack} and p.revision=${rankingPilot.revision} and exists(
    select 1 from saomd.quest_rank_runs r where r.player_id=${player}
     and r.quest_id=${rankingPilot.quest} and r.difficulty=${rankingPilot.difficulty}
     and r.started_at>=p.starts_at and r.completed_at<p.ends_at
     and r.receipt#>>'{identity,outcome}'='success')))
  and not exists(select 1 from saomd.gifts g where g.player_id=${player}
   and starts_with(g.source_key,'ranking:'||p.id||':'||p.revision||':place:'))
 order by p.id,p.revision`;
 let count=0;
 for(const window of windows)count+=await queueSeasonRewards(tx,player,window,true);
 return count;
}
