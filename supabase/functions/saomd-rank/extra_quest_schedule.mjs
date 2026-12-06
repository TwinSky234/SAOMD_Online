const weekdays = [40010701, 40010101, 40010201, 40010301, 40010401, 40010501, 40010601];
const dailyEvents = [40011801, 40011901];
// Limited story campaigns appear through their published content-pack dates.
const permanentEvents = [40010901, 40011001, 40011101, 40019101, 40019201, 40019301, 906401,
  455101, 455201, 455301, 455401,
 455501, 455601, 455701, 455801, 456101, 456201, 475001, 701401, 702501, 702601, 702701,
 800801, 905001, 100000000, 100000001];
const eventMasterHash = '99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873';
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
  saomd.fourth_bob_is_open() as bob_open,
  (select ends_at from saomd.fourth_bob_schedule where event_id=460401) as bob_ends_at`;
 const now = new Date(clock.server_time).getTime(), day = utcQuestDay(clock.server_time);
 const [dated, originals, used] = await Promise.all([
  tx`with latest as (select distinct on (id) * from saomd.ios_content_packs order by id,revision desc)
   select p.original_content_id::integer as event_id, p.ends_at, e.payload,
    exists (
     select 1 from saomd.ios_content_pack_files header
     join saomd.ios_content_pack_files banner on (banner.pack_id,banner.revision)=(header.pack_id,header.revision)
       and (banner.sha256,banner.byte_size)=(header.sha256,header.byte_size)
     join saomd.event_rotation_art art on (art.logical_path,art.sha256,art.byte_size)=
       (banner.logical_path,banner.sha256,banner.byte_size)
     where (header.pack_id,header.revision)=(p.id,p.revision)
       and header.logical_path='en/'||(e.payload->>'top_image')
       and banner.logical_path='en/'||(e.payload->>'banner_image')
    ) as header_uses_banner
   from latest p join saomd.master_records e on e.source_name='event' and e.collection='items' and e.record_key=p.original_content_id::text
   where (p.kind='event' and p.id not like 'preview-61106-%' or (
      p.kind='scout' and ${build}::integer>=61106 and p.source_sha256=${eventMasterHash}
      and (p.id,p.original_content_id) in (('preview-61106-area',440401),('preview-61106-lesson',906301),
       ('preview-61106-lesson-radiance',811601),('preview-61106-lesson-interlude',811701),
       ('preview-61106-april',905601),('preview-61106-april-ordinal',402701),('preview-61106-april-rabbit',40010801))
      and exists (select 1 from saomd.ios_preview_audience a where a.pack_id=p.id and a.player_id=${player})
    ))
    and p.original_content_id<>460401 and p.status='published' and p.enabled and p.dependencies_verified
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
 for (const {payload:e} of originals) {
  // Season 4's original banner is in the iOS archive. Its separate top image
  // is absent from the installed manifest, and is optional for the PvP lobby.
  if (e.id===460401) {
   add(e.id, clock.bob_ends_at ? Math.min(604800, seconds(clock.bob_ends_at)) : 86400, e.banner_image, '');
  } else {
   add(e.id, e.id===day.weekday || dailyEvents.includes(e.id) ? seconds(day.until) : 86400, e.banner_image, e.top_image);
  }
 }
 for (const {event_id, ends_at, header_uses_banner, payload:e} of dated)
  add(event_id, Math.min(86400,seconds(ends_at)), e.banner_image, header_uses_banner ? e.banner_image : e.top_image);
 // Bound the Extra Quest refresh lifetime to the native client's validation limit.
 for (const e of rankings) add(e.event_id, Math.min(604800,e.seconds_left), e.banner, e.top);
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
