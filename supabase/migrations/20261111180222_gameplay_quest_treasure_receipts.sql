alter table saomd.gameplay_receipts
  drop constraint gameplay_receipts_operation_check,
  add constraint gameplay_receipts_operation_check
    check (operation in ('quest','strengthen','ability','exchange','sell-equipment','evolve-equipment','potion','skill-slot','treasure')),
  add constraint gameplay_receipts_treasure_run_check
    check (operation <> 'treasure' or coalesce(receipt#>>'{request,selection,run_id}', '') ~
      '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$');

create unique index gameplay_receipts_one_treasure_per_run
  on saomd.gameplay_receipts (player_id, (receipt#>>'{request,selection,run_id}'))
  where operation = 'treasure' and receipt ? 'awards';
