# Registered-only player restoration: owned inventory, Town, party, Scout, rewards

Decision made 2026-09-28: automatically registered public Player Code `SAO-0A3A7E7FB70EE041F5A9` is the **only new main account**. Legacy manual `TwinSky234` backend's 952 inventory rows, earlier 51 Scout test draws and previous wallet remain parked and are NOT migrated, imported, merged or deleted. Do not infer personal ownership from original build-555 DummyDriver's all-character default roster.

## Clarification: Kirito is a one-time starter, NEVER a permanent party restriction (2026-09-29)

**User explicitly confirmed**: every newly registered player is granted exactly ONE initial free playable 1★ [The Swordsman] Kirito, master11001 at character level1. This grant automatically puts Kirito in party slot1 and (initially) favourite/showcase ONLY AS A REGISTRATION DEFAULT. After the initial account is created, party membership is fully player-controlled: the user can obtain other server-owned characters via Scout/rewards, replace Kirito in the first slot, rearrange all valid party slots, remove Kirito from active party entirely, and change favourite/showcase to any owned character. Kirito remains in authenticated owned inventory unless a separately defined explicit inventory operation changes ownership. Re-login, re-enrollment, backend reads, client restart, profile update or subsequent party writes MUST NOT force Kirito back into slot1 or overwrite a user-selected favourite/party. The starter grant itself must be atomic/idempotent and must not duplicate inventory entries on retry; future legitimately acquired copies follow documented duplicate rules, not the initial grant restriction.

**Critical engineering correction:** v0.4.3–v0.4.5's Kirito ID71 discovery and build555 native routine at RVA `0xe9157c` hardcoding master11001 are **initial-state/debugging evidence only**, NOT a general party reader, not the basis for permanent Kirito-only Town rendering, and not a permanent scene/party selection policy. v0.5's initial visible set equals one Kirito only BECAUSE the server profile currently owns one character. It MUST support N server-owned characters after later acquisition and display/allow only the selected authenticated party/favourite; ownership and chosen character IDs drive the client, no `if (master === 11001)` permanent eligibility rule. Use party slot identities from complete authenticated `GET /v1/owned-profile` and backend-verified updates, not an unconditional on-startup client reset.

**Migration/trigger audit gate:** existing `saomd.initialize_registered_starter()` was installed as an AFTER INSERT or player-code update trigger with idempotent inserts. Before enabling party/favourite mutations or edits to player code, review trigger's full existing logic: it MUST provision defaults only for a genuinely not-yet-initialized account, not re-add/reset Kirito's initial slot after the player has changed their party (including if slot1 is intentionally emptied) or restore Kirito as favourite. If needed, add a durable initialization marker or separate registration-only trigger, with regression tests: new player gets one starter and slot1; changing slot1 to another owned master survives refresh/relogin/profile update; empty slot1 stays empty if supported; independently changing favourite survives; repeated registration/retries do not duplicate starter.

## Requested new-player contract

- On brand-new registration, provision exactly one owned character: **master ID 11001, 1★ [The Swordsman] Kirito** (verified catalogue `name=Kirito`, `rarity=1`, `sprite_image=1_kirito_11001`). Add it to first active party slot and favourite/showcase; his initial *character* level is 1.
- Account *player rank* begins 1, `rank_exp=0`, and can never exceed 255. Character level is separate; do not conflate the two.
- Town, party edit, equipment loadouts and owned inventory display must be derived only from authenticated server ownership. DummyDriver's generated default 952-character list is neither automatically owned nor a recoverable original save.
- Username is customizable within agreed bounds; favourites and party slots require that character to be owned by **this** account, enforced in PostgreSQL as well as in the APK. Ranking/event title display must require a previously earned title, not accept arbitrary string IDs.
- Character obtained in Scout must be committed exactly once, then appear in inventory and Town/party choices; duplicates follow explicitly configured copies/reward rules; no implicit ownership of historical Scout pool.
- Subsequent phases: owned equipment (weapon/armor/accessory); gift box; item/material inventory; quest rewards and drops; EXP ledgers and player-rank increases to 255. All must be authenticated, transactional and replay-safe.
- Native save/profile must never be overwritten with an empty/incomplete server snapshot. Before the native-all-roster bypass is activated, trace full creation/selection/party references and prove player-owned roster + Kirito Town on build 555. Missing backend and offline/network failure should fail closed for live Scout and avoid corrupting saved party.
- Use existing occupied BlueStacks `127.0.0.1:5595` for verified in-place two-APK inherit-existing updates. No new instance, uninstall, or Clear Storage. The v0.4 APK already proves authenticated /v1/me and /v1/player-state but only read-only and still shows the original DummyDriver; v0.4 `native-runtime-not-ready` means its 30 early observations did not obtain a full character vector (not data deletion).
- Existing full 952-character manual backend inventory is *not* a migration source. Registered-account requests to deprecated `/v1/player-state/merge-local` MUST return 409 to block accidentally importing the generated offline roster.

