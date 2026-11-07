alter table saomd.gameplay_receipts
  drop constraint gameplay_receipts_operation_check,
  add constraint gameplay_receipts_operation_check
    check (operation in ('quest','strengthen','ability','exchange','sell-equipment','evolve-equipment','potion','skill-slot'));
