# R5 R17 — Switch to minimal DummyDriver bootstrap, not six-screen filtering (2026-09-29 SGT)

User's revised direction: "why not convert the master BIN to JSON, make the default just Kirito and add more characters later?" This is a cleaner architecture than perpetually replacing read-only 952-character screen vectors. Treat this as the preferred R5 implementation path and stop accumulating UI entrypoint traces until this simpler source construction has been assessed.

## The crucial TWO different asset roles

- **`character.bin`** is the full genuine original **955-master catalogue** (sprite, rarity, ability board, stat bases/limits). Use its already verified JSON decoder and **KEEP ALL 955 records**. Deleting its other entries would prevent earned Asuna and future Scouts from resolving original master metadata.
- **`infinity_used_ids.bin`** controls the DummyDriver's static sample source. The already-recorded `tools/build_offline_roster.py` and `docs/offline-roster-candidate.json` found **954 character source entries**; two masters are absent from this snapshot, producing **952 actual generated characters**. Original Kirito11001 is generated as local native ID **71** at **Level70** because original DummyDriver deliberately uses rarity maximum plus 20. It is NOT a saved starter account.
- Other `infinity_used_ids` entry types must be preserved; just remove the **953 other type=1 character source entries** and retain the one genuine type=1 Kirito11001. That yields one bootstrap character source while preserving the full master catalogue.
- The original DummyDriver calls `0xC6F510` at original static callsite `0x12BE1F8` with the level value in `W1` (`docs/native-offline-roster.json`). The proper direction is to supply the server-authoritative level through the **original setter**, not to store a Level field in master JSON and expect the Android binary to read JSON, and never to raw-write the protected `char+0x70` getter representation.

## New concrete source-only implementation

`tools/r5_slim_dummy_roster.py` (first commit **78f2acc2**) has two independent pure operations:

1. `slim_dummy_seed(original_infinity_rows,original_character_rows)`: outputs a decoded JSON **candidate** with exactly one type=1 character, Kirito11001. It preserves original non-character entries; leaves the full 955-character master catalogue untouched; records 70 as the *unpatched* original offline Level and names the original native Level setter + required server Level override. It does NOT claim that a generated JSON file is automatically used by original Android code.
2. `plan_backend_owned_native_roster(profile,original_character_rows)`: on a structurally complete v0.5a-authenticated `registered-owned-profile` input, produces EXACTLY N desired native `UserCharacter` models from backend inventory, unique master/backend IDs, source rarity, authentic Level, Party and Favourite. The user's starter Kirito stays owned; an earned Asuna is **appended** and may become Party1/Favourite without resetting it to Kirito. The `original 952` are never automatically imported. Missing original masters/invalid account/Party/revision/rarity fail closed. Original v0.5a same-account credential check remains external and mandatory.

The CLI additionally checks hashes of the exact existing original `character.bin`, `infinity_used_ids.bin` and both decoded JSON snapshots/manifest; expects the genuine 955-master/954-source shape before writing `decoded/r5_slim_dummy_bootstrap_source.json`. Source-only synthetic tests added `tests/test_r5_slim_dummy_roster.py` commit **e142a093**; CI exact original-source invocation added in `.github/workflows/backend-tests.yml` commit **39884266**. Do not claim real-game success until the actual CI run and later native test.

## The much smaller real Android integration task now

A. Convert this slim candidate **back to an original-schema FlatBuffer** `infinity_used_ids.bin` (round-trip the repo's existing decoder and pin its hash); do NOT modify `character.bin`. Confirm the original game actually consumes the substituted asset, rather than silently falling back to a compiled or cached copy. Any eventual on-device update requires the user's separately authorized guarded install/asset action.

B. At DummyDriver original character construction supply starter Kirito native Level1 using the original level setter (proper protected representation), then after original v0.5a verified backend profile has loaded, build/sync N original native `UserCharacter` objects by the original factory/hydration/registration route. Existing researched Scout-to-`UserCharacter` hydrator `0xC70DD4` in `tools/trace_character_hydration.py` is a starting point, not yet proven as a stand-alone safe append call. Preserve the original character master namespace, actual backend owned IDs, Party/Favourite, and ongoing progress; DON'T append extra DummyDriver objects.

C. Decouple the Scout availability catalogue/pool from **owned native characters**: the original full master catalogue remains present, but Scout stays OFF during this first roster rebuild. Preserve `scout-live-journal.sqlite` and don't restart old automatic 952-owner merge into a fresh registered account. This proposal doesn't delete any historically imported legacy backend records.

D. Validate the one-Kirito Level1 new account, then earn/append Asuna, change Party/Favourite, preserve after relaunch. If the one-Kirito construction genuinely solves all six character-facing screens at their shared source, no need to hook each screen separately. Only investigate a residual screen if it demonstrably bypasses that source.

Current installed `127.0.0.1:5595` v0.5a BASE + R4.4 ARM64 nine splits remain UNCHANGED. This commit creates JSON planning and tests only; **no FlatBuffer has yet been repacked, no native constructor patched, no Android/ADB/backend/saves touched, no APK signed/installed, and no Scout/charged draw enabled**. `readyForUserApkInstall:false`.
