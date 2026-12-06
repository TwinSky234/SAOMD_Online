const eventMaster = '99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873';
const eventQuestMaster = '8dd51db8cc2c222992e270eb32485b1737a9623200e3cd6b3b4d17860c4b45c4';
const questLevelMaster = 'a7753d5314997ad4e50b5e1bd8b439c3b840f8ef5d93707e9acdb148bbc685bc';
const missionMaster = '0b9757215e94723f1fcec980bccee5dc4ee5b913f3e27b7a4305f6e93802281a';
const rewardMaster = '16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf';

const mission = 423703;

export async function readBossBattleRushCrystalMission(tx, player, now, build, claims) {
 if (!Number.isSafeInteger(build)||build<61105) return [];
 const rows = await tx`select p.id,p.ends_at,g.payload->'contents' as rewards,
  exists(select 1 from saomd.quest_rank_runs r
   join saomd.gameplay_receipts settled on (settled.player_id,settled.request_key)=(r.player_id,r.run_id)
   where r.player_id=${player} and r.quest_id=4237001 and r.difficulty=1
    and r.started_at>=p.starts_at and r.completed_at>=r.started_at and r.completed_at<p.ends_at
    and r.completed_at<=${now} and settled.operation='quest'
    and settled.acknowledged_at>=r.completed_at and settled.acknowledged_at<=${now}
    and settled.receipt->>'scope'='registered-gameplay-reply' and settled.receipt->>'player_id'=r.player_id::text
    and settled.receipt#>>'{request,selection,run_id}'=r.run_id::text
    and r.receipt->>'player_id'=r.player_id::text and r.receipt->>'run_id'=r.run_id::text
    and r.receipt#>>'{identity,quest_id}'='4237001' and r.receipt#>>'{identity,difficulty}'='1'
    and r.receipt#>>'{identity,outcome}'='success'
    and case when r.receipt#>>'{identity,duration_ms}' ~ '^[1-9][0-9]{0,7}$'
     then (r.receipt#>>'{identity,duration_ms}')::integer<300000 else false end) as cleared
  from saomd.ios_content_packs p
  join saomd.master_records e on e.source_name='event' and e.collection='items' and e.record_key='423701'
   and e.payload @> '{"id":423701,"type":3,"is_ranking":0}'::jsonb
  join saomd.asset_sources events on events.name=e.source_name and events.source_sha256=${eventMaster}
  join saomd.ios_content_pack_files f on (f.pack_id,f.revision)=(p.id,p.revision)
   and f.logical_path='en/'||(e.payload->>'banner_image')
  join saomd.event_rotation_art a on (a.logical_path,a.sha256,a.byte_size)=(f.logical_path,f.sha256,f.byte_size)
  join saomd.master_records membership on membership.source_name='event_quest_2' and membership.collection='items'
   and membership.record_key=e.record_key
   and membership.payload->'quests' @> '[{"event_id":423701,"quest_id":4237001}]'::jsonb
  join saomd.asset_sources links on links.name=membership.source_name and links.source_sha256=${eventQuestMaster}
  join saomd.master_records level on level.source_name='quest_level' and level.collection='items' and level.record_key='4237001'
   and level.payload->'levels' @> '[{"quest_id":4237001,"difficulty":1,"clear_s_rank_time":300,"f017":1}]'::jsonb
  join saomd.asset_sources levels on levels.name=level.source_name and levels.source_sha256=${questLevelMaster}
  join saomd.master_records m on m.source_name='mission' and m.collection='missions'
   and m.payload @> '{"master_mission_id":423703,"category":4237,"is_challenge":0,"mission_type":69,"clear_conditions":"4237001,1,1","required_mission":0,"reward_id":965801}'::jsonb
  join saomd.asset_sources missions on missions.name=m.source_name and missions.source_sha256=${missionMaster}
  join saomd.master_records g on g.source_name='reward_content' and g.collection='items' and g.payload->>'group_id'='965801'
   and jsonb_array_length(g.payload->'contents')=2
   and g.payload->'contents' @> '[{"content_id":96580101,"reward_type":1,"reward_id":30122,"amount":10},
    {"content_id":96580102,"reward_type":1,"reward_id":30123,"amount":10}]'::jsonb
  join saomd.asset_sources reward on reward.name=g.source_name and reward.source_sha256=${rewardMaster}
  where p.original_content_id=423701 and p.kind='event' and p.source_sha256=${eventMaster}
   and p.status='published' and p.enabled and p.dependencies_verified
   and ${build}::integer between p.min_client_build and p.max_client_build
   and p.starts_at<=${now} and p.ends_at>${now}
   and not exists(select 1 from saomd.ios_content_packs newer where newer.id=p.id and newer.revision>p.revision)
  limit 2`;
 if (rows.length!==1) return [];
 const [window] = rows;
 const expires = Math.floor(new Date(window.ends_at).getTime()/1000);
 if (!Number.isSafeInteger(expires)||expires<1||expires>2147483647) return [];
 const period = `event:${window.id}`;
 const claimed = claims.some(row=>row.kind==='normal'&&row.period===period&&row.id===mission);
 const progress = Number(claimed||window.cleared);
 const rewards = window.rewards.map(({reward_type,reward_id,amount})=>({reward_type,reward_id,amount}));
 return [{period,rewards,row:{id:mission,status:claimed?2:progress,progress,current_value:progress,target_value:1,
  expire_date:expires,is_guild:false}}];
}
