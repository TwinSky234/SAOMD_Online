-- Additive numeric identity namespace. Existing accounts, saves, inventory,
-- wallets and progress are not rewritten. Apply as a reviewed migration.
create table saomd.multiplayer_identities (
  player_id uuid primary key references saomd.players(id) on delete restrict,
  native_user_id bigint generated always as identity
    (start with 100000000 minvalue 100000000 maxvalue 2147483647 no cycle)
    not null unique,
  created_at timestamptz not null default now(),
  constraint multiplayer_native_id_range
    check (native_user_id between 100000000 and 2147483647)
);
alter table saomd.multiplayer_identities enable row level security;
revoke all on saomd.multiplayer_identities from public, anon, authenticated;
revoke all on sequence saomd.multiplayer_identities_native_user_id_seq
  from public, anon, authenticated;
comment on table saomd.multiplayer_identities is
  'Stable account UUID to native numeric player ID. Private server-only mapping; not inventory.native_id or a Photon actor number.';
