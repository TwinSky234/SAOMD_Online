const eventMaster = '99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873';
const missionMaster = '0b9757215e94723f1fcec980bccee5dc4ee5b913f3e27b7a4305f6e93802281a';
const rewardMaster = '16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf';

const campaigns = new Map([
 [905601,{category:6004,first:905601,last:905620}],
 [906301,{category:9063,first:906301,last:906314}],
]);
const lessonBattles = new Map([
 [8116001,2],[8116002,2],[8116003,3],[8116004,3],[8116005,3],
 [8117021,2],[8117022,2],[8117023,3],[8117024,3],[8117025,3],
]);
const silica = 80037, lisbeth = 100035;

// The archived stage records place Silica and Lisbeth at local enemy IDs 2 and
// 3 in these ten difficulty-specific maps. A receipt may use either those
// local IDs or the exact original master IDs accepted by quest settlement.
export function countMoreDebanDefeats(runs) {
 const counts = new Map([[silica,0],[lisbeth,0]]),seen = new Set();
 for (const run of runs) {
  if (lessonBattles.get(run.quest_id)!==run.difficulty || !Array.isArray(run.defeated) || seen.has(run.run_id)) continue;
  seen.add(run.run_id);
  const stage = run.quest_id*100+1;
  const enemies = new Set(run.defeated.filter(k=>k?.stage_id===stage).map(k=>k.enemy_id));
  if (enemies.has(2)||enemies.has(silica)) counts.set(silica,counts.get(silica)+1);
  if (enemies.has(3)||enemies.has(lisbeth)) counts.set(lisbeth,counts.get(lisbeth)+1);
 }
 return counts;
}

function missionGoal(row, campaign) {
 if (row.category!==campaign.category || row.id<campaign.first || row.id>campaign.last || row.required!==0) return null;
 if (row.type===47 && /^\d{7}$/.test(row.condition)) return {quest:Number(row.condition),target:1};
 if (campaign.category===9063 && row.type===65) {
  const match=/^(80037|100035),(3|5|10)$/.exec(row.condition);
  if (match) return {enemy:Number(match[1]), target:Number(match[2])};
 }
 return null;
}

export function moreDebanMissions(window, definitions, clears, defeats, claims) {
 const campaign = campaigns.get(window.event_id);
 if (!campaign || definitions.length!==campaign.last-campaign.first+1) return [];
 const period = 'event:'+window.id;
 const expires = Math.floor(new Date(window.ends_at).getTime()/1000);
 if (!Number.isSafeInteger(expires)||expires<1||expires>2147483647) return [];
 const claimed = new Set(claims.filter(r=>r.kind==='normal'&&r.period===period).map(r=>r.id));
 const ids = new Set();
 const missions = [];
 for (const definition of definitions) {
  const goal = missionGoal(definition,campaign);
  if (!goal || ids.has(definition.id) || !Array.isArray(definition.rewards) || !definition.rewards.length || definition.rewards.some(r=>
   r.reward_type!==1 || !Number.isSafeInteger(r.reward_id)||r.reward_id<1 || !Number.isSafeInteger(r.amount)||r.amount<1)) return [];
  ids.add(definition.id);
  // The original 2020 encounters temporarily substituted bosses outside the
  // archived battle data. The restored April objective is a fresh clear of
  // the exact archived target in that window with any party.
  const value = goal.quest ? Number(clears.has(goal.quest)) : Math.min(goal.target,defeats.get(goal.enemy)??0);
  missions.push({period,rewards:definition.rewards,row:{id:definition.id,
   status:claimed.has(definition.id)?2:value>=goal.target?1:0,progress:value,current_value:value,
   target_value:goal.target,expire_date:expires,is_guild:false}});
 }
 return missions;
}

