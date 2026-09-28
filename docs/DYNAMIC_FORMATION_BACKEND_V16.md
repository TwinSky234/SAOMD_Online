# Dynamic owned Party/Favourite backend — saomd-api v16

**2026-09-29 SGT. Backend milestone implemented and deployed; Android integration still pending.**

## Product rules (user-confirmed)

- Every **new automatically registered** player is granted exactly **one** free 1★ [The Swordsman] Kirito, master character **11001**, character level **1**, as an initial starter. Initial Party slot1 and initial favourite default to Kirito **ONCE**.
- Kirito is NOT a permanent Party member. After players earn other characters through future Scout/rewards, they can change Slot1 to any authentically owned character and remove Kirito from active Party entirely. Kirito stays in owned inventory and favourites may be changed to another owned character or cleared. These choices persist; login/public-code updates must never silently re-seed or force slot1/favourite back.
- Party must retain an occupied slot1 (playable team leader) and may contain at most 3 distinct owned characters, one per slot. The server checks each master ID against this authenticated player's own inventory (in addition to composite SQL FKs). The old manual `TwinSky234` 952 roster stays parked and unregistered, never merged into the new Player Code. Native DummyDriver 952 and offline local ID71 are NOT authoritative ownership.
- Character master ID, backend-owned item ID, and offline/native owned ID are different namespaces. API callers write only **`character_id` = master ID**, not the `backend_owned_id` or generated local IDs.

## Applied migration

GitHub `supabase/migrations/20260929030900_once_only_starter_and_formation_revision.sql` committed (safety fix commit `828190c4e01a88f25725a9538f5fd58d4ac03013`) and successfully applied to private Supabase project `dwttylsjxqgpukszxayf` under migration `once_only_starter_and_formation_revision`. New RLS-private tables:

- `saomd.registered_starter_grants(player_id PK,granted_at)` acts as a durable, transactionally inserted one-time starter marker. Existing registered players were backfilled into this marker **without issuing any items or rewriting their formation**. Trigger `initialize_registered_starter()` now avoids re-granting on non-null→non-null Player Code changes and avoids accidental conversion of a populated legacy manual account; new registration inserts marker, one Kirito, rank1/EXP0, initial Party/favourite, and formation revision1 within one SQL transaction.
- `saomd.player_formation_revisions(player_id PK,revision>=1,updated_at)` gives each registered player a monotonic optimistic-concurrency token. Existing main registered player was backfilled to revision1. Both new tables have RLS enabled and public/anon/authenticated direct grants revoked.

**Verified production before/after** with read-only SQL: precisely 1 registered player and 1 old manual account; main account still **one** owned Kirito11001, 0 draws, Slot1/Favourite11001; old manual still **952** inventory entries and **51** draw records, no Party defaults. After migration, `registered_starter_grants` count1, formation revisions count1, revision1, legacy grants count0. The currently deployed SQL trigger definition was read back and matched the intended guarded source.

## Deployed Edge Function

`saomd-api` **v16 ACTIVE** (previous v15), preserving the existing custom hashed installation Bearer authentication (`verify_jwt:false` is unchanged because this function authenticates its own secret token). Deployment includes exactly six GitHub source files: `index.ts`, `step_up.mjs`, `historical_rules.mjs`, `owned_profile_contract.mjs`, **new `formation_contract.mjs`**, and unchanged `deno.json`. Post-deployment connector readback verified that **all six deployed files are byte-for-byte identical to GitHub**. Prior live v15 `index.ts` compared exactly against v16 with just these intended new edits stripped; historical rules, step-up and runtime config were unchanged.

- `GET /v1/owned-profile` (registered bearer only) now returns previous complete server-owned inventory/rank/favourite/Party plus **`formation_revision`** (top-level positive integer); single SELECT ensures formation and ownership are a coherent read snapshot. Main account's production read-only SQL join returns formation_revision1 / Kirito11001 level1 / Slot1 Kirito / favourite Kirito. Does not import DummyDriver.
- `PUT /v1/party` (registered bearer only):
  ```json
  {"expected_revision":1,"slots":[{"slot":1,"character_id":11001}]}
  ```
  Once a second master is legitimately owned, an example replacement is `{"expected_revision":2,"slots":[{"slot":1,"character_id":12001}]}`. The example 12001 MUST NOT be sent to the main account unless actually acquired. The route validates strict fields/master IDs, exactly 1–3 distinct slots, Slot1 required, uniqueness and **same authenticated player ownership**; it locks the player + revision, checks expected revision, atomically replaces Party slots and increments formation revision. Reply: `{"version":1,"build":555,"scope":"registered-formation-write","complete":true,"formation_revision":<new>,"party":[{"slot":1,"character_id":<master>,"backend_owned_id":<server-owned-id>}]}`. Sender must then GET owned-profile again.
