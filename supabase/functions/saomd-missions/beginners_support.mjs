const eventMaster = '99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873';
const missionMaster = '0b9757215e94723f1fcec980bccee5dc4ee5b913f3e27b7a4305f6e93802281a';
const rewardMaster = '16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf';

const missions = new Map([
 [182,{category:1002,type:1,condition:2,requires:0,group:944631,amount:2}],
 [183,{category:1002,type:1,condition:4,requires:182,group:944731,amount:4}],
 [184,{category:1002,type:1,condition:5,requires:183,group:944731,amount:4}],
 [905005,{category:1003,type:47,condition:9050005,requires:0,group:943505,amount:5}],
 [905011,{category:1003,type:47,condition:9050010,requires:0,group:943505,amount:5}],
]);
const missionIDs = [...missions.keys()].map(String);
const masteryQuests = [...missions.values()].filter(mission=>mission.type===47).map(mission=>mission.condition);
const dojoPreviewPack = 'preview-61106-dojo';

export function beginnersSupportMissions(window, definitions, loginDays, clears, claims) {
 const expires = Math.floor(new Date(window.ends_at).getTime()/1000);
 if (definitions.length!==missions.size || !Number.isSafeInteger(expires) || expires<1 || expires>2147483647 ||
     !Number.isSafeInteger(loginDays) || loginDays<0) return [];
 // These original IDs were one-time awards even when multiple ways to earn
 // the currency were visible. Honor an older claim in any stored period.
 const preview = window.id===dojoPreviewPack;
 const period = preview?`preview:${dojoPreviewPack}`:'once';
 const claimed = new Set(claims.filter(row=>row.kind==='normal'&&
  (preview?row.period===period:row.period!==`preview:${dojoPreviewPack}`)).map(row=>row.id));
 const seen = new Set();
 const rows = [];
 for (const definition of definitions) {
  const mission = missions.get(definition.id);
  const reward = definition.rewards?.[0];
  if (!mission || seen.has(definition.id) || definition.category!==mission.category ||
      definition.type!==mission.type || definition.condition!==String(mission.condition) ||
      definition.required!==mission.requires || definition.group!==mission.group ||
      definition.rewards?.length!==1 || reward?.reward_type!==1 || reward?.reward_id!==30085 ||
      reward?.amount!==mission.amount) return [];
  seen.add(definition.id);
  if (mission.requires && !claimed.has(mission.requires)) continue;
  const target = mission.type===1 ? mission.condition : 1;
  const value = mission.type===1 ? Math.min(loginDays,target) : Number(clears.has(mission.condition));
  rows.push({period,rewards:definition.rewards,row:{
   id:definition.id,status:claimed.has(definition.id)?2:value>=target?1:0,
   progress:value,current_value:value,target_value:target,expire_date:expires,is_guild:false,
  }});
 }
 return rows;
}

export async function readBeginnersSupportMissions(tx, player, now, build, claims) {
 if (!Number.isSafeInteger(build)||build<61106) return [];
 const [window] = await tx`select p.id,p.starts_at,p.ends_at
  from saomd.ios_content_packs p
  where p.original_content_id=905001 and p.kind='scout'
    and (p.id='beginners-support-dojo-20270106' or (p.id=${dojoPreviewPack} and exists (
      select 1 from saomd.ios_preview_audience a where a.pack_id=p.id and a.player_id=${player})))
    and p.source_sha256=${eventMaster} and p.status='published' and p.enabled and p.dependencies_verified
    and ${build}::integer between p.min_client_build and p.max_client_build
    and p.starts_at<=${now} and p.ends_at>${now}
    and not exists(select 1 from saomd.ios_content_packs newer where newer.id=p.id and newer.revision>p.revision)
    and exists(select 1 from saomd.ios_content_pack_files f where (f.pack_id,f.revision)=(p.id,p.revision))
  order by (p.id=${dojoPreviewPack}) desc limit 1`;
 if (!window) return [];
 const [definitions, [login], clears] = await Promise.all([
  tx`select (m.payload->>'master_mission_id')::integer as id,
     (m.payload->>'category')::integer as category,(m.payload->>'required_mission')::integer as required,
     (m.payload->>'mission_type')::integer as type,m.payload->>'clear_conditions' as condition,
     (g.payload->>'group_id')::integer as "group",
     (select jsonb_agg(jsonb_build_object('reward_type',r->'reward_type','reward_id',r->'reward_id','amount',r->'amount'))
      from jsonb_array_elements(g.payload->'contents') r) as rewards
   from saomd.master_records m join saomd.asset_sources s on s.name=m.source_name and s.source_sha256=${missionMaster}
   join saomd.master_records g on g.source_name='reward_content' and g.collection='items'
      and g.payload->>'group_id'=m.payload->>'reward_id'
   join saomd.asset_sources gs on gs.name=g.source_name and gs.source_sha256=${rewardMaster}
   where m.source_name='mission' and m.collection='missions' and m.payload->>'is_challenge'='0'
    and m.payload->>'master_mission_id'=any(${missionIDs}::text[])
   order by (m.payload->>'master_mission_id')::integer`,
  // The rerun opens and closes at the 23:00 SGT Login Bonus reset so each
  // counted game day is entirely inside the Scout window.
  tx`select count(*)::integer as n from saomd.login_bonus_days
   where player_id=${player} and campaign_id=1
    and bonus_day>=((${window.starts_at}::timestamptz at time zone 'UTC')-interval '15 hours')::date
    and bonus_day<=((${now}::timestamptz at time zone 'UTC')-interval '15 hours')::date`,
  tx`select distinct r.quest_id::integer as quest_id from saomd.quest_rank_runs r
   where r.player_id=${player} and r.quest_id=any(${masteryQuests}::bigint[]) and r.difficulty=1
     and r.started_at>=${window.starts_at} and r.completed_at<${window.ends_at}
     and r.completed_at>=r.started_at and r.completed_at<=${now}
     and r.receipt#>>'{identity,outcome}'='success'
     and r.receipt->>'player_id'=r.player_id::text and r.receipt->>'run_id'=r.run_id::text
     and r.receipt#>>'{identity,quest_id}'=r.quest_id::text
     and r.receipt#>>'{identity,difficulty}'=r.difficulty::text`,
 ]);
 return beginnersSupportMissions(window,definitions,Number(login?.n),new Set(clears.map(row=>row.quest_id)),claims);
}
