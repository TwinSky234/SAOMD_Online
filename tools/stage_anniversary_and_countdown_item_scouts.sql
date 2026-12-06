-- Prepare these Scout windows after the companion ranking events and their
-- reward tables have been published. This script does not change event dates.
begin;

create temporary table ticket_scout_seed (
  scout_id text primary key,
  event_pack text not null unique,
  event_id int not null unique,
  store_label text not null,
  currency int not null,
  banner_path text not null,
  banner_size bigint not null,
  banner_sha text not null
) on commit drop;

insert into ticket_scout_seed values
  ('countdown-ticket-scout-1', 'ranking-405001-20261202', 405001, 'Countdown Scout',
    60053, 'en/images/event/4050/4050_banner.png', 65532, '92097ce9fa67a4eea035b1c83094f2f9b3690b84d08ae5852f110885b7e9b118'),
  ('anniversary-1-ticket-scout-event-405801', 'ranking-405801-20270122', 405801, 'Anniversay Scout',
    60063, 'en/images/event/4058/4058_banner.png', 79046, 'd657475c7186b1c260bb5b92b4d8eb4b48d91d440063373c0dc068865bdfacb2'),
  ('anniversary-1-ticket-scout-event-405901', 'ranking-405901-20270129', 405901, 'Anniversay Scout',
    60063, 'en/images/event/4059/4059_banner.png', 76047, '3ab0694a6c1b357cbd0c60ce87f43cca38a26a37a558ea4c174e86d7df892b1c'),
  ('anniversary-2-ticket-scout-event-410701', 'ranking-410701-20270317', 410701, 'Ticket Scout',
    60203, 'en/images/event/4107/4107_banner.png', 78640, 'b4df38b38f46893402ee6df4b520050ccb703482d7f4384144776fabc1e16e60'),
  ('anniversary-2-ticket-scout-event-410801', 'ranking-410801-20270324', 410801, 'Ticket Scout',
    60203, 'en/images/event/4108/4108_banner.png', 88333, '277ba29cba501ee9aaf2435e3cdd237d848c7497949136e513fb768fe02342b8'),
  ('anniversary-3-ticket-scout-event-415201', 'ranking-415201-20270207', 415201, 'Ticket Scout',
    61403, 'en/images/event/4152/4152_banner.png', 88584, '7fb5963d4bfb2a05872ca741544b9f45c39bd6445cb84e1640e3c64c08bfcd51'),
  ('anniversary-3-ticket-scout-event-415301', 'ranking-415301-20270214', 415301, 'Ticket Scout',
    61403, 'en/images/event/4153/4153_banner.png', 88871, 'c163fc27ea921bff3a5877690d1debb6fe119c2e49e2280c65d6ceed47aa0857'),
  ('anniversary-4-ticket-scout-event-420701', 'ranking-420701-20270704', 420701, 'Ticket Scout',
    62703, 'en/images/event/4207/4207_banner.png', 89423, '4f09ef27cf9ee29aef38892b43a5efa87b5cb64059afe32a12fda3ce2a3166ea'),
  ('anniversary-4-ticket-scout-event-420801', 'ranking-420801-20270711', 420801, 'Ticket Scout',
    62703, 'en/images/event/4208/4208_banner.png', 90983, '3f6546f252f4d1903b45b3f80bd0948ad218d445d9e8d0812c9e3e18d81b4d61'),
  ('global-1-ticket-scout-event-407201', 'ranking-407201-20261230', 407201, 'Global Scout',
    60103, 'en/images/event/4072/4072_banner.png', 76405, '576165f6a1685cd7813efab8428c9ebd6717c170055de3f75540d63e41a33be6'),
  ('global-1-ticket-scout-event-407701', 'ranking-407701-20270113', 407701, 'Global Scout',
    60103, 'en/images/event/4077/4077_banner.png', 73828, 'b23264967613cc092dab95acf00ebf0246bf042bcc3880813265277cf0c0ff84'),
  ('global-2-ticket-scout-event-411901', 'ranking-411901-20270512', 411901, 'Ticket Scout',
    60603, 'en/images/event/4119/4119_banner.png', 79612, 'b05950060f3c2c7748270eb811731f9b925de495a01c96e19fcac4392b12e17e'),
  ('global-2-ticket-scout-event-412001', 'ranking-412001-20270519', 412001, 'Ticket Scout',
    60603, 'en/images/event/4120/4120_banner.png', 79787, '60f6c2ab53bd364fe2ba8e0032f48a598a6a7c508aec5000f59f4fd8cbfc59e3'),
  ('global-3-ticket-scout-event-416401', 'ranking-416401-20270404', 416401, 'Ticket Scout',
    61803, 'en/images/event/4164/4164_banner.png', 88872, '60d91a13a53a123564a699560aa717dc35f8a989fae70d4c473fa53f6eec41ab'),
  ('global-3-ticket-scout-event-416501', 'ranking-416501-20270411', 416501, 'Ticket Scout',
    61803, 'en/images/event/4165/4165_banner.png', 86602, '7c1a0b4c9932eced23deb336d6abd4f7a623a045a61b0f826bbeafc83d0a6812'),
  ('global-4-ticket-scout-event-422201', 'ranking-422201-20270829', 422201, 'Ticket Scout',
    63103, 'en/images/event/4222/4222_banner.png', 95037, '82d91c197b86a557d5d4f28fc20ce45d4463bdbf94b0cff60fedb9c09e49df15'),
  ('global-4-ticket-scout-event-422301', 'ranking-422301-20270905', 422301, 'Ticket Scout',
    63103, 'en/images/event/4223/4223_banner.png', 84648, 'c0f67689c3cb283eddb1d41fc3f4a093c4a48f994e7d0490b705986561493cc9');

