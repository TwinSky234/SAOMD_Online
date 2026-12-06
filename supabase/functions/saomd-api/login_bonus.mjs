const campaignHash = "f5106f7d342d02aab69df95cc8afcf83a7dff19a14f0f2d069fba4228f4f9054";
const rewardHash = "16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf";
const int = (value, min, max = 2147483647) => Number.isInteger(value) && value >= min && value <= max;
const comebackCampaignID = 190;

function archivedCampaign(data) {
  const id = data?.daily_bonus_campaign_id;
  const laps = data?.campaign_details;
  if (!int(id, 1) || !Array.isArray(laps) || laps.length !== 1) return null;
  const [lap] = laps;
  const daily = id === 1;
  const comeback = id === comebackCampaignID;
  if (!int(lap?.f000, 1) || lap.f001 !== 1 || data.f001 !== (daily ? 1 : comeback ? 3 : 2) ||
      lap.f002 !== (daily ? 0 : 1)) return null;
  if (!Array.isArray(lap.f003) || !int(lap.f003.length, 1, 90) || (daily && lap.f003.length !== 7)) return null;
  const days = [...lap.f003].sort((a, b) => a.f001 - b.f001);
  if (days.some((row, index) => row.f001 !== index + 1 || !int(row.reward_group_id, 1))) return null;
  if (comeback && (data.campaign_name !== "Comeback Bonus" || lap.f000 !== 190001 || days.length !== 5 ||
      days.some((row, index) => row.reward_group_id !== 911701 + index))) return null;
  return { id, daily, lap: lap.f000, days };
}

function giftContents(group, contents) {
  if (!Array.isArray(contents) || !contents.length || contents.length > 64) return null;
  const ids = new Set();
  for (const row of contents) {
    if (row.group !== group || !int(row.content_id, 1, 4294967295) || ids.has(row.content_id) ||
        ![1, 3, 4, 101].includes(row.reward_type) || !int(row.amount, 1) ||
        !int(row.reward_id, row.reward_type === 3 || row.reward_type === 4 ? 0 : 1)) return null;
    ids.add(row.content_id);
  }
  return contents;
}

export async function collectLoginBonus(db, player, testTime = null) {
  return db.begin(async tx => {
    // Serialize logins for the same account, including simultaneous devices.
    const [owner] = await tx`select id from saomd.players where id=${player} and player_code is not null for update`;
    if (!owner) throw Error("Registered account required");
    const [clock] = await tx`with clock as (select coalesce(${testTime}::timestamptz, clock_timestamp()) as instant)
      select instant, ((instant at time zone 'UTC')-interval '15 hours')::date::text as day,
        extract(epoch from ((((instant at time zone 'UTC')-interval '15 hours')::date+1+time '15:00') at time zone 'UTC'))::int as next_reset
      from clock`;
    // The archived Comeback schedule specifies the five rewards but not inactivity.
    // Measure eligibility once against the days preceding the campaign opening.
    const schedules = await tx`select s.campaign_id, extract(epoch from s.starts_at)::int as opens,
      extract(epoch from s.ends_at)::int as closes from saomd.login_bonus_campaign_schedule s
      where s.enabled and s.starts_at<=${clock.instant} and s.ends_at>${clock.instant}
      and (s.campaign_id<>${comebackCampaignID} or exists (
        select 1 from saomd.players p where p.id=${player} and p.created_at<=s.starts_at-interval '30 days'
        and not exists (select 1 from saomd.login_bonus_days l where l.player_id=p.id and l.campaign_id=1
          and l.bonus_day>=((s.starts_at at time zone 'UTC')-interval '15 hours')::date-30
          and l.bonus_day<((s.starts_at at time zone 'UTC')-interval '15 hours')::date)
      )) order by s.campaign_id for share of s`;
    const scheduled = new Map(schedules.map(row => [row.campaign_id, row]));
    const campaignIDs = [1, ...scheduled.keys()];
    const [archives, previous] = await Promise.all([
      tx`select m.payload from saomd.master_records m join saomd.asset_sources a on a.name=m.source_name
        where m.source_name='daily_bonus_campaign' and m.collection='daily_bonus_campaigns'
          and a.source_sha256=${campaignHash}
          and m.payload->>'daily_bonus_campaign_id'=any(${campaignIDs.map(String)}::text[])`,
      tx`select distinct on (campaign_id) campaign_id, bonus_day::text as day, reward_day
        from saomd.login_bonus_days where player_id=${player} and campaign_id=any(${campaignIDs}::int[])
        order by campaign_id,bonus_day desc`,
    ]);
    const last = new Map(previous.map(row => [row.campaign_id, row]));
    const choices = [];
    for (const { payload } of archives) {
      const campaign = archivedCampaign(payload);
      if (!campaign) continue;
      const prior = last.get(campaign.id);
      if (prior?.day >= clock.day) continue;
      const day = (prior?.reward_day ?? 0) + 1;
      const nextDay = campaign.daily ? (day - 1) % 7 + 1 : day;
      if (nextDay > campaign.days.length) continue;
      choices.push({ campaign, day: nextDay, group: campaign.days[nextDay - 1].reward_group_id });
    }
    const groups = [...new Set(choices.map(row => String(row.group)))];
    const archiveRewards = groups.length ? await tx`select m.payload from saomd.master_records m
      join saomd.asset_sources a on a.name=m.source_name where m.source_name='reward_content'
        and m.collection='items' and a.source_sha256=${rewardHash}
        and m.payload->>'group_id'=any(${groups}::text[])` : [];
    const byGroup = new Map(archiveRewards.map(({ payload }) => [payload.group_id, giftContents(payload.group_id, payload.contents)]));
    const daily_bonus = [];
    const gifts = [];
    for (const { campaign, day, group } of choices.sort((a, b) => a.campaign.id - b.campaign.id)) {
      const contents = byGroup.get(group);
      if (!contents) {
        if (campaign.daily) throw Error("Original Daily Bonus rewards unavailable");
        continue;
      }
      const schedule = scheduled.get(campaign.id);
      await tx`insert into saomd.login_bonus_days(player_id,campaign_id,bonus_day,reward_day)
        values(${player},${campaign.id},${clock.day},${day})`;
      for (const row of contents) gifts.push({
        key: `login-bonus:${campaign.id}:${clock.day}:${row.content_id}`,
        type: row.reward_type, id: row.reward_id, amount: row.amount,
      });
      daily_bonus.push({
        master_daily_bonus_campaign_id: campaign.id,
        current_day: { master_daily_bonus_laps_id: campaign.lap, day_count: day, is_final_lap: campaign.daily ? 0 : 1 },
        opened_at: schedule?.opens ?? 0,
        closed_at: schedule?.closes ?? 0,
      });
    }
    if (gifts.length) await tx`insert into saomd.gifts(player_id,source_key,reason_id,reward_type,reward_id,amount,expires_at)
      select ${player},g.key,9001,g.type,g.id,g.amount,${clock.instant}::timestamptz+interval '30 days'
      from jsonb_to_recordset(${tx.json(gifts)}) as g(key text,type smallint,id bigint,amount bigint)`;
    return { daily_bonus, new_added_gift_count: gifts.length, received_rewards: {},
      seconds_until_reset: Math.min(86400, Math.max(1, Math.ceil(clock.next_reset - new Date(clock.instant).getTime() / 1000))) };
  });
}
