# SAOMD R5 R14 — Real original Kirito11001 stat structs recovered; gameplay formula still separate

**29 September 2026 SGT. Actual GitHub original build555 asset used; no BlueStacks/device/backend modification.**

## Source and proof

The repo already contains the original `split_InstallTimeAssetPack/assets/character.bin` (16,772,248 bytes), `fb/character.schema`, the exact converter `tools/decode_assets.py`, and a successfully decoded **955-original-character** asset snapshot. This provides a new, useful input for the still-unimplemented **playable** server Level1 hydrator, without needing the missing full original ELF to obtain raw catalogue values.

`tools/r5_original_character_reference.py` (initial commit `9c89a686`, source-drift check `4c6dda3a`) obtains one and only one catalogue master **11001**, verifies original rarity **1**, and validates the original BIN, canonical schema and converter JSON SHA256 against the existing signed-off decode manifest. Its source is read-only; it does NOT infer ownership from the 955 original characters, change native Level70, calculate a fabricated Level1 formula, patch an APK, call the backend or alter the player's save. Eight synthetic tests: `tests/test_r5_original_character_reference.py` commit `8b266725`.

**Real CI evidence** (all steps completed SUCCESS): <https://github.com/TwinSky234/SAOMD_Online/actions/runs/36549948646>, commit `95b13c0f`. The extractor produced `docs/R5_R14_ORIGINAL_KIRITO11001_CATALOGUE_REFERENCE.json` (committed from exact original CI output in commit `925c017c`, with documentary run URL). Actual original SHA256 values:

| Source | SHA256 |
|---|---|
| Original `character.bin` | `9c943292b9e838e2824a8223e86486563cf320d61ba06d348c815d09cafcbbcf` |
| Canonical `character.schema` | `531edf77d97da38d8c713bf571f92614f02ce5fb3e80446d7b8b998c023072d7` |
| Canonical decoded `character.json` | `9af4b990cddc3d672e3345bd496aeb5b49d5e9fa8d7ec7f7d55bd0d069ea41b6` |

## Genuine original master11001 / Kirito catalogue fields

Original name/character_name: `Kirito`. Original sprite image: `1_kirito_11001`. Rarity: **1**. Original ability board ID: **1**. Original sword-skill catalogue references: `111011`, `121011`, and zero sentinel; passive references: `301` and two zero sentinels. These are original catalogue IDs, not a basis for automatic server ownership.

The native source asset explicitly labels three stat-struct fields `base_value`, `max_value`, `limit_break_max_value`. Their **original raw values** are:

| Stat | base_value | max_value | limit_break_max_value |
|---|---:|---:|---:|
| HP | 1,090 | 2,708 | 3,369 |
| MP | 54 | 54 | 54 |
| Attack | 263 | 655 | 815 |
| Defence | 211 | 525 | 653 |
| Critical chance (raw game units) | 245 | 608 | 757 |
| Mental | 0 | 0 | 0 |
| Accuracy (raw game units) | 10,000 | 10,000 | 10,000 |
| Evasion | 0 | 0 | 0 |

**Important:** these are the exact `character.bin` stat-struct values, **NOT verified actual gameplay stats of an authenticated Level1 Kirito**. The native protected Level getter's complete body and combat-level/stat scaling algorithm remain unverified. Do NOT substitute these `base_value` fields into native character memory or replace the original generated Level70 by writing arbitrary bytes.

## Connected source work and release safeguards

- `client/r5_original_kirito_stat_reference.mjs` commit `78f5cfd8` checks the exact SOURCE hash/stat reference and links it to an existing **same original v0.5a verification epoch**, authenticated 1-star Kirito11001 at server level1 and corresponding owned-only native-scene row. A different player/unowned dummy, master71 instead of 11001, legitimate later level2, changed source hash or stale account epoch fail closed. It returns an immutable **static research reference** only and cannot alter the native object or claim playable level1.
- `tests/test_r5_original_kirito_stat_reference.test.mjs` commit `5b089617`: eight source tests, added to normal Node CI commit `02e5e3f4`.
- CI actual original asset extraction is now compared to the committed prior green run `docs/R5_R14_ORIGINAL_KIRITO11001_CATALOGUE_REFERENCE.json` using `--expected-reference` in workflow commit `eeef7665`. If original source/schema/stat fields unexpectedly change, compilation fails before shipping anything.
- `client/r5_android_release_gate.mjs` commit `968a6a74` now keeps distinct requirements for the pinned original source SHA, an actual verified native character/stat calculation and observed Kirito Level1 HP/ATK/DEF, **in addition to** the earlier two cosmetic Level-label sites. Test `tests/test_r5_android_release_gate.test.mjs` commit `80650287`. A green data-extraction unit test is not an Android-ready gameplay result.

## Remaining four major R5 release requirements

1. Real original Inventory/Town/Party/Character Detail/Favourite entrypoint and owned-only count renderer verification (the two source-proven local receiver paths are not all six screens).
2. Map the newly recovered genuine original stat source into the **real original native level/ability/combat scaling algorithm** and server-owned character hydration. This is now grounded in true character data but gameplay Level1 not yet implemented. Full original historical ARM64 ELF is still missing from current attachments/repo.
3. Bind real Android native Party/Favourite user-confirm callbacks to one current-credential authorised revisioned `PUT` and fresh same-account verified profile, without resetting Kirito after later valid selections.
4. Build/pin one complete signed candidate, fresh read-only nine-split 5595 preflight and **new explicit user consent** before exactly one inherited update and actual six-screen/relaunch acceptance.

No original global 952 vector, registered backend inventory, user data, native saves, signer or current R4.4 build on 5595 changed in R14. Scout/charged draws OFF. No intermediate user download needed.