create temporary table ticket_scout_posters (
  currency int not null,
  variant int not null,
  poster_id int not null unique,
  character_id int not null,
  rarity int not null,
  byte_size bigint not null,
  sha256 text not null,
  primary key (currency, variant)
) on commit drop;

insert into ticket_scout_posters values
  (60053, 1, 130033, 24046, 4, 234568, '8b71dea050ec9e736ec651a0b8145cf016baa50954c5cb26ecdc039a90ba8732'),
  (60183, 1, 130073, 104032, 4, 241320, '51192c2b85c29add3d7365e430a8040656a7f9dfabe8bf5d1596ff622e0b895f'),
  (61303, 1, 130123, 185017, 5, 225188, '93310c9fa1d27fbff691fc1de4e42750a77631558b7cf9502345c2c3a118523b'),
  (60063, 1, 130043, 194001, 4, 197744, 'f1eb8c3644ae3270303211380f38dc5b4f1fb03f0d7395cea8ae9ddfc13380c5'),
  (60203, 1, 130093, 25038, 5, 252436, 'f278a82c18c72a67a63423a7446fd45f98143f3d99e181a8a8f63f8dd6177767'),
  (60203, 2, 130094, 165012, 5, 247410, 'f044c6d8110ae37a573c1d546b88b76fc0f5ee1908b55400cc8d323dcfe2aba8'),
  (61403, 1, 130133, 165019, 5, 264999, 'cca09727403025a7a483e59e13a58469ffbb43defc6edee11063b218a24cc85c'),
  (61403, 2, 130134, 25055, 5, 239892, '87eec2e04c26b269ca3af304cdea5214412780fe0c938181e4a0b7a08b3dac98'),
  (62703, 1, 130163, 86020, 6, 238015, '95773a681d87f8299d6398f634fde5a50c92eb4d11720770e448bb5b47959e29'),
  (62703, 2, 130164, 106012, 6, 238433, '3b309446d21cddb38ba36466319e54d14b5fff17afa31af455e8031bedc8e4a4'),
  (60103, 1, 130053, 14020, 4, 235721, 'fdaf0acaa3f75cb0135ddd9ccae3eb23823ee1c5b9be278b5f1b41533d8884d6'),
  (60103, 2, 130054, 64035, 4, 236709, '678aa64d28e82ebea8e3e2a1cb817cd11f1d0e33acd0e52fa44143807c266045'),
  (60103, 3, 130055, 24048, 4, 240585, 'b4efcb0395d453f5a7c0e0bcb0b4247b01200f6b45e1cc3a719be7c2814bb093'),
  (60103, 4, 130056, 84037, 4, 249460, 'b061a2c505429671ae90940ba881f5175c02c8b3b58346f4bd81b436e9575a6d'),
  (60103, 5, 130057, 144014, 4, 241196, '5272d52579bbbd70bfed29b57b0b7c5e5a957ad5d9a1acd6d219843286211ecd'),
  (60603, 1, 130103, 25045, 5, 241597, 'ebb9787d5b5283e6efe0b2685909610e0ad7065b766361c97a00550111eac22c'),
  (61803, 1, 130143, 25056, 5, 243247, 'ab31a930e02f8a761932b8a56f832672ae78eb5ed41a0d3de66850eb28b51b97'),
  (63103, 1, 130173, 46018, 6, 225736, 'a89a7828b5a44a932a8c0582a3c6cd9466d7695500bb0d32d544a28da1394b8a');

