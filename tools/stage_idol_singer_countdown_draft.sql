-- Draft only. Supply a proposed unused rotation window when one is agreed.
-- Publishing still requires a public, hash-verified banner pin and a device
-- check of the original EP story unlocks. This script leaves existing dates
-- and published packs untouched.
begin;

do $draft$
declare
  opens_at timestamptz := null;
  closes_at timestamptz := null;
  ranking_id constant text := 'ranking-idol-singer-countdown';
  scout_id constant text := 'countdown-ticket-scout-1';
  score_hash constant text := 'fa368c850e43757d488e033c8ff93b5b4b86f27790f2660253c04ed63f5ce10b';
begin
  if opens_at is null or closes_at is null or opens_at <= statement_timestamp() or closes_at <= opens_at then
    raise exception 'Supply a future proposed Idol Singer rotation window';
  end if;

  if not exists (
    select 1 from saomd.master_records m
    join saomd.asset_sources s on s.name = m.source_name
    where m.source_name = 'event' and m.collection = 'items' and m.record_key = '405001'
      and s.source_sha256 = '99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873'
      and m.payload->>'store_label' = 'Countdown Scout' and m.payload->>'is_ranking' = '1'
  ) or not exists (
    select 1 from saomd.master_records m
    join saomd.asset_sources s on s.name = m.source_name
    where m.source_name = 'event_quest_score' and m.collection = 'items' and m.record_key = '405001'
      and s.source_sha256 = score_hash and jsonb_array_length(m.payload->'quest_scores') = 10
  ) then
    raise exception 'Idol Singer archives do not match the verified event and score masters';
  end if;

  if exists (
    select 1 from saomd.ios_content_packs p
    where p.original_content_id = 405001 or p.id in (ranking_id, scout_id)
  ) then
    raise exception 'Idol Singer already has a pack or draft';
  end if;

  insert into saomd.ios_content_packs
    (id, revision, kind, original_content_id, source_sha256, min_client_build, max_client_build,
     status, enabled, starts_at, ends_at, dependencies_verified, dependencies)
  values
    (ranking_id, 1, 'ranking', 405001, score_hash, 61099, 2147483647,
     'draft', false, opens_at, closes_at, false, array[]::text[]),
    (scout_id, 1, 'scout', 405001, score_hash, 61099, 2147483647,
     'draft', false, opens_at, closes_at, false, array[ranking_id]);

  -- Both English files were read from the original IPA and match the
  -- installed iOS asset manifest exactly. Reuse the same banner in both packs.
  insert into saomd.ios_content_pack_files (pack_id, revision, logical_path, byte_size, sha256)
  values
    (ranking_id, 1, 'en/images/event/4050/4050_banner.png', 65532,
     '92097ce9fa67a4eea035b1c83094f2f9b3690b84d08ae5852f110885b7e9b118'),
    (ranking_id, 1, 'en/images/event/4050/4050_top.png', 126935,
     '30f45e86f2980a46a748b2506e4c34ce9c30fc56a0a93f5e1cb7875e5ce02151'),
    (scout_id, 1, 'en/images/event/4050/4050_banner.png', 65532,
     '92097ce9fa67a4eea035b1c83094f2f9b3690b84d08ae5852f110885b7e9b118');
end;
$draft$;

commit;
