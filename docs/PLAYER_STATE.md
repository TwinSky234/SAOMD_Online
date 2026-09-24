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
