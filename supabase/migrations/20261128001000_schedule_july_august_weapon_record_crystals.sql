-- These archived EP rewards issue crystals in lots of ten. Use that amount
-- and the positively identified R4 weapons to reconstruct the offers.
create temporary table weapon_crystal_windows (
  pack_id text primary key, event_id integer not null, item_id integer not null,
  offer_id text not null, title text not null, mode text not null,
  poster_path text not null, poster_sha256 text not null, poster_bytes integer not null
) on commit drop;

insert into weapon_crystal_windows values
 ('event-423501-20261207',423501,30123,'july-2021-weapon-crystal','July 2021 ★4 Weapon Record Crystal','weighted-random','crystal/141551_crystal_top.png','fbd981cea750b24b9bc9a2e3fef02e710edba3b8d37cba6b42961b90901dd3ab',220954),
 ('event-423601-20261214',423601,30123,'july-2021-weapon-crystal','July 2021 ★4 Weapon Record Crystal','weighted-random','crystal/141551_crystal_top.png','fbd981cea750b24b9bc9a2e3fef02e710edba3b8d37cba6b42961b90901dd3ab',220954),
 ('ranking-423801-20270106',423801,30125,'august-2021-weapon-crystal','August 2021 Selectable ★4 Weapon Record Crystal','selectable','selection_weapon/161561_selection_weapon_top.png','82dc18d031bd4562b3b62feb8d816918b19dbd9c47b308b8b7e2ae9beea9c3ce',266386),
 ('event-423901-20261217',423901,30125,'august-2021-weapon-crystal','August 2021 Selectable ★4 Weapon Record Crystal','selectable','selection_weapon/161561_selection_weapon_top.png','82dc18d031bd4562b3b62feb8d816918b19dbd9c47b308b8b7e2ae9beea9c3ce',266386);

create temporary table weapon_crystal_featured (
  equipment_id bigint primary key, august_only boolean not null
) on commit drop;

insert into weapon_crystal_featured values
 (1200784,false),(1400964,false),(1700734,false),(1900564,false),
 (1900554,true),(1200774,true),(1400954,true),(4000154,true),(1500824,true),(1200764,true);

do $check$
begin
  if exists (
    select 1 from weapon_crystal_windows w
    where not exists (
      select 1 from saomd.ios_content_packs p
      join saomd.master_records ep on ep.source_name='event_point_reward'
        and ep.collection='items' and ep.record_key=p.original_content_id::text
      cross join lateral jsonb_array_elements(ep.payload->'points') step
      join saomd.master_records r on r.source_name='reward_content' and r.collection='items'
        and r.payload->>'group_id'=step->>'reward_group_id'
      cross join lateral jsonb_array_elements(r.payload->'contents') reward
      where p.id=w.pack_id and p.original_content_id=w.event_id and p.revision=1
        and p.kind in ('event','ranking') and p.status='published' and p.enabled and p.dependencies_verified
        and p.ends_at>statement_timestamp()
        and not exists (select 1 from saomd.ios_content_packs newer where newer.id=p.id and newer.revision>p.revision)
        and (reward->>'reward_type',reward->>'reward_id',reward->>'amount')=('1',w.item_id::text,'10')
    ) or not exists (
      select 1 from saomd.scout_archive_urls a
      where (a.archive_path,a.sha256,a.byte_size)=(w.poster_path,w.poster_sha256,w.poster_bytes)
    )
  ) then raise exception 'Weapon Record Crystal source or scheduled reward not verified'; end if;
  if exists (
    select 1 from weapon_crystal_featured f where not exists (
      select 1 from saomd.master_records m join saomd.asset_sources s on s.name=m.source_name
      where m.source_name='equipment' and m.collection='equipments'
        and s.source_sha256='749cbd7d70ebc7ef56fe14c96f72568172d4b809cd09448dbe1a1dba066c7feb'
        and m.payload->>'id'=f.equipment_id::text
        and m.payload->>'rarity'='4' and m.payload->>'category'='1'
    )
  ) then raise exception 'Featured Weapon Record Crystal equipment not verified'; end if;
end;
$check$;

insert into saomd.event_weapon_crystal_offers
 (pack_id,revision,offer_id,title,item_id,cost,mode,enabled,poster_path,poster_sha256)
select pack_id,1,offer_id,title,item_id,10,mode,true,poster_path,poster_sha256
from weapon_crystal_windows;

insert into saomd.event_weapon_crystal_choices (pack_id,revision,offer_id,master_equipment_id,weight)
select w.pack_id,1,w.offer_id,gear.equipment_id,case when w.mode='selectable' then 0 else 1 end
from weapon_crystal_windows w join weapon_crystal_featured gear
  on not gear.august_only or w.mode='selectable';
