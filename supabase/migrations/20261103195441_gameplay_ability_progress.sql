create table saomd.character_abilities (
 player_id uuid not null,character_id bigint not null,state jsonb not null,
 updated_at timestamptz not null default now(),primary key(player_id,character_id),
 foreign key(player_id,character_id) references saomd.inventory(player_id,character_id) on delete cascade,
 check(jsonb_typeof(state)='object' and octet_length(state::text)<=131072)
);
alter table saomd.character_abilities enable row level security;
revoke all on saomd.character_abilities from public,anon,authenticated;
alter table saomd.gameplay_receipts drop constraint gameplay_receipts_operation_check;
alter table saomd.gameplay_receipts add constraint gameplay_receipts_operation_check check(operation in ('quest','strengthen','ability'));
