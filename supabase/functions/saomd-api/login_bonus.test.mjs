import assert from "node:assert/strict";
import test from "node:test";
import { collectLoginBonus } from "./login_bonus.mjs";

const player = "returning-player";
const at = "2026-12-14T15:00:00Z";
const day = "2026-12-14";
const daily = {
  daily_bonus_campaign_id: 1,
  f001: 1,
  campaign_details: [{
    f000: 1001, f001: 1, f002: 0,
    f003: Array.from({ length: 7 }, (_, index) => ({ f001: index + 1, reward_group_id: 101 + index })),
  }],
};
const comeback = {
  daily_bonus_campaign_id: 190,
  campaign_name: "Comeback Bonus",
  f001: 3,
  campaign_details: [{
    f000: 190001, f001: 1, f002: 1,
    f003: Array.from({ length: 5 }, (_, index) => ({ f001: index + 1, reward_group_id: 911701 + index })),
  }],
};
const schedule = { campaign_id: 190, opens: 1796655600, closes: 1799074800 };
const crystal = { group: 911705, content_id: 91170501, reward_type: 1, reward_id: 30041, amount: 10 };

function loginDatabase({
  eligible = true, priorDay = "2026-12-13", priorRewardDay = 4,
  campaign = comeback, activeSchedule = schedule, rewards = [crystal],
} = {}) {
  const inserts = [];
  async function tx(raw, ...values) {
    const query = raw.join("?");
    if (query.includes("for update")) return [{ id: player }];
    if (query.includes("with clock")) return [{ instant: at, day, next_reset: Date.parse(at) / 1000 + 86400 }];
    if (query.includes("from saomd.login_bonus_campaign_schedule")) return eligible ? [activeSchedule] : [];
    if (query.includes("collection='daily_bonus_campaigns'")) {
      return (eligible ? [daily, campaign] : [daily]).map(payload => ({ payload }));
    }
    if (query.includes("distinct on (campaign_id)")) {
      return [...(eligible && priorDay ? [{ campaign_id: activeSchedule.campaign_id, day: priorDay, reward_day: priorRewardDay }] : []),
        { campaign_id: 1, day, reward_day: 1 }];
    }
    if (query.includes("m.source_name='reward_content'")) {
      return [{ payload: { group_id: rewards[0].group, contents: rewards } }];
    }
    if (query.includes("insert into saomd.login_bonus_days")) inserts.push({ mark: values });
    else if (query.includes("insert into saomd.gifts")) inserts.push({ gifts: values[2] });
    else assert.fail(`Unexpected query: ${query}`);
    return [];
  }
  tx.json = value => value;
  return { db: { begin: run => run(tx) }, inserts };
}

test("an eligible fifth login queues the archived ten Comeback weapon crystals once", async () => {
  const { db, inserts } = loginDatabase();
  const reply = await collectLoginBonus(db, player, at);
  assert.deepEqual(reply.daily_bonus, [{
    master_daily_bonus_campaign_id: 190,
    current_day: { master_daily_bonus_laps_id: 190001, day_count: 5, is_final_lap: 1 },
    opened_at: schedule.opens,
    closed_at: schedule.closes,
  }]);
  assert.equal(reply.new_added_gift_count, 1);
  assert.deepEqual(inserts, [{ mark: [player, 190, day, 5] },
    { gifts: [{ key: `login-bonus:190:${day}:91170501`, type: 1, id: 30041, amount: 10 }] }]);
});

test("an ineligible, repeated, or mismatched Comeback bonus emits no gift", async () => {
  const wrongCampaign = structuredClone(comeback);
  wrongCampaign.campaign_details[0].f003[4].reward_group_id += 1;
  for (const setup of [{ eligible: false }, { priorDay: day }, { campaign: wrongCampaign }]) {
    const { db, inserts } = loginDatabase(setup);
    const reply = await collectLoginBonus(db, player, at);
    assert.deepEqual(reply.daily_bonus, []);
    assert.equal(reply.new_added_gift_count, 0);
    assert.deepEqual(inserts, []);
  }
});

test("each archived Assault Team Special Login Bonus queues one crystal and its original extra reward once", async () => {
  for (let id = 139; id <= 149; id++) {
    const diamonds = id === 142 || id === 148;
    const group = diamonds ? 9106383 : 9106382;
    const campaign = {
      daily_bonus_campaign_id: id, campaign_name: "Special Login Bonus", f001: 2,
      campaign_details: [{ f000: id * 1000 + 1, f001: 1, f002: 1,
        f003: [{ f001: 1, reward_group_id: group }] }],
    };
    const activeSchedule = { campaign_id: id, opens: Date.parse(at) / 1000, closes: Date.parse(at) / 1000 + 86400 };
    const rewards = [
      { group, content_id: group * 100 + 1, reward_type: 1, reward_id: 30006, amount: 1 },
      { group, content_id: group * 100 + 2, reward_type: diamonds ? 3 : 1, reward_id: diamonds ? 0 : 13002, amount: diamonds ? 25 : 100 },
    ];
    const open = loginDatabase({ campaign, activeSchedule, priorDay: null, rewards });
    const reply = await collectLoginBonus(open.db, player, at);
    assert.deepEqual(reply.daily_bonus, [{
      master_daily_bonus_campaign_id: id,
      current_day: { master_daily_bonus_laps_id: id * 1000 + 1, day_count: 1, is_final_lap: 1 },
      opened_at: activeSchedule.opens, closed_at: activeSchedule.closes,
    }]);
    assert.equal(reply.new_added_gift_count, 2);
    assert.deepEqual(open.inserts, [
      { mark: [player, id, day, 1] },
      { gifts: rewards.map(row => ({
        key: `login-bonus:${id}:${day}:${row.content_id}`,
        type: row.reward_type, id: row.reward_id, amount: row.amount,
      })) },
    ]);
    for (const priorDay of [day, "2026-12-13"]) {
      const repeat = loginDatabase({ campaign, activeSchedule, priorDay, priorRewardDay: 1, rewards });
      assert.equal((await collectLoginBonus(repeat.db, player, at)).new_added_gift_count, 0);
      assert.deepEqual(repeat.inserts, []);
    }
  }
});