do $stage$
declare
  seed ticket_scout_seed%rowtype;
  poster ticket_scout_posters%rowtype;
  companion saomd.ios_content_packs%rowtype;
  banner_id text;
  minimum_build int;
  score_sha constant text := 'fa368c850e43757d488e033c8ff93b5b4b86f27790f2660253c04ed63f5ce10b';
begin
  if (select count(*) from saomd.asset_sources a where (a.name,a.source_sha256) in (
    ('event','99751baab5b92c6437f659423e7b0ed27bfcabe5d3219eba1d92d71545337873'),
    ('event_point_reward','fce6fcbacdb97fe9c8a1f6145d4e4bf86e68130647197fcdd02144e854179d34'),
    ('event_ranking_reward','192ceee623558699d5e64450cf87eb2338657b25c2f556dec96e665d9abe53ed'),
    ('event_quest_score',score_sha),
    ('item','8f6bdcdf0a1862e0348ab60dbbe2280853523b29803a6b2429a1ccf970a395e9'),
    ('reward_content','16cbf3840a4ab6ef6d5507af74488e23cd3752ee99efde50d302ecf0329abedf')
  )) <> 6 then
    raise exception 'The original Scout currency and event masters failed verification';
  end if;

  for poster in select * from ticket_scout_posters order by currency,variant loop
    if not exists (
      select 1 from saomd.scout_archive_urls a where
        (a.archive_path,a.byte_size,a.sha256)=
        ('event/'||poster.poster_id||'_event_top.png',poster.byte_size,poster.sha256)
    ) or not exists (
      select 1 from saomd.characters c where (c.id,c.rarity)=(poster.character_id,poster.rarity)
    ) then
      raise exception 'Archived VIP poster % or character % failed verification', poster.poster_id, poster.character_id;
    end if;

    banner_id:=case when poster.variant=1 then 'reconstructed-item-scout-'||poster.currency
      else 'archived-item-scout-'||poster.currency||'-'||poster.poster_id end;
    insert into saomd.banners(id,name,cost,active,registered_live_draw_enabled,rules_note)
    select banner_id, i.payload->>'name'||' Scout · '||c.name, 0, false, false,
      'Original VIP ticket artwork names the guaranteed character.'
    from saomd.master_records i
    cross join saomd.characters c
    where i.source_name='item' and i.collection='items' and i.payload->>'master_item_id'=poster.currency::text
      and i.payload->>'item_type'='23' and c.id=poster.character_id
    on conflict(id) do nothing;

    if not exists (
      select 1 from saomd.banners b where b.id=banner_id
        and not b.active and not b.registered_live_draw_enabled
    ) then
      raise exception 'Incompatible reserved VIP Scout receipt identity for %', poster.poster_id;
    end if;
  end loop;

  for seed in select * from ticket_scout_seed order by event_pack loop
    select p.* into strict companion
    from saomd.ios_content_packs p
    join saomd.master_records m on m.source_name='event' and m.collection='items'
      and m.record_key=p.original_content_id::text
    where p.id=seed.event_pack and p.original_content_id=seed.event_id
      and p.revision=(select max(revision) from saomd.ios_content_packs where id=p.id)
      and p.kind='ranking' and p.status='published' and p.enabled and p.dependencies_verified
      and p.source_sha256=score_sha and p.ends_at>statement_timestamp()
      and m.payload->>'store_label'=seed.store_label and m.payload->>'is_ranking'='1'
    for share of p;
    minimum_build:=greatest(61102,companion.min_client_build);
    if minimum_build>companion.max_client_build then
      raise exception 'No compatible client builds for %', seed.scout_id;
    end if;

    if not exists (
      select 1 from saomd.ios_content_pack_files f
      join saomd.event_rotation_art a
        on (a.logical_path,a.byte_size,a.sha256)=(f.logical_path,f.byte_size,f.sha256)
      where (f.pack_id,f.revision)=(companion.id,companion.revision)
        and (f.logical_path,f.byte_size,f.sha256)=(seed.banner_path,seed.banner_size,seed.banner_sha)
    ) then
      raise exception 'Original event artwork does not match %', seed.event_pack;
    end if;

    if not exists (
      select 1 from ticket_scout_posters v where v.currency=seed.currency and v.variant=1
    ) or not exists (
      select 1
      from saomd.master_records r
      cross join lateral jsonb_array_elements(coalesce(r.payload->'points',r.payload->'rewards')) placement
      join saomd.master_records c on c.source_name='reward_content' and c.collection='items'
        and (c.payload->>'group_id')=(placement->>'reward_group_id')
      cross join lateral jsonb_array_elements(c.payload->'contents') reward
      where r.source_name in ('event_point_reward','event_ranking_reward') and r.collection='items'
        and r.record_key=seed.event_id::text and reward->>'reward_type'='1'
        and reward->>'reward_id'=seed.currency::text
    ) then
      raise exception 'Currency % has no original reward source in %', seed.currency, seed.event_pack;
    end if;

    insert into saomd.ios_content_packs
      (id,revision,kind,original_content_id,source_sha256,min_client_build,max_client_build,
       status,enabled,starts_at,ends_at,dependencies_verified,dependencies)
    values (seed.scout_id,1,'scout',seed.event_id,score_sha,minimum_build,companion.max_client_build,
       'published',true,companion.starts_at,companion.ends_at,true,array[companion.id])
    on conflict(id,revision) do nothing;

    if not exists (
      select 1 from saomd.ios_content_packs p
      where p.id=seed.scout_id and p.revision=1 and p.kind='scout'
        and p.original_content_id=seed.event_id and p.source_sha256=score_sha
        and p.status='published' and p.enabled and p.dependencies_verified
        and p.dependencies=array[companion.id]
        and (p.starts_at,p.ends_at,p.min_client_build,p.max_client_build)=
          (companion.starts_at,companion.ends_at,minimum_build,companion.max_client_build)
        and not exists (select 1 from saomd.ios_content_packs newer where newer.id=p.id and newer.revision>1)
    ) then
      raise exception 'An incompatible Scout schedule already exists for %', seed.scout_id;
    end if;

    insert into saomd.ios_content_pack_files (pack_id,revision,logical_path,byte_size,sha256)
    values (seed.scout_id,1,seed.banner_path,seed.banner_size,seed.banner_sha)
    on conflict(pack_id,revision,logical_path) do nothing;
    if not exists (
      select 1 from saomd.ios_content_pack_files f
      where (f.pack_id,f.revision,f.logical_path,f.byte_size,f.sha256)=
        (seed.scout_id,1,seed.banner_path,seed.banner_size,seed.banner_sha)
    ) then
      raise exception 'Incompatible artwork already exists for %', seed.scout_id;
    end if;
  end loop;
end;
$stage$;

select p.id,p.revision,p.original_content_id,p.starts_at,p.ends_at,p.dependencies,seed.currency
from saomd.ios_content_packs p join ticket_scout_seed seed on seed.scout_id=p.id
where p.revision=1 order by p.starts_at;

commit;
