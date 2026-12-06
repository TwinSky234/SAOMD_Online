import test from 'node:test';
import assert from 'node:assert/strict';
import {eligibleRankingMilestones, festRankingPercentile, rankingPilot, saveRankingResult} from './ranking_event_store.mjs';

const player = '11111111-1111-4111-8111-111111111111';
const run = '22222222-2222-4222-8222-222222222222';

test('Fest rewards use recovered percentage brackets and preserve normal place rewards', () => {
 const gold={kind:'place',bracket:4,target:10,maximum:300};
 const silver={kind:'place',bracket:4,target:310,maximum:500};
 const first={kind:'place',bracket:3,target:1,maximum:1};
 assert.equal(festRankingPercentile(1,1),10);
 assert.equal(festRankingPercentile(31,1000),300);
 assert.equal(festRankingPercentile(32,1000),310);
 assert.equal(festRankingPercentile(2,1),null);
 assert.deepEqual(eligibleRankingMilestones([gold,silver],{place:31,group_size:1000},true,409901),[gold]);
 assert.deepEqual(eligibleRankingMilestones([gold,silver],{place:32,group_size:1000},true,409901),[silver]);
 assert.deepEqual(eligibleRankingMilestones([gold,silver],{place:31,group_size:1000},false,409901),[]);
 assert.deepEqual(eligibleRankingMilestones([gold,first],{place:1,group_size:1},true,404301),[first]);
});
const hashes = {
 event: '99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873',
 event_quest_2: '8dd51db8cc2c222992e270eb32485b1737a9623200e3cd6b3b4d17860c4b45c4',
 event_quest_score: 'fa368c850e43757d488e033c8ff93b5b4b86f27790f2660253c04ed63f5ce10b'
};

function fixture({clearScore = 20000, pilot = false} = {}) {
 const event = pilot ? rankingPilot.event : 404301;
 const quest = pilot ? rankingPilot.quest : 4043021;
 const window = {
  id: pilot ? rankingPilot.pack : 'ranking-test',
  revision: 1, open: true,
  starts_at: '2026-11-20T00:00:00Z', ends_at: '2026-11-27T00:00:00Z'
 };
 const rule = {
  event_id: event, quest_id: quest, quest_difficulty: 1, clear_score: clearScore,
  clear_max_time_bonus: 180000, clear_bonus_time: 120,
  received_damage_multiplier: 10000, dealt_damage_multiplier: 10000
 };
 const rows = [
  ['event', {id: event, type: 3, is_ranking: 1}],
  ['event_quest_2', {quests: [{event_id: event, quest_id: quest}]}],
  ['event_quest_score', {quest_scores: [rule]}]
 ].map(([source_name, payload]) => ({source_name, payload, source_sha256: hashes[source_name]}));
 const data = {window, locked: true, ownsClear: true, difficulty: 1, attempt: null, inserts: 0};
 const evidence = {event_id: event, event_points: 0, enemy_damage: 150, player_damage: 40, native_score: 110};
 const tx = async (strings, ...values) => {
  const query = strings.join('?').replace(/\s+/g, ' ').trim();
  if (query.startsWith('select a.score, a.event_points')) {
   assert.deepEqual(values, [player, run, event]);
   return data.attempt ? [data.attempt] : [];
  }
  if (query.startsWith('select m.source_name, m.payload')) return rows;
  if (query.startsWith('with latest as')) return [window];
  if (query.startsWith("select enabled and status='published'")) return [{open: data.locked}];
  if (query.startsWith('select r.quest_id, r.difficulty, r.completed_at')) {
   assert.match(query, /g\.acknowledged_at is not null/);
   assert.match(query, /r\.receipt#>>'\{identity,outcome\}'='success'/);
   assert.deepEqual(values, [player, run, window.starts_at, window.ends_at, window.ends_at]);
   return data.ownsClear ? [{quest_id: quest, difficulty: data.difficulty, elapsed: 20000, completed_at: window.starts_at}] : [];
  }
  if (query.startsWith('insert into saomd.ranking_event_attempts')) {
   assert.match(query, /on conflict\(player_id,run_id\) do nothing/);
   data.inserts++;
   data.attempt = {score: values[2], event_points: values[3]};
   return [];
  }
  if (query.startsWith('select score, event_points from saomd.ranking_event_attempts')) {
   assert.deepEqual(values, [player, run, window.id, window.revision]);
   return [data.attempt];
  }
  throw Error('Unhandled SQL: '+query);
 };
 return {data, evidence, tx};
}

test('zero native EP receives a clear-score tier from the verified server rule', async () => {
 for (const [clearScore, expected] of [[0,25],[19999,25],[20000,50],[50000,100],
  [100000,150],[200000,300],[300000,400],[500000,500]]) {
  const {tx, evidence} = fixture({clearScore});
  const result = await saveRankingResult(tx, player, run, evidence);
  assert.equal(result.event_points, expected);
  assert.equal(result.score, clearScore + 150000 + 110);
 }
});

test('native positive EP, pilot EP and a saved replay keep their existing amounts', async () => {
 const normal = fixture();
 const evidence = {...normal.evidence, event_points: 31};
 assert.equal((await saveRankingResult(normal.tx, player, run, evidence)).event_points, 31);
 normal.data.window.open = false;
 assert.equal((await saveRankingResult(normal.tx, player, run, normal.evidence)).event_points, 31);
 assert.equal(normal.data.inserts, 1);

 const pilot = fixture({pilot: true});
 const pilotEvidence = {...pilot.evidence, event_points: 300};
 assert.equal((await saveRankingResult(pilot.tx, player, run, pilotEvidence)).event_points, rankingPilot.ep);
});

test('missing proof, a closed window, an unsupported difficulty or score mismatch cannot award EP', async () => {
 for (const block of [
  data => { data.ownsClear = false; },
  data => { data.window.open = false; },
  data => { data.locked = false; },
  data => { data.difficulty = 2; },
  (_data, evidence) => { evidence.native_score++; }
 ]) {
  const {data, evidence, tx} = fixture();
  block(data, evidence);
  assert.equal(await saveRankingResult(tx, player, run, evidence), null);
  assert.equal(data.inserts, 0);
 }
});
