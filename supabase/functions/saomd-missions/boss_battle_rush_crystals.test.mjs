import assert from 'node:assert/strict';
import test from 'node:test';
import {readBossBattleRushCrystalMission} from './boss_battle_rush_crystals.mjs';

const player = '11111111-1111-4111-8111-111111111111';
const mission = 423703;
const now = new Date('2026-12-15T00:00:00Z');
const active = {id:'event-423701-20261216',ends_at:'2026-12-21T00:00:00Z',cleared:false,rewards:[
 {reward_type:1,reward_id:30122,amount:10,content_id:96580101},
 {reward_type:1,reward_id:30123,amount:10,content_id:96580102},
]};

function fixture(rows) {
 return async (strings,...values) => {
  const query = strings.join('?');
  assert.equal(values[0],player);
  assert.match(query,/settled\.acknowledged_at>=r\.completed_at/);
  assert.match(query,/settled\.receipt#>>'\{request,selection,run_id\}'=r\.run_id::text/);
  assert.match(query,/r\.receipt#>>'\{identity,outcome\}'='success'/);
  assert.match(query,/'\{identity,duration_ms\}'\)::integer<300000/);
  assert.match(query,/"clear_s_rank_time":300/);
  assert.match(query,/newer\.revision>p\.revision/);
  assert.match(query,/p\.starts_at<=\? and p\.ends_at>\?/);
  return rows;
 };
}

test('the original Boss Battle Rush mission allows both ten-crystal rewards only after a settled S clear', async () => {
 const [pending] = await readBossBattleRushCrystalMission(fixture([active]),player,now,61113,[]);
 assert.equal(pending.row.id,mission);
 assert.equal(pending.row.status,0);
 assert.equal(pending.row.progress,0);
 assert.equal(pending.row.expire_date,Date.parse(active.ends_at)/1000);
 const tx = fixture([{...active,cleared:true}]);
 const [earned] = await readBossBattleRushCrystalMission(tx,player,now,61113,[]);
 assert.equal(earned.row.status,1);
 assert.deepEqual(earned.rewards,active.rewards.map(({reward_type,reward_id,amount})=>({reward_type,reward_id,amount})));
 const [already] = await readBossBattleRushCrystalMission(tx,player,now,61113,[{kind:'normal',id:mission,period:earned.period}]);
 assert.equal(already.row.status,2);
});

test('the Boss Battle Rush mission rejects unsupported builds and unavailable or ambiguous windows', async () => {
 assert.deepEqual(await readBossBattleRushCrystalMission(()=>assert.fail('Old clients do not read the window'),player,now,61104,[]),[]);
 for (const windows of [[],[active,active]])
  assert.deepEqual(await readBossBattleRushCrystalMission(fixture(windows),player,now,61113,[]),[]);
});
