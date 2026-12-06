# v0.5a read-only Android owned-profile pilot — built source overlay, WINDOWS build pending

**Date 2026-09-29 SGT.** User provided exact Windows signed v0.4.5 ARM64 SHA256 `B6FF062C7727453B482A2767AB3C49E0EBB8188667AD522C9C569BE2495908D2`, local path `C:\SAOMD-v0.4.5-PhaseBurst-Delta\signed\split-01-aligned-debugSigned-aligned-debugSigned.apk`.

## Source-only ZIP delivered

`/mnt/data/SAOMD-v0.5a-ReadOnly-OwnedProfile-BASE-Source-Overlay.zip`, **13,795 bytes**, SHA256 **`3feee24f849f0fdb16f41319e0fab7c05e6a0dc0fd85e24d3372c124b7ec52ea`**; ZIP CRC, member list and member-bytes comparison all PASS. This is a user downloadable **source overlay, not a signed APK and not an installed update**. It contains five complete files:

1. `android/smali/SaomdStandaloneOwnedProfile.smali` — separate class; read-only synchronous authenticated `GET /v1/owned-profile` reuses already securely Keystore-decrypted in-memory Bearer on existing v0.4 identity background worker, checks existing saved public receipt UUID and Player Code against authenticated profile, version1/build555/scope/complete, safe formation revision, rank1..255/EXP/wallet, complete unique owned catalogue master IDs and distinct backend-owned IDs, level/copies/rarity/name/sprite metadata, all Party slots distinct/slot1 required/selected characters truly in this player's owned map/backend-owned-ID consistent, favourite absent check and owned/null; validates previous v0.4 wallet/owned count matches this snapshot in the read-only pilot. Only prints generic summary counts/no native changes. Dynamic N-character owned model: NO hardcoded Kirito11001; backend currently owns one initial Kirito but user can later swap him out.
2. `tools/build_standalone_v05a_owned_profile.py` — SOURCE build-only guarded builder. Requires exact signed previous v0.4 base **SHA256 `c61b4267f49bb1a0adad3db3b11a8c91ed2a4e3b0baa088158c89d290dbee38b`**, exact signed v0.4.5 ARM64 **SHA256 `b6ff062c7727453b482a2767ab3c49e0ebb8188667ad522c9c569be2495908d2`**, original report lineage, unchanged signer certificate SHA256 `1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`, and pinned Apktool/signer JARs in `C:\SAOMD-Bridge-Build\dependencies`. Decodes a disposable COPY of signed original v0.4 BASE only (4 MB), patch-exposes its proven read-only HTTPS `SaomdStandaloneProfile.getJson` from private to public, appends EXACT call to new verifier after existing successful /me and old /player-state checks, inserts ONE new Smali class; builds DEX and replaces only signed base's `classes.dex`, preserving original Android binary manifest and every other base APK entry. Signs **ONE new base split**; inherits existing v045 ARM64 and the other 7 splits later. Refuses existing output directory, damaged signer/files/source/dex, never accesses device or installs. Prior v045 native script unchanged; this v05a stage has no Scout, Draw, POST/PUT or saved native inventory. Signed NEW BASE hash unknown until actual Windows user build.
3. `tests/test_standalone_v05a_owned_profile.py` — 6 local source/patch/AST-smali structural tests, exact user SHA pins, bans write pathways.
4. `tests/fixtures/v04_SaomdStandaloneProfile.smali` — exact v0.4 original source fixture (10,500 bytes), used only for offline patch shape checks.
5. `docs/STANDALONE_V05A_OWNED_PROFILE_BASE_READONLY.md` — detailed product/safety/build instructions.

**Local verification**: layered ZIP source over previous existing v045 helper in disposable fixture; `python -m pytest -q tests/test_standalone_v05a_owned_profile.py` **6/6 PASS**, Python `py_compile` and builder CLI `--help` PASS; output ZIP 5/5 CRC, exact source member bytes and filename checks PASS. This does **NOT** mean real smali→DEX compile, Windows APK signature or Android runtime have passed. If user's pinned Apktool encounters a compiler/decoded-label mismatch, STOP on the compiler error; don't bypass or install.

## NEXT USER STEP: BUILD ONLY

Download source-only ZIP from current conversation, extract over the existing `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test` (without removing any previous source or signed deltas), then run:

```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"

python -X utf8 -m tools.build_standalone_v05a_owned_profile `
  --bundle "C:\SAOMD-Bridge-Build" `
  --v04 "C:\SAOMD-Standalone-v0.4-Profile-Delta-r2" `
  --v045 "C:\SAOMD-v0.4.5-PhaseBurst-Delta" `
  --output "C:\SAOMD-v0.5a-OwnedProfile-Base-Delta"
```

`--output` must not already exist. Ask user to paste ENTIRE Windows Apktool + signer output / generated report `C:\SAOMD-v0.5a-OwnedProfile-Base-Delta\standalone-v05a-owned-profile.json`. NO device connection or installation during build. A future separate `-PreflightOnly` installer must first verify **new signed BASE SHA/cert and actually installed** old base+v045 ARM64 byte hashes on the existing **127.0.0.1:5595**, nine split paths/versionCode555, then no APK push/install. Only after passing that preflight may a single **base** inherited update be separately authorized. This replaces earlier conservative assumption that both base+ARM64 must be re-signed: as v05a changes only Java DEX, the already installed v045 ARM64 remains an inherited unchanged split; minimizes change surface. Protect old BlueStacks 5575/5585, app Keystore/no-backup receipt/game saves, do not uninstall/clear data/create another emulator. Native DummyDriver 952 is still not owned server inventory, local Kirito ID71/level70 not imported. Old manual TwinSky234 952 inventory/51 draws stays parked, Scout/charged draws disabled.

## Current backend milestone remains valid

Live additive migration `once_only_starter_and_formation_revision` applied; Edge `saomd-api` version16 ACTIVE and byte-match GitHub sources. One-time starter Kirito master11001 **character-level1** initially Party1/favourite only; subsequent Party/Favourite arbitrary backend-owned character choices persist, no forced Kirito. API GET /v1/owned-profile has formation_revision; PUT /v1/party and PUT /v1/favorite authenticated/transactional but new Android v05a does NOT call them. Main registered account still 1 Kirito, rank1, formation_revision1, original v045 Town/Party/Selector visually normal. Canonical `docs/PROJECT_STATE.md` already pins user SHA in commit `56c3eb777db94e0fffb18a74d25b6a07ced92b0a` preceding this handoff.

**Source-overlay ZIP files are currently in the user's conversation attachment only; this GitHub document is the canonical handoff.** Do not claim Android build complete until user provides actual Windows output.
