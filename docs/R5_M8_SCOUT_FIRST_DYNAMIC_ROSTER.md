# R5 M8 — Scout first: authenticated draw → dynamically owned original characters

**Decision date:** 2026-09-30 SGT. User explicitly paused original Kirito Level1 repair: native original K1 Kirito **LV70 is an acceptable temporary gameplay baseline**. Do not block playability on the original starter level or silently mask the Character Info number. User prioritizes restoring actual Scout and genuinely expanding the roster after each server draw.

## Unchanged actual device baseline

- The user's only authorized signed R5 ARM64 at BlueStacks `127.0.0.1:5595` has SHA256 `e7145e9efb828477f6e88f9e08d3ce2ba7b54c9725a5baff922b9d1ea25a68ab`; signed BASE stays SHA256 `9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b`, exactly nine package splits.
- Actual screenshot: one original one-star Kirito LV70, Town works and **no offline 952 extras**. Android first-launch K1 logged 954 attempts, one starter and 953 skipped; common original native getters reported one local ID1. Actual N-owned/Level1 addition never proved, and earlier filtered collector may have lost Frida/Java startup logs. Do **not** ask user to reinstall the current R5 APK, clear native save or force Level1.
- Existing backend registration grants original master11001 with backend level1 and a separate stable `backend_owned_id`. For this milestone, **native local ID1 Kirito stays at his original current in-game Level70; no raw +0x70 overwrite or label fake**.

## Objective: one verified normal character Scout end-to-end, then eleven

An explicit in-game **personal character Scout** single selection (normal banner `personal-client555`, 25 personal diamonds) must:
1. Open the original native Scout footer/list and show an actual validated banner, wallet and price. Opening the menu/refreshing/relaunching never charges.
2. Only after native confirmation, create a durable account/device/banner/count idempotency intent **before** POST. Replays reuse that key. The account is from authenticated **registered** `GET /v1/owned-profile`, not old hardcoded legacy `ACCOUNT`; the original offline DummyDriver 952 array is never captured or imported.
3. Supabase existing authenticated Edge `POST /v1/gacha/draw` locks player wallet, chooses only a configured original 896-master personal pool, increments `saomd.inventory` or `copies` and item duplicate rewards, saves result/draw history/ledger and wallet debit **in one transaction**; exact request-key retry returns saved result. No speculative schema migration/live account changes were made here.
4. Read a fresh complete `/v1/owned-profile`, verify same registered player, exact before/after wallet and character identities/copy sequence. A first new master gets a positive stable original-game native owned local ID (starter remains local1), even if that master did **not** occur in the previous one-Kirito local vector.
5. Deliver a full original native one-result record with *backend* owner identity to the existing verified Scout callback/animation; use the original `UserCharacter` factory/append chain to obtain a real game character for the new master. Existing K1 level remains LV70; acquired originals can temporarily display their existing default/max native gameplay Level, so long as genuine model/ID and server ownership agree.
6. Complete the native readback: N actual unique local/master pairs from GameApi+0xe0 match a fresh same-account authenticated full owned profile, acquired hero appears in Inventory/Member Selection and can be selected for Party. **Animation alone is not an ownership receipt.** Only then acknowledge durable journal. A played-but-not-yet-acknowledged result should never automatically charge again or blindly replay a native append.
7. Close/restart same SAOMD instance: owned count and hero remain. Different new players still start with only one original Kirito. Duplicate pull increments backend copies/reward but not unique N count. Then verify eleven-draw order/repeated masters and keep step-up/historical rules in later milestones unless actually complete/quoted.

## Implemented source (all pushed, SOURCE/CI only; no new signed APK installed)

