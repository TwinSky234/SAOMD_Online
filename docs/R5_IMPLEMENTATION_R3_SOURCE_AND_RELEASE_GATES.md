# R5 source checkpoint R3 — full display model, explicit formation controller, fail-closed scene gates

**29 September 2026 SGT. SOURCE ONLY.** This is concrete code checked into `codex/personal-backend`, not a signed APK or an installed update. User requested that no ZIP download, local extraction or emulator action be necessary at this stage.

## Actual code added to GitHub

Existing R5 source and tests were already in the branch:
- `client/r5_owned_scene_contract.mjs` and `tests/test_r5_owned_scene_contract.test.mjs`;
- `client/r5_scoped_pointer_projection.mjs` and `tests/test_r5_scoped_pointer_projection.test.mjs`;
- `client/r5_authenticated_snapshot_contract.mjs`, validated against user's pinned v0.5a BASE DEX.

This turn commits the previously ZIP-only **PURE** R2 logic and tests directly to GitHub:
- `client/r5_verified_dual_view.mjs`, `tests/test_r5_verified_dual_view.test.mjs`;
- `client/r5_formation_action_plan.mjs`, `tests/test_r5_formation_action_plan.test.mjs`.

Plus NEW R3 code:
- `client/r5_formation_controller.mjs` and `tests/test_r5_formation_controller.test.mjs`: no writes on construction/registration; only a real explicit UI choice triggers the injected authorized `PUT /v1/party` or `PUT /v1/favorite` call. It uses current server `formationRevision` for expected_revision, permits Kirito to be replaced by another genuinely owned character and Favourite to be cleared; refuses unowned/duplicated Party choices. It allows only one active request and NEVER blindly retries an uncertain transaction. The controller considers a change committed only if a fresh authenticated full owned-profile is published in the same session with **exactly prior revision +1** and the precise requested Party/Favourite selection. On timeouts or rejected/mismatched responses it locks further mutations until a separate fresh authenticated GET/verification recovers state. No bearer/token hardcoded or logged, no native save mutation. `authorizedPut` and `refreshAndVerify` remain injected trusted-port contracts: no actual Android UI button or HTTP write integration is installed.
- `client/r5_inventory_presentation.mjs` and `tests/test_r5_inventory_presentation.test.mjs`: derives owned inventory cards, eligible selector cards, Party and Favourite **exclusively from previously validated authenticated snapshot**, not native DummyDriver ownership. Original global 952 native object identities are only display-model candidates. Fresh one-star Kirito master 11001 is displayed at **server Level 1 in the pure model**, even when underlying DummyDriver object has generated level70. Subsequent legitimately earned Asuna (or dynamic N) can replace starter in Party without deleting starter ownership. Correctly distinguishes inventory count1 and empty eligible selector0.
- `client/r5_scene_access_guard.mjs` and `tests/test_r5_scene_access_guard.test.mjs`: model-level startup/navigation policy enumerating inventory, Party, Member Selection, character detail, Favourite. Refuses ALL routes if even one native adapter surface is uncovered, profile/session/revision is stale, count display is not authoritative, original 952 fallback is not disabled, or **actual native authoritative Level1 renderer is not verified**. This prevents presenting an incomplete source-only projection as safe for release. Model is not an installed native UI hook.
- `.github/workflows/backend-tests.yml` now includes all eight existing/new standalone pure R5 test files so future changes receive CI coverage.

## Grounded existing server contracts

`supabase/functions/saomd-api/index.ts` has authenticated `GET /v1/owned-profile`, transactional `PUT /v1/party`, `PUT /v1/favorite`. Both change paths row-lock same player/revision, reject unowned master IDs and stale `expected_revision`, increment revision **exactly once**; registration starter trigger does not run on Party edits. No backend deployment, database write or live API call was performed this turn.

## Verification and limits

Locally re-ran four R3 PURE node suites (verified dual-view 10, formation planner 7, controller 11, presentation 4, scene guard 9) = **41/41 PASS, zero failures** (exact distribution: 10+7+11+4+9). JavaScript source syntax for new modules checked by Node. Prior R2 Frida scoped Member Selection+count source is still the conversation-attached artifact `SAOMD-R5-Dual-View-Count-and-Formation-SOURCE-R2.zip` (SHA256 `375e56da5fdcbd33864da39178aa071919a6a12c0537ef8b72f051ec2d57bb54`) and is **NOT** the new standalone GitHub R3 controller or a signed Android update.

**CRITICAL REMAINING IMPLEMENTATION (do not claim R5 gameplay works yet):** actual original game's native card/Party Level display still reads generated local Level70; the server-Level1 R3 value has not been wired into that native row renderer. The 0x11ABC4C Member Selection receiver invokes a further indirect renderer via +0x700, and its concrete Level text setter is not established by the original one-time bounded evidence. Native count site 0x11AA3E8 is scoped source pilot, not proven to cover every UI inventory count. Every character-facing original route must be gated before new account can be allowed to see only one character. The Frida R2 pilot has NOT been reviewed/signed as an APK, and the controller's injected authorized request/refresh ports are NOT wired to the original game's user actions. Proper native object hydration for later owned characters missing local models is needed; do not silently discard them.

**No user action at this checkpoint**: do not download prior source ZIP just to preserve progress; all new pure source/test changes are committed. Keep live BlueStacks5595 installed exact v0.5a BASE + R4.4 ARM64 unchanged. No new APK, native/global/save/backend or Scout writes. Next engineering work is the missing native row Level1 presentation + remaining all-screen hooks, then prepare a complete pinned signed R5 candidate, preflight and request explicit approval before one inherited update and Android acceptance test.