- `PUT /v1/favorite` (registered bearer only):
  ```json
  {"expected_revision":1,"character_id":11001}
  ```
  The character master ID can be any genuinely owned master; explicit `null` clears the favourite. The route validates same-player ownership when nonnull, updates `player_profile` under player+revision lock, and increments formation revision. Reply includes `formation_revision` and `favorite_character_id`.
- Error rules: missing/invalid Bearer →401; stale revision/legacy account/incomplete profile →409; malformed or not-owned requested Party/Favourite →422. An outdated device must **GET owned-profile and retry after user confirmation** rather than overwriting another device's Party/Favourite. The write endpoints do NOT authorize changing owned inventory, spending diamonds, editing game saves, or enabling Scout. Existing `/v1/player-state/merge-local` remains 409 for registered account.
- Existing Party and favourite composite foreign keys continue to enforce SAME `player_id` as inventory. API never accepts `backend_owned_id`, local DummyDriver IDs or account UUIDs from input in place of authenticated player identity.

## Tests and limitations

New `tests/formation_contract.test.mjs` contains 8 scenarios: one starter, earned member replaces Kirito, Kirito removed from active formation but retained as owned, required Slot1, no duplicates, reject bad revisions or wrong ID namespaces, owned favourite/nullable clear, and reject unowned/duplicate server inventory. Tested locally with Node v22: **8/8 passed**. Representative local integration of actual read-model logic + formation validators: **11/11 passed**. Existing GitHub `tests/owned_profile_contract.test.mjs` and `tests/registered_owned_roster_policy.test.mjs` were extended to enforce consistent `formation_revision` and dynamic non-Kirito Party/Favourite tests. CI status may lag; do not report green until checked. No production Party/Favourite WRITE call was made using the user's account; private backend deployment, data/schema verification and local pure tests are complete, but full authenticated HTTP roundtrip and on-device UI integration remain to be tested.

## Next client milestone (source-only until gated Windows build)

1. Inspect existing `android/smali/SaomdStandaloneProfile.smali` from v0.4 base: it currently uses the preserved installation Keystore Bearer on a background thread to GET `/v1/me` and `/v1/player-state`, validating UUID and logging only a coarse count. New client should additionally GET **`/v1/owned-profile`**, validate `version=1,build=555,scope,complete,player UUID/public Player Code,formation_revision,rank<=255,inventory/Party/favourite same-player ownership`; never expose bearer/token or entire inventory in Logcat. Read-only pilot first; do NOT modify native save or roster, and do NOT push a simulated Party write.
2. Since Java smali lives in the **base APK**, this is not another one-ARM64-only v045 patch: any future on-device update must separately prepare a newly signed **base + ARM64 inherited update**, pin ACTUALLY installed v0.4 original base and v0.4.5 ARM64 checksums/unchanged signer, preflight-only before install, preserve the other 8 split APKs and app/Keystore data on existing BlueStacks `127.0.0.1:5595`. Never uninstall, clear storage or touch existing 5575/5585. User hasn't supplied complete signed v045 build report/new SHA in prior reply (only build tail and device preflight), so obtain verified local SHA from their on-disk signed v045 report before designing the next install.
3. Full v0.5 dynamic owned-only display needs a safe UI-facing owned list/Party adapter; static research found **21 direct native readers** of GameApi+e0 character vector. Never splice/free 951 generated offline pointers or replace the protected master getter globally. Source-only regression design must include server-owned N-character roster and starter Kirito only as initial default, not permanent lock.

The current working installed APK remains v0.4.5, read-only native diagnostic; all Town/Party/Member Selection screens were user-confirmed functioning. No user PowerShell command is necessary for this deployed backend stage.