## Completed backend milestone (hosted migration 20260928140807)

Additive migration `supabase/migrations/20260928140807_registered_starter_and_player_progress.sql` applied successfully to the production project:

- `saomd.player_progress`: rank 1..255; nonnegative rank EXP.
- `saomd.player_profile`: optional favourite enforced by composite FK to own `saomd.inventory`.
- `saomd.player_party_slots`: slots 1..3, unique owned character per slot, composite FK to same-account inventory.
- `saomd.initialize_registered_starter()` after INSERT or player-code update provisions master 11001, rank1/EXP0, favourite11001 and party slot1 for automatic *registered* accounts only; idempotent inserts. Existing pre-migration registered account backfilled without deleting, duplicating or charging anything.
- All three new tables have RLS enabled and direct public/anon/authenticated access revoked.
- Read-only verification: new Player Code has **1 owned row** (`11001`), rank 1, EXP 0, favourite `11001`, slot1 `11001`, 0 diamonds and 0 draws. Older manual `TwinSky234` unchanged at 952 rows, 51 draws, 200 diamonds, and intentionally has no new registered profile row.

`inventory.native_id` is a global backend-owned identity sequence and is NOT interchangeable with local DummyDriver owned-character integer IDs. Mapping by verified master ID and ownership scope must be designed before native roster hydration.

## Implementing next

1. Add strict authenticated `GET /v1/owned-profile`: one snapshot of server-owned inventory, rank/EXP, favourite, and party; new accounts only. Prevent legacy `merge-local` from working on registered accounts. Existing `GET /v1/player-state` remains backward compatible. Tests validate ownership/party consistency, rank cap, no leaking secret token, and rejecting absent local-owned data.
2. Verify hosted read-only route for the newly registered player by requesting from the existing v0.4 Android credential in a *future app update* (do not ask user to paste bearer). As an immediate v0.4 sanity check, force-stop/relaunch and confirm its `SAOMD_PROFILE server-state-read-only-ok inventoryCount=1`.
3. Instrument the original build-555 offline roster factory, save ownership, party selection and Town leader lifecycle; obtain complete later-scene capture. Do not blindly delete native objects or change global master-data list. Develop a guarded candidate native owned-roster hydrator: only Kirito at first, explicit stable backend↔local owned-ID mapping, restore from last complete authenticated snapshot, preserve safe Town fallback on offline/error, never add unowned characters to party.
4. Only after owned-only Town/party/device tests pass, restore persistent name/favourite/earned titles and authenticated party/equipment writes; preserve equipped slot references and prevent cross-player items.
5. Integrate original banners/images and Scout callbacks with server transaction+durable on-device draw journal; verify 1 and 11 results, duplicates, ACK/replay, and immediate owner inventory reconciliation before exposing paid draw UI.
6. Add gift box, item/equipment/quest drop inventories and claim/debit ledgers. Add deterministic quest EXP rewards and rank thresholds bounded at 255, with idempotent quest completion. Solo ranking follows once quest clear and equipment state is sound.

Only claim a feature 'working in SAOMD' after its *Android runtime UI* is verified; backend schema alone is not game UI integration.
