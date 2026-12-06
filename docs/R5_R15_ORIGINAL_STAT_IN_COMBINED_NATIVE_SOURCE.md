# R5 R15 — ORIGINAL Kirito11001 stat source connected inside combined native R5 agent (SOURCE ONLY)

29 September 2026 SGT. No user download required. No emulator/ADB, backend request/write, native save/global 952-pointer vector mutation, APK signing or installation. Existing v0.5a BASE and signed R4.4 ARM64 on `127.0.0.1:5595` remain unchanged, and Scout/charged draws remain OFF.

## What actually changed versus R14

R14 separately validated genuine original `character.bin` and produced source-only `client/r5_original_kirito_stat_reference.mjs` plus green-CI static proof `docs/R5_R14_ORIGINAL_KIRITO11001_CATALOGUE_REFERENCE.json` (original 955-character asset SHA `9c943292b9e838e2824a8223e86486563cf320d61ba06d348c815d09cafcbbcf`). R15 now puts these in the **SAME deterministically assembled R5 native source** as the original v0.5a verifier, original full/native pointer source, authenticated Inventory/Party/Favourite/Detail views and two scoped receiver callers:

- `tools/build_r5_integrated_source.mjs` commit `c1771de4` expands from 8 to **10 separately hashed inputs**: eight previous source units PLUS Kirito stat contract and pinned original proof JSON. The Node builder calls `validateOriginalKiritoStatEvidence(proof)` before assembly and refuses a changed original binary/schema/decoded SHA, master ID, rarity, HP/ATK/DEF and all other source stat structs, and any proof claiming unverified playable Level1 or native writes.
- Stat functions are converted from the pure ESM exports into their own `globalThis.SAOMDR5OriginalKiritoStats` isolated lexical closure in the generated source (not merely left as an unused GitHub module), retaining pinned proof privately. Exposes only `source()` (immutable original provenance/stats) and `prepareOwnedKiritoStatResearch(frame,view)`, always requiring original v0.5a authenticated and native-owned context for an account-linked starter. No credential handling or game/roster mutation.
- `client/r5_combined_native_source_pilot.js` commit `619d54ff` adds **internal only** `readAuthenticatedStarterStatReference()`: obtains current original v0.5a same-thread verified frame, previously completed native index/full original 952-object pointer identity validation and authenticated owned-only scene view, then validates original master11001/rarity1/server level1 and original local ID (71 from proven native scan). Rechecks original verifier epoch/snapshot and ALL original native source pointer identities AFTER stat lookup before returning. Any incomplete account/changed original game roster, unowned/stale Kirito or later server level2 fails closed. It never invokes original native stat setter, modifies local generated Level70 or changes original global vector.
- The internal read-only `releaseGates` reports `originalKiritoStatSourceConnected`, explicitly maintains `actualPlayableNativeLevel1StatFormulaVerified:false` and `readyForUserApkInstall:false`.
- `tests/test_r5_integrated_source_builder.test.mjs` commit `096eb3eb` now checks the 10 true source components, original pinned stat module precedes runtime and simulated source proof tampering blocks assembly. `tests/test_r5_combined_native_runtime_mock.test.mjs` commit `ee0d5ed5` adds original stat lookup with verified Kirito11001/local71/serverLevel1, later legitimately earned Asuna Party1/Favourite without forcing Kirito again, missing original v0.5a verification, missing/relocated native index, verifier generation changes during native lookup and post-disposal failure to leak original stat research.

## Verified original catalogue fields carried into one combined source

| Original source stat | base_value | max_value | limit_break_max_value |
|---|---:|---:|---:|
| HP | 1090 | 2708 | 3369 |
| Attack | 263 | 655 | 815 |
| Defence | 211 | 525 | 653 |
| MP | 54 | 54 | 54 |
| Critical chance (raw native units) | 245 | 608 | 757 |
| Accuracy (raw native units) | 10000 | 10000 | 10000 |

Source values are NOT actual verified **playable Level1** in the original game. Original native readLevel function body `0xB2D224`, per-level stat scaling, combat consumers and safe character hydrator are still missing. Native DummyDriver Kirito remains generated at Level70 internally; R15 only connects immutable, hash-verified correct original source values to an authentically owned Level1 backend record in source.

## Android release disposition

Still FOUR high-level blockers from R12: (1) other original screen ownership/true counts; (2) original playable native Level1/stat model logic using this newly integrated exact data; (3) actual native Party/Favourite click→current credential PUT→fresh original verification; (4) exact signed one-split candidate, actual5595 read-only nine-split preflight, specific separate user installation approval, then real six-screen Android/relaunch acceptance. No more R4 observer loops or repeated upload of original receiver evidence. The historical full original ARM64 ELF is still unavailable in currently attached/repo files; do not synthesize a fake native stat formula.

**CI:** The R14 overall commit `50d02860` run `36550854402` ended SUCCESS. R15 intermediate commits c1771de4 / 619d54ff had transient failures because 8-component builder tests had not yet been updated. The tests at 096eb3eb and ee0d5ed5 address this; check their actual latest workflow before declaring full R15 green.