- `tools/r5_registered_scout_contract.py`: pure complete-profile before/draw/after validator; wallet, one/eleven results, chronological duplicates, stable ID map, new master set; zero offline 952 dependency.
- `tools/r5_registered_scout_backend.py`: registered account from authenticated profile, read-only Scout init, strict quoted price25 and original pool, explicit confirmed draw, durable SQLite journal before POST, exact Supabase same-key replay, fresh owned-profile, immutable prepared records, separate native-confirmed ACK. Only `init/draw` accepted on generic request channel; not `ack-native`.
- `client/r5_registered_scout_delivery.mjs`: strict source-side new-owner identity/native full-record contract and a **separate** original owned-vector readback validator for future ACK, allowing original native Kirito LV70/default acquired Level while exact master/local counts stay strict.
- `client/r5_registered_scout_live.js`: reviewed original character Scout UI interface, native list/draw callbacks via `client/scout_preview.js`, personalized wallet and real full native result event (no pre-existing offline roster ID lookup). **Requires a yet-to-be-reviewed secure authenticated `SAOMDR5ScoutTransport`; it is NOT bundled or activated in the user's current signed APK.** On pending replay it NEVER emits a duplicate original draw/append event blindly.
- `client/scout_preview.js`: only when `SAOMDR5RegisteredScoutMode` is set, skips historical DummyDriver 952 capture.
- `client/r5_owned_native_append_source.js`: scout-first leaves already-constructed native Kirito AND acquired gameplay levels untouched; new hero factory still uses pinned original Scout chain and constructor protected level/map hydrator, original vector push; requires original v0.5a complete account proof. Strict N-owned master/local IDs and count; no blanket roster unlock. This code is **not Android-verified**.
- `client/r5_scout_first_release_gate.mjs`: different from deferred Level1/all-features final gate. Actual Android user-reported and log-backed Scout/charged wallet/new hero/persistence gates required; mock/source pass cannot mark actual acceptance.

Focused tests:
`tests/test_r5_registered_scout_contract.py`,
`tests/test_r5_registered_scout_backend.py`,
`tests/test_r5_registered_scout_delivery.test.mjs`,
`tests/test_r5_registered_scout_live.test.cjs`,
`tests/test_r5_scout_first_release_gate.test.mjs`,
`tests/test_r5_owned_native_factory_runtime_mock.test.mjs`,
`tests/test_r5_owned_native_factory_provenance.test.mjs`.
Workflow `.github/workflows/r5-scout-core-tests.yml` performs no external network, actual charged draw, install or account mutations. Existing raw Gadget17.18.0 loader workflow runs separately.

## Real blockers before sending a test APK

1. **Transport:** current signed R5 embeds Frida17.18 in `interaction.type=script` as an autonomous raw `.js` agent; old Python/PowerShell `-LiveScout` attaches to a DIFFERENT *listen* Gadget model, uses hardcoded legacy account and 952 baseline merge. NEVER ask user to run old LiveScout on registered account. Need a reviewed authenticated PC bridge or original BASE Java account transport with explicit match to active on-device account, without exposing bearer credentials to game scripts/logs.
2. **Fresh owned-profile:** original v0.5a verifier may read profile only at startup; prove how native N-owned hydrator obtains a **fresh same-account original verifier** after Scout POST. Stale snapshot must not append unowned/wrong-account objects or falsely ACK.
3. **Original Scout entry:** integrate registered frontend alongside byte-pinned K1 first-boot; original lock/footer/list callback and original result event must work together with standalone Gadget and native vector without duplicate hooks or partial C++ allocation. Test first with preview/0 charged draws; gate first charged test on all read-only diagnostics.
4. **Receipt and persistence:** implement trusted native readback → journal ACK, one successful earned N-model after draw, no offline objects, restart UI/screenshots; ensure same request key after transient failures, no double charge.
5. Package only a separately authorized **ONE signed inherited ARM64 test** with exact BASE/signature, 5595 fresh read-only nine-split preflight, no install retry or clearing save. User will get exact command and one ZIP **when the candidate is actually ready**.

Party/Favourite native confirmation clicks, solo ranking, original starter level1, broader historically reconstructed Scout banners and artworks are secondary to this first core loop. Preserve current user gameplay until first preview candidate is proven off-device.
