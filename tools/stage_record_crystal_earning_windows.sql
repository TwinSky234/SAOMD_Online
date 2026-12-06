-- Run after restoring the scheduled Scouts and deploying the Dreaming City
-- redemption check. Dates come from the current public rerun packs.
do $stage$
declare
  bonus record;
  event_window saomd.ios_content_packs%rowtype;
  campaign_hash constant text := 'f5106f7d342d02aab69df95cc8afcf83a7dff19a14f0f2d069fba4228f4f9054';
  reward_hash constant text := '16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf';
  event_hash constant text := '99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873';
  ranking_hash constant text := 'fa368c850e43757d488e033c8ff93b5b4b86f27790f2660253c04ed63f5ce10b';
  dreaming_scout constant text := 'event-character-record-crystal-scout-417901';
  boss_pack constant text := 'event-423701-20261216';
  boss_from timestamptz;
  boss_until timestamptz;
begin
  for bonus in select * from (values
    (911,9106842,30122,30123,'event-423501-20261207','july-2021-character-crystal-scout-423501'),
    (912,9106842,30122,30123,'event-423601-20261214','july-2021-character-crystal-scout-423601'),
    (915,9106845,30124,30125,'event-423901-20261217','august-2021-character-crystal-scout-423901'),
    (916,9106845,30124,30125,'ranking-423801-20270106','august-2021-character-crystal-scout-423801')
  ) as b(campaign, reward_group, character_crystal, weapon_crystal, event_pack, scout_pack)
  loop
    select e.* into strict event_window
    from saomd.ios_content_packs e
    join saomd.ios_content_packs s on s.id=bonus.scout_pack and s.kind='scout'
      and s.dependencies=array[e.id] and s.original_content_id=e.original_content_id
      and (s.starts_at,s.ends_at,s.source_sha256)=(e.starts_at,e.ends_at,e.source_sha256)
    where e.id=bonus.event_pack
      and (e.kind='event' and e.source_sha256=event_hash or e.kind='ranking' and e.source_sha256=ranking_hash)
      and e.enabled and s.enabled and e.status='published' and s.status='published'
      and e.dependencies_verified and s.dependencies_verified
      and 61113 between e.min_client_build and e.max_client_build
      and 61113 between s.min_client_build and s.max_client_build
      and e.revision=(select max(revision) from saomd.ios_content_packs where id=e.id)
      and s.revision=(select max(revision) from saomd.ios_content_packs where id=s.id)
      and e.ends_at-e.starts_at=interval '7 days'
    for share of e,s;

    if not exists (
      select 1 from saomd.master_records c
      join saomd.asset_sources a on a.name=c.source_name and a.source_sha256=campaign_hash
      join saomd.master_records r on r.source_name='reward_content' and r.collection='items'
        and r.payload->>'group_id'=bonus.reward_group::text
      join saomd.asset_sources h on h.name=r.source_name and h.source_sha256=reward_hash
      where c.source_name='daily_bonus_campaign' and c.collection='daily_bonus_campaigns'
        and c.payload @> jsonb_build_object('daily_bonus_campaign_id',bonus.campaign,'campaign_name','Special Login Bonus','f001',2)
        and jsonb_array_length(c.payload->'campaign_details')=1
        and c.payload#>'{campaign_details,0}' @> jsonb_build_object('f000',bonus.campaign*1000+1,'f001',1,'f002',1)
        and c.payload#>'{campaign_details,0,f003}'=jsonb_build_array(jsonb_build_object(
          'f000',bonus.campaign*100000+101,'f001',1,'reward_group_id',bonus.reward_group))
        and jsonb_array_length(r.payload->'contents')=2
        and r.payload->'contents' @> jsonb_build_array(
          jsonb_build_object('group',bonus.reward_group,'reward_type',1,'reward_id',bonus.character_crystal,'amount',10),
          jsonb_build_object('group',bonus.reward_group,'reward_type',1,'reward_id',bonus.weapon_crystal,'amount',10))
    ) then raise exception 'Missing original Record Crystal login reward for campaign %',bonus.campaign; end if;

    insert into saomd.login_bonus_campaign_schedule(campaign_id,starts_at,ends_at,enabled)
    values (bonus.campaign,event_window.starts_at,event_window.ends_at,true)
    on conflict do nothing;
    if not exists (
      select 1 from saomd.login_bonus_campaign_schedule s
      where s.campaign_id=bonus.campaign and s.enabled
        and (s.starts_at,s.ends_at)=(event_window.starts_at,event_window.ends_at)
    ) then raise exception 'Conflicting login window for campaign %',bonus.campaign; end if;

    if bonus.campaign=912 then
      boss_from:=event_window.starts_at;
      boss_until:=event_window.ends_at;
    end if;
  end loop;

  update saomd.ios_content_packs p set starts_at=boss_from,ends_at=boss_until
  where p.id=boss_pack and p.kind='event' and p.original_content_id=423701 and p.source_sha256=event_hash
    and p.status='published' and p.enabled and p.dependencies_verified
    and p.revision=(select max(revision) from saomd.ios_content_packs where id=p.id)
    and not exists (select 1 from saomd.ios_content_packs child where p.id=any(child.dependencies))
    and ((p.starts_at,p.ends_at)=(boss_from,boss_until) or
      (p.starts_at,p.ends_at)=(boss_from+interval '2 days',boss_until+interval '2 days'));
  if not found then raise exception 'Boss Battle Rush cannot be aligned with the July Scouts'; end if;

  update saomd.ios_content_packs s set ends_at=r.ends_at+interval '7 days'
  from saomd.ios_content_packs r
  where s.id=dreaming_scout and r.id='ranking-417901-20270509' and s.dependencies=array[r.id]
    and s.kind='scout' and r.kind='ranking' and (s.original_content_id,r.original_content_id)=(417901,417901)
    and s.source_sha256=ranking_hash and r.source_sha256=ranking_hash and s.starts_at=r.starts_at
    and s.status='published' and r.status='published' and s.enabled and r.enabled
    and s.dependencies_verified and r.dependencies_verified
    and s.revision=(select max(revision) from saomd.ios_content_packs where id=s.id)
    and r.revision=(select max(revision) from saomd.ios_content_packs where id=r.id)
    and s.ends_at in (r.ends_at,r.ends_at+interval '7 days');
  if not found then raise exception 'Dreaming City Scout cannot be extended after its ranking'; end if;
end;
$stage$;
