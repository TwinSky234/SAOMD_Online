const weekdays = [40010701, 40010101, 40010201, 40010301, 40010401, 40010501, 40010601];
const dailyEvents = [40011801, 40011901];
const permanentEvents = [40010901, 40011001, 40011101, 40019101, 40019201, 40019301, 906401,
 402701, 409101, 419701, 419801, 419901, 420001, 420101, 455101, 455201, 455301, 455401,
 455501, 455601, 455701, 455801, 456101, 456201, 475001, 701401, 702501, 702601, 702701,
 800801, 905001, 100000000, 100000001];
const dayMs = 86_400_000;
export class ExtraQuestUnavailable extends Error {}

export function utcQuestDay(time) {
 const timeMs = new Date(time).getTime();
 if (!Number.isFinite(timeMs)) throw Error('Quest schedule clock unavailable');
 const start = Math.floor(timeMs / dayMs) * dayMs;
 return {weekday: weekdays[new Date(start).getUTCDay()],
  from: new Date(start).toISOString(), until: new Date(start + dayMs).toISOString()};
}

// Crystal single-event entries and the combined list share these original quest IDs.
export function dailyExtraQuest(quest) {
 return quest >= 4001121 && quest <= 4001241 && (quest - 4001121) % 10 === 0;
}

export async function readExtraQuestEvents(tx, build, player, rankings) {
 const [clock] = await tx`select statement_timestamp() as server_time,
  not exists (select 1 from saomd.fourth_bob_finalization where event_id=460401 and closed_at is not null) as bob_open`;
 const now = new Date(clock.server_time).getTime(), day = utcQuestDay(clock.server_time);
 const [dated, originals, used] = await Promise.all([
  tx`with latest as (select distinct on (id) * from saomd.ios_content_packs order by id,revision desc)
   select p.original_content_id::integer as event_id, p.ends_at, e.payload
   from latest p join saomd.master_records e on e.source_name='event' and e.collection='items' and e.record_key=p.original_content_id::text
   where p.kind='event' and p.status='published' and p.enabled and p.dependencies_verified
    and ${build} between p.min_client_build and p.max_client_build
    and p.starts_at<=${clock.server_time} and p.ends_at>${clock.server_time}
    and exists (select 1 from saomd.ios_content_pack_files f where (f.pack_id,f.revision)=(p.id,p.revision))`,
  tx`select payload from saomd.master_records where source_name='event' and collection='items'
   and record_key=any(${[...permanentEvents, ...dailyEvents, day.weekday, ...(clock.bob_open ? [460401] : [])].map(String)}::text[])`,
  tx`select distinct quest_id::integer as quest_id from saomd.quest_rank_runs where player_id=${player}
   and quest_id between 4001121 and 4001241 and started_at>=${day.from} and started_at<${day.until}
   and receipt#>>'{identity,outcome}'='success'`
 ]);
 const seconds = end => Math.max(0, Math.floor((new Date(end).getTime()-now)/1000));
 const rows = new Map();
 const add = (id, until, banner, top) => {
  if (!rows.has(id) || rows.get(id).seconds_left < until)
   rows.set(id, {event_id:id, seconds_left:until, banner:banner??'', top:top??''});
 };
 for (const {payload:e} of originals)
  add(e.id, e.id===day.weekday || dailyEvents.includes(e.id) ? seconds(day.until) : 86400, e.banner_image, e.top_image);
 for (const {event_id, ends_at, payload:e} of dated)
  add(event_id, Math.min(86400,seconds(ends_at)), e.banner_image, e.top_image);
 for (const e of rankings) add(e.event_id, e.seconds_left, e.banner, e.top);
 return {events:[...rows.values()].filter(e=>e.seconds_left>0), daily_used:used.map(r=>r.quest_id).filter(dailyExtraQuest)};
}

export async function requireUnusedDailyQuest(tx, player, run, quest, time) {
 if (!dailyExtraQuest(quest)) return;
 const day = utcQuestDay(time);
 const used = await tx`select 1 from saomd.quest_rank_runs where player_id=${player} and quest_id=${quest}
  and run_id<>${run} and started_at>=${day.from} and started_at<${day.until}
  and receipt#>>'{identity,outcome}'='success' limit 1`;
 if (used.length) throw new ExtraQuestUnavailable('This daily Extra Quest was already cleared');
}

export async function requireScheduledExtraQuest(tx, player, quest, build, readRankings) {
 const groups = await tx`select record_key::integer as event_id from saomd.master_records
  where source_name='event_quest_2' and collection='items'
   and payload->'quests' @> jsonb_build_array(jsonb_build_object('quest_id',${quest}::integer))`;
 const catalog = await readExtraQuestEvents(tx, build, player, await readRankings(tx, build));
 const available = new Set(catalog.events.map(e=>e.event_id));
 if (!groups.some(row=>available.has(row.event_id))) throw new ExtraQuestUnavailable('This Extra Quest is outside its schedule');
}
