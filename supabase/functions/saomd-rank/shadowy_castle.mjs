import {ExtraQuestUnavailable} from './extra_quest_schedule.mjs';

export const shadowyCastleEvent = 480101;
export const shadowyCastleBuild = 61021;
const firstQuest = 4801001;
const lastQuest = 4801040;
const milestoneHash = 'ae029a3bc327ed8e8211eb4200966edb72f98c0dd48c0acd1435bd08b0239352';
const rewardHash = '16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf';
const originalMilestones = [10,20,30,40,50,60,65,70,75,80,85,90,95,100];
const originalRewardCounts = [7,7,7,7,7,9,7,7,7,8,7,7,7,9];

export function isShadowyCastleQuest(quest) {
 return Number.isInteger(quest) && quest >= firstQuest && quest <= lastQuest;
}

export function validShadowyCastleStage(quest, stage, outcome) {
 const count = (quest - firstQuest) % 2 === 0 ? 3 : 2;
 const stageNumber = stage - quest * 100;
 return isShadowyCastleQuest(quest) && Number.isSafeInteger(stage) &&
  stageNumber >= 1 && stageNumber <= count && (outcome !== 'success' || stageNumber === count);
}

export function shadowyCastleProgress(completed) {
 let next = firstQuest;
 while (next <= lastQuest && completed.has(next)) next++;
 // Each pair of original checkpoints ends after three and then two floors.
 const count = next - firstQuest;
 const floor = Math.floor(count / 2) * 5 + (count % 2) * 3;
 return {event_id:shadowyCastleEvent, dungeon_max_floor:floor,
  dungeon_next_quest_key:next > lastQuest || floor % 20 === 0 && floor !== 0 ? 0 : next};
}

async function completedCheckpoints(tx, player) {
 const rows = await tx`select distinct quest_id::int as quest_id from saomd.quest_rank_runs
  where player_id=${player} and difficulty=1 and quest_id between ${firstQuest} and ${lastQuest}
   and completed_at is not null and receipt#>>'{identity,outcome}'='success'`;
 return new Set(rows.map(row => row.quest_id));
}

export async function readShadowyCastle(tx, player) {
 return shadowyCastleProgress(await completedCheckpoints(tx, player));
}

export async function requireShadowyCastleCheckpoint(tx, player, quest, difficulty, build, active) {
 if (!Number.isInteger(build) || build < shadowyCastleBuild || difficulty !== 1 ||
     !active.some(event => event.event_id === shadowyCastleEvent))
  throw new ExtraQuestUnavailable('Shadowy Castle is unavailable on this build or outside its schedule');
 const previous = await completedCheckpoints(tx, player);
 const floor = shadowyCastleProgress(previous).dungeon_max_floor;
 const allowed = firstQuest + Math.floor(floor / 5) * 2 + (floor % 5 === 3 ? 1 : 0);
 if (quest > allowed)
  throw new ExtraQuestUnavailable('Clear the preceding Shadowy Castle checkpoint first');
}

export async function settleShadowyCastle(tx, player, before) {
 const progress = await readShadowyCastle(tx, player);
 if (progress.dungeon_max_floor <= before.dungeon_max_floor) return {...progress, floor_reward:[]};
 const milestones = await tx`
  select (m->>'quantity')::int as floor, (m->>'reward')::int as master_reward_group_id
  from saomd.master_records r join saomd.asset_sources a on a.name=r.source_name
  cross join lateral jsonb_array_elements(r.payload->'f000') m
  where r.source_name='event_floor_reward' and r.collection='f000'
   and r.record_key=${String(shadowyCastleEvent)} and a.source_sha256=${milestoneHash}
   and (m->>'event_id')::int=${shadowyCastleEvent}
   and (m->>'quantity')::int > ${before.dungeon_max_floor}
   and (m->>'quantity')::int <= ${progress.dungeon_max_floor}
  order by floor`;
 const expected = originalMilestones.filter(floor =>
  floor > before.dungeon_max_floor && floor <= progress.dungeon_max_floor);
 if (milestones.length !== expected.length ||
     milestones.some((row,index) => row.floor !== expected[index] ||
      row.master_reward_group_id !== 8480101 + originalMilestones.indexOf(row.floor)))
  throw Error('Original Shadowy Castle milestones are unavailable');
 for (const milestone of milestones) {
  const group = String(milestone.master_reward_group_id);
  const rows = await tx`
   select c.content_id, c.reward_type, c.reward_id, c.amount
   from saomd.master_records r join saomd.asset_sources a on a.name=r.source_name
   cross join lateral jsonb_to_recordset(r.payload->'contents')
    as c(content_id bigint, "group" int, reward_type int, reward_id bigint, amount int)
   where r.source_name='reward_content' and r.collection='items' and a.source_sha256=${rewardHash}
    and r.payload->>'group_id'=${group} and c."group"=${milestone.master_reward_group_id}
   order by c.content_id`;
  if (rows.length !== originalRewardCounts[milestone.master_reward_group_id - 8480101] ||
      rows.some(row => ![1,4,101].includes(row.reward_type) || row.amount < 1))
   throw Error('Original Shadowy Castle milestone rewards are unavailable');
  for (const reward of rows) {
   const key = `floor:${shadowyCastleEvent}:${reward.content_id}`;
   await tx`insert into saomd.gifts(player_id,source_key,reason_id,reward_type,reward_id,amount)
    values(${player},${key},9001,${reward.reward_type},${reward.reward_id},${reward.amount})
    on conflict(player_id,source_key) do nothing`;
  }
 }
 return {...progress, floor_reward:milestones};
}