export async function readMoreDebanMissions(tx, player, now, build, claims) {
 if (!Number.isSafeInteger(build)||build<61105) return [];
 const windows = await tx`select p.id,p.original_content_id::integer as event_id,p.starts_at,p.ends_at
  from saomd.ios_content_packs p
  join saomd.master_records e on e.source_name='event' and e.collection='items'
    and e.record_key=p.original_content_id::text
  join saomd.asset_sources source on source.name=e.source_name and source.source_sha256=${eventMaster}
  join saomd.ios_content_pack_files f on (f.pack_id,f.revision)=(p.id,p.revision)
    and f.logical_path='en/'||(e.payload->>'banner_image')
  join saomd.event_rotation_art a on (a.logical_path,a.sha256,a.byte_size)=(f.logical_path,f.sha256,f.byte_size)
  where p.original_content_id in (905601,906301)
    and (p.kind='event' or (p.kind='scout'
       and (p.id,p.original_content_id) in (('preview-61106-lesson',906301),('preview-61106-april',905601))
       and exists (select 1 from saomd.ios_preview_audience ap where ap.pack_id=p.id and ap.player_id=${player})))
    and p.status='published' and p.enabled and p.dependencies_verified and p.source_sha256=${eventMaster}
    and ${build}::integer between p.min_client_build and p.max_client_build
    and p.starts_at<=${now} and p.ends_at>${now}
    and not exists(select 1 from saomd.ios_content_packs newer where newer.id=p.id and newer.revision>p.revision)
  order by p.original_content_id,p.starts_at,p.id`;
 const active = windows.filter(window=>windows.filter(other=>other.event_id===window.event_id).length===1);
 if (!active.length) return [];
 const definitions = await tx`select (m.payload->>'master_mission_id')::integer as id,
     (m.payload->>'category')::integer as category,(m.payload->>'required_mission')::integer as required,
     (m.payload->>'mission_type')::integer as type,m.payload->>'clear_conditions' as condition,
     (select jsonb_agg(jsonb_build_object('reward_type',r->'reward_type','reward_id',r->'reward_id','amount',r->'amount')
        order by (r->>'content_id')::bigint)
      from jsonb_array_elements(g.payload->'contents') r) as rewards
   from saomd.master_records m join saomd.asset_sources s on s.name=m.source_name and s.source_sha256=${missionMaster}
   join saomd.master_records g on g.source_name='reward_content' and g.collection='items'
      and g.payload->>'group_id'=m.payload->>'reward_id'
   join saomd.asset_sources gs on gs.name=g.source_name and gs.source_sha256=${rewardMaster}
   where m.source_name='mission' and m.collection='missions' and m.payload->>'is_challenge'='0'
    and ((m.payload->>'category'='6004' and m.payload->>'master_mission_id' between '905601' and '905620')
      or (m.payload->>'category'='9063' and m.payload->>'master_mission_id' between '906301' and '906314'))
   order by (m.payload->>'master_mission_id')::integer`;
 const rows=[];
 for (const window of active) {
  const campaign=campaigns.get(window.event_id);
  const source=definitions.filter(row=>row.category===campaign.category);
  const clearTargets=source.map(row=>missionGoal(row,campaign)?.quest).filter(Boolean);
  const defeatTargets=window.event_id===906301?[...lessonBattles.keys()]:[];
  const runs=await tx`select r.run_id,r.quest_id::integer,r.difficulty,
    case when g.acknowledged_at is not null and g.receipt->>'scope'='registered-gameplay-reply'
      and g.receipt->>'player_id'=r.player_id::text and g.receipt#>>'{request,selection,run_id}'=r.run_id::text
      then g.receipt#>'{request,selection,defeated}' end as defeated
   from saomd.quest_rank_runs r
   left join saomd.gameplay_receipts g on (g.player_id,g.request_key)=(r.player_id,r.run_id)
      and g.operation='quest' and r.quest_id=any(${defeatTargets}::bigint[])
   where r.player_id=${player} and r.quest_id=any(${[...clearTargets,...defeatTargets]}::bigint[])
     and r.started_at>=${window.starts_at} and r.completed_at<${window.ends_at}
     and r.completed_at>=r.started_at and r.receipt#>>'{identity,outcome}'='success'
     and r.receipt->>'player_id'=r.player_id::text and r.receipt->>'run_id'=r.run_id::text
     and r.receipt#>>'{identity,quest_id}'=r.quest_id::text
     and r.receipt#>>'{identity,difficulty}'=r.difficulty::text`;
  rows.push(...moreDebanMissions(window,source,new Set(runs.map(r=>r.quest_id)),countMoreDebanDefeats(runs),claims));
 }
 return rows;
}
