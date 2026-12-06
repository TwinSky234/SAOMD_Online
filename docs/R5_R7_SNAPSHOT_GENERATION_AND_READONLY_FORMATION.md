# R5 R7 — Same-account snapshot generation and read-only Party/Favourite native references
2026-09-29 SGT. GitHub source-only; **NO signed APK, backend write/deployment, installation, emulator action or user download.**

## Why this R5 revision was needed

The previous read-only original v0.5a bridge correlated each /v1/owned-profile response with the original success log on its Java thread, but overlapping verifications on DIFFERENT threads could finish out of order. An older complete response (or older failed response) could overwrite/clear an authenticated, newer formation snapshot.

Also, checking only the original native global vector's header/begin/end does not detect replacement of entries **inside the same allocation**. A cached map could then refer to character objects no longer present in the original source roster.

## Implemented

- `client/r5_original_v05a_bridge_source.js` at commit **04f84215**: associates each original verifier frame with the monotonic generation at invocation start, publishes only if it is still current, ignores the result of obsolete frames without clearing a newer result, and only removes a thread's exact matching frame. No second request, no credentials logged or retained, no backend writes. `tests/test_r5_integrated_source_builder.test.mjs` at **618b61d1** adds simulated overlapping Java threads: newer successful revision2 must persist after old revision1 success, newer success must survive an older failure, and newer verification failure must not resurrect an obsolete old success. CI run for **618b61d1** finished SUCCESS.
- `client/r5_combined_native_source_pilot.js` at **96c55179**: full original pointer-span equality check in addition to header/begin/end, including before native Level override and after selection/before publication. A concurrent account verification or same-allocation vector mutation fails the scoped receiver to EMPTY input instead of reusing stale owned native objects.
- `tests/test_r5_combined_native_runtime_mock.test.mjs` at **ec202051** adds original global roster pointer mutation, native Level overlay rejection, and mid-selection profile re-verification. CI run for **ec202051** finished SUCCESS.
- `client/r5_combined_native_source_pilot.js` at **c048d713** adds `resolveReadOnlyFormation()`: a future Town/Party UI adapter can obtain ONLY the presently authenticated formation with actual native object pointers for the current server-chosen Party slots and Favourite. Uses exact catalogue master/local native ID and same original-object pointer, current profile epoch, current full original pointer span, and server character level. Importantly, Kirito is not hardcoded: when the backend owns and selects Asuna as Party1/Favourite, those references resolve to Asuna without removing Kirito from permanent owned inventory. Empty Favourite stays empty. **No original native Party/save mutation and no actual Town/Party hook installed.**
- `tests/test_r5_combined_native_runtime_mock.test.mjs` at **be931db1** expands the combined native mock suite to **21 tests**, including read-only default Kirito native Party/Favourite reference, later server-selected Asuna, null favourite, stale/invalid native state and changed native model.
- `client/r5_combined_native_source_pilot.js` commit **bd0d4220** exposes `readOnlyFormationPointerMappingReady` in the internal release diagnostics, distinctly preserving `nativeTownOrPartyDisplayHookInstalled:false` and `actualPartyAndFavouriteActionCallbacks:false`. Source test success cannot silently turn a release gate green.

## Existing backend registration guarantee

Repo already contains `supabase/migrations/20260929030900_once_only_starter_and_formation_revision.sql`, which introduces an idempotent one-time starter marker. It prevents a later update to an existing registered Player Code from reinstating Kirito into Party1 or Favourite. This earlier code was inspected only; no DB deployment/mutation was needed here.

## Remaining R5 release blockers

The actual original native Inventory/Town/Party/Character Detail/Favourite view entrypoints and all count/level consumers have not been proven/correctly bound to authenticated ownership across screens. New source `resolveReadOnlyFormation()` supplies safe inputs for future Town/Party adapters but does **not** edit native Party/UI by itself. Native generated Level70 remains in original DummyDriver; two candidate display register overrides alone are not native playable Level1 hydration. Explicit player-action Party/Favourite controller still needs real UI event and trusted auth transport wiring; missing legitimately acquired native models require hydration. Prior questionable count arithmetic override is disabled. Scout and charged draws OFF.

**Installation rule:** no R5 APK or installation command until these complete/native-release gates pass; do not change v0.5a BASE + R4.4 ARM64 currently running on the user's BlueStacks5595, uninstall, clear data, retry an ambiguous installation, import all 952 offline DummyDriver rows, or request unnecessary intermediate ZIP downloads.
