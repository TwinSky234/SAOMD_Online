const event = 417901;
const scout = 'event-character-record-crystal-scout-417901';
const ranking = 'ranking-417901-20270509';
const rankingHash = 'fa368c850e43757d488e033c8ff93b5b4b86f27790f2660253c04ed63f5ce10b';
const placementHash = '192ceee623558699d5e64450cf87eb2338657b25c2f556dec96e665d9abe53ed';
const rewardHash = '16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf';

// The archived top-20 prize is ten crystals. It becomes claimable on close,
// so this Scout alone may outlast its ranking without keeping play open.
export async function readDreamingCityRedemption(tx, build, scoutPackID, eventID) {
 if (scoutPackID !== scout || eventID !== event || !Number.isSafeInteger(build) || build < 61104) return null;
 const rows = await tx`select s.revision,s.starts_at,s.ends_at
  from saomd.ios_content_packs s
  join saomd.ios_content_packs r on r.id=${ranking} and s.dependencies=array[r.id]
   and r.original_content_id=s.original_content_id and r.starts_at=s.starts_at
  where s.id=${scout} and s.original_content_id=${event}
    and s.kind='scout' and r.kind='ranking'
    and s.source_sha256=${rankingHash} and r.source_sha256=${rankingHash}
    and s.revision=(select max(revision) from saomd.ios_content_packs where id=s.id)
    and r.revision=(select max(revision) from saomd.ios_content_packs where id=r.id)
    and s.status='published' and r.status='published' and s.enabled and r.enabled
    and s.dependencies_verified and r.dependencies_verified
    and ${build} between s.min_client_build and s.max_client_build
    and ${build} between r.min_client_build and r.max_client_build
    and r.ends_at<=statement_timestamp() and statement_timestamp()<s.ends_at
    and s.ends_at<=r.ends_at+interval '7 days'
    and exists (select 1 from saomd.ios_content_pack_files f
      join saomd.ios_content_pack_files p on (p.logical_path,p.sha256,p.byte_size)=(f.logical_path,f.sha256,f.byte_size)
      where (f.pack_id,f.revision)=(r.id,r.revision) and (p.pack_id,p.revision)=(s.id,s.revision)
        and f.logical_path='en/images/event/4179/4179_banner.png'
        and f.sha256='c1f8b534fe12085975bc1b6d8961006b90052f725d69bf118799d6482278d060'
        and f.byte_size=94511)
    and exists (select 1 from saomd.master_records m
      join saomd.asset_sources a on a.name=m.source_name and a.source_sha256=${placementHash}
      where m.source_name='event_ranking_reward' and m.collection='items' and m.record_key=${String(event)}
        and m.payload->'rewards' @> '[{"f003":3,"minimum_required_rank":11,"maximum_required_rank":20,"reward_group_id":8417907}]'::jsonb)
    and exists (select 1 from saomd.master_records m
      join saomd.asset_sources a on a.name=m.source_name and a.source_sha256=${rewardHash}
      where m.source_name='reward_content' and m.collection='items'
        and m.payload->>'group_id'='8417907'
        and m.payload->'contents' @> '[{"content_id":841790701,"reward_type":1,"reward_id":30094,"amount":10}]'::jsonb)
  for share of s,r`;
 return rows.length===1 ? rows[0] : null;
}
