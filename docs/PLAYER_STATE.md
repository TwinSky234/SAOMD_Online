# Wallet and owned-character snapshot

`GET /v1/player-state` uses the existing player bearer token. It accepts no
player selector and always reads the authenticated player's data. Both Python
and Edge implement this custom-v1 endpoint; it is not an original-game route.

```json
{
  "version": 1,
  "scope": "wallet-and-characters",
  "complete": true,
  "player": {"id": "<player UUID>", "display_name": "<name>", "diamonds": 10000},
  "inventory": [
    {"character_id": 123, "native_id": 1, "copies": 1, "level": 1}
  ]
}
```

The numbers in this example are illustrative. Empty inventory is `[]`.
`version` identifies the response format, not a revision counter. `complete`
applies only to the declared wallet-and-characters scope. Equipment, party
slots, experience, ability boards, quests and ranking state are not included.

Wallet and inventory are read by **one SELECT**, so both reflect the same
committed database snapshot. An unfinished or rolled-back draw is not exposed.
See [PostgreSQL Read Committed](https://www.postgresql.org/docs/current/transaction-iso.html#XACT-READ-COMMITTED).
The response contains all owned characters, ordered by `native_id`, without the
50/200-row pagination limits of the browsing endpoint. No state or IDs are
created by reading it. Responses use `Cache-Control: no-store`; token hashes and
other players' data are never returned.

## Reconnect integration requirements

The future client bridge must authenticate, fetch and validate the whole
snapshot, construct a candidate state, and replace its personal-backend state
only when that candidate is complete. A failed request is not empty inventory.
Serialize snapshots with draws, or discard older in-flight reads after a draw,
so a response that started earlier cannot overwrite a newer local result.
A snapshot is a point-in-time read, not a subscription or a permanent lock.

Do not use this endpoint to overwrite the original offline save. A new backend
account can legitimately have zero inventory while the original save owns many
characters. Import/reconciliation and full native character construction remain
unimplemented. This endpoint exposes persistent server ownership for that
future integration; it does not connect or modify the APK by itself.

Tests exercise authentication, other-player isolation, reconnect after a draw,
read-only behavior, 201 owned characters without truncation, and snapshots taken
while another connection holds provisional wallet/inventory writes, followed
by either commit or rollback.

## Deployment verification

On 2026-09-24, commit `aded4c828a42e8e5e1413f5b7f0e0d7f1d99e343`
passed 65 Python tests and 17 Edge API tests (18 Python-specific tests skipped),
plus client probe and asset/export checks. The endpoint was deployed in
`saomd-api` version 4 without a schema migration.

A live authenticated GET returned HTTP 200, `Cache-Control: no-store`, 10,000
diamonds and zero inventory rows for the existing personal account. A request
without authentication returned 401. Verification performed no live draw or
state write. Original APK integration and offline-save reconciliation remain
outstanding.

## Registered account owned-only profile (2026-09-28)

The production v0.3 registration credential, stored by Android v0.4 using its encrypted no-backup identity, is an accepted bearer on the existing `saomd-api` custom-v1 endpoints. The registered-account restore no longer imports the DummyDriver's default 952-character roster: a new guard returns HTTP **409** to `POST /v1/player-state/merge-local` whenever the authenticated account has a non-null `player_code`. The earlier manually created personal backend account, whose code remains NULL, can still use its legacy bridge and is never migrated into the newly registered account.

New **read-only** `GET /v1/owned-profile`, live in `saomd-api` version **15**, returns one committed SELECT snapshot with `version:1`, `build:555`, `scope:"registered-owned-profile"`, `complete:true`, player UUID/public code/display_name/diamonds/rank/rank_exp, favourite master ID, exactly the authenticated player's complete inventory and currently active 1..3 party slots. Inventory records carry `character_id` (master ID), `backend_owned_id` (global DB-native identity, **NOT** DummyDriver owned ID), name/rarity/sprite image/character level/copies. The endpoint rejects a legacy code-less account, missing rank profile, a missing first owned party member, unowned favourite, malformed rows or inconsistent snapshot. No bearer/credential/token hash appears in response. It does not write data, enable draws, or mutate the app.

The additive live migration `20260928140807_registered_starter_and_player_progress` made new accounts rank 1/EXP 0 with initial single owned **11001 (1★ Kirito, source sprite `1_kirito_11001`)**, favourite master 11001 and party slot 1=11001. Database composite FKs enforce that party and favourite reference the authenticated player's own inventory. Rank constraint 1..255; EXP nonnegative. Existing TwinSky234 manual account stays 952 inventory/51 old draws/200 diamonds with no registered profile created.

Pure contract regression suite in `tests/owned_profile_contract.test.mjs` is part of GitHub Actions. The workflow run for commit `05b17a544428fd7442432a0e44df394c1fdfb221` completed **success**, after the old local disposable `backend/schema.sql` was aligned to include the already-hosted `player_code` column. The hosted read-only SQL was independently executed against the new player and returned exactly one complete Kirito/party/rank row. Production deployment reused unchanged historical/step-up dependencies and original custom bearer verification mode, only adding the new route and registered-account legacy-merge guard.

IMPORTANT: v0.4 Android currently calls `/v1/me` and `/v1/player-state`, **not** the new `/v1/owned-profile`. Thus a v0.4 app relaunch should now log `server-state-read-only-ok inventoryCount=1` (the starter is hosted), but the original DummyDriver's all-character in-game roster remains unchanged. Native owned-only Town/party requires a separately tested future client update; do not claim it from backend-only work.
