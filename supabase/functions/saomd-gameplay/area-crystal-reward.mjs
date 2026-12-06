import {areaWeaponCrystal} from './event-weapon-crystals.mjs';

const eventPack = 'event-440401-20270104';
const areaEvent = 440401;
const firstAreaQuest = 4404001;
const areaDifficulty = 2;
const rewardGroup = 9011901;
const eventMaster = '99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873';
const rewardMaster = '16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf';

// The original archive preserves five crystals and the Area Clearing maps.
// This rerun awards them for the first saved clear of the original opening map.
export async function queueAreaCrystalReward(tx, player, run, clientBuild) {
 if (!Number.isSafeInteger(clientBuild) || clientBuild < 61106) return;
 await tx`
  insert into saomd.gifts(player_id,source_key,reason_id,reward_type,reward_id,amount)
  select r.player_id,'area-clearing-crystal:'||p.id,201,
         (reward.row->>'reward_type')::smallint,(reward.row->>'reward_id')::bigint,(reward.row->>'amount')::bigint
  from saomd.quest_rank_runs r
  join saomd.gameplay_receipts g on (g.player_id,g.request_key)=(r.player_id,r.run_id)
  join saomd.ios_content_packs p on p.original_content_id=${areaEvent}
   and ((p.id=${eventPack} and p.kind='event') or
        (p.id=${areaWeaponCrystal.previewPack} and p.kind='scout' and exists(
         select 1 from saomd.ios_preview_audience a where a.pack_id=p.id and a.player_id=r.player_id)))
  join saomd.master_records m on m.source_name='reward_content' and m.collection='items'
   and m.payload->>'group_id'=${String(rewardGroup)}
  join saomd.asset_sources a on a.name=m.source_name and a.source_sha256=${rewardMaster}
  cross join lateral jsonb_array_elements(m.payload->'contents') reward(row)
  where r.player_id=${player} and r.run_id=${run}
   and r.quest_id=${firstAreaQuest} and r.difficulty=${areaDifficulty}
   and r.receipt->>'player_id'=r.player_id::text and r.receipt->>'run_id'=r.run_id::text
   and r.receipt#>>'{identity,quest_id}'=r.quest_id::text
   and r.receipt#>>'{identity,difficulty}'=r.difficulty::text
   and r.receipt#>>'{identity,outcome}'='success'
   and g.operation='quest' and g.acknowledged_at>=r.completed_at
   and g.receipt->>'scope'='registered-gameplay-reply'
   and g.receipt->>'player_id'=g.player_id::text
   and g.receipt#>>'{request,selection,run_id}'=r.run_id::text
   and p.source_sha256=${eventMaster}
   and p.status='published' and p.enabled and p.dependencies_verified
   and ${clientBuild}::integer between p.min_client_build and p.max_client_build
   and r.started_at>=p.starts_at and r.completed_at>=r.started_at and r.completed_at<p.ends_at
   and not exists(select 1 from saomd.ios_content_packs newer where newer.id=p.id and newer.revision>p.revision)
   and reward.row @> '{"content_id":901190101,"reward_type":1,"reward_id":30080,"amount":5}'::jsonb
  on conflict(player_id,source_key) do nothing
 `;
}
