-- Configure one verified seasonal weapon purchase at a time. Nothing is enabled here.
create table saomd.event_weapon_crystal_offers (
  pack_id text not null,
  revision bigint not null,
  offer_id text not null check (offer_id ~ '^[a-z0-9][a-z0-9-]{0,119}$'),
  title text not null check (char_length(title) between 1 and 120),
  item_id bigint not null check (item_id between 1 and 2147483647),
  cost integer not null check (cost between 1 and 1000),
  mode text not null check (mode in ('selectable', 'weighted-random')),
  enabled boolean not null default false,
  primary key (pack_id, revision, offer_id),
  foreign key (pack_id, revision) references saomd.ios_content_packs (id, revision) on delete restrict
);

create table saomd.event_weapon_crystal_choices (
  pack_id text not null,
  revision bigint not null,
  offer_id text not null,
  master_equipment_id bigint not null check (master_equipment_id between 1 and 2147483647),
  weight integer not null default 0 check (weight between 0 and 1000000),
  primary key (pack_id, revision, offer_id, master_equipment_id),
  foreign key (pack_id, revision, offer_id) references saomd.event_weapon_crystal_offers on delete restrict
);

alter table saomd.event_weapon_crystal_offers enable row level security;
alter table saomd.event_weapon_crystal_choices enable row level security;
revoke all on saomd.event_weapon_crystal_offers, saomd.event_weapon_crystal_choices
  from public, anon, authenticated, service_role;

alter table saomd.gameplay_receipts
  drop constraint gameplay_receipts_operation_check,
  add constraint gameplay_receipts_operation_check check (
    operation in ('quest','strengthen','ability','exchange','sell-equipment','evolve-equipment','potion','skill-slot','treasure','weapon-crystal')
  );
alter table saomd.weapon_scout_inventory
  drop constraint weapon_scout_inventory_origin_check,
  add constraint weapon_scout_inventory_origin_check check (
    (origin='weapon-scout' and draw_id is not null) or
    (origin in ('legacy','quest','ranking-gift','weapon-crystal') and draw_id is null)
  );
