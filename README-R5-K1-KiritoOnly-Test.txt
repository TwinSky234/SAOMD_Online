# SAOMD R5 K1 — one-Kirito original DummyDriver TEST SOURCE

This overlay is **not an APK, not installed and not the complete R5 restoration**. Extract the six source/document files over your **existing** `SAOMD-BlueStacks-Bridge-Test` helper folder (which already contains the pinned original v0.5a/R4.4 build helpers).

## What K1 does

At the original DummyDriver master-lookup call site ONLY, lets real one-star Kirito master **11001** through, returns NULL for the 953 other original offline sample lookups and lets the original game's existing skip branch run. The 955-entry `character.bin` remains intact. This is a deliberately **temporary boot-time native roster** test to see whether the game's Town/Party/Member Selection use a common roster. Kirito will initially still read **Level70**. Scout and charged draws remain OFF; no live backend write.

## Review & mock tests (no APK installation)

```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
node --check .\client\r5_kirito_only_dummy_bootstrap_pilot.js
node --test .\tests\test_r5_kirito_only_dummy_bootstrap_pilot.test.cjs
python -X utf8 -m pytest .\tests\test_build_r5_kirito_only_pilot.py -q
python -X utf8 -m tools.build_r5_kirito_only_pilot `
  --v05a-base "C:\SAOMD-v0.5a-OwnedProfile-Base-Delta-r3\signed\split-00-aligned-debugSigned-aligned-debugSigned.apk" `
  --r44-arm64 "C:\SAOMD-v0.5b-R44-Receiver-Observer-ARM64-Delta\signed\split-01-aligned-debugSigned-aligned-debugSigned.apk" `
  --bundle "C:\SAOMD-Bridge-Build" `
  --review-only
```

Review requires exact pinned signed BASE/R4.4 hashes, original game code, prior R4.4 agent and signing identity. A mismatch stops; do not replace the tested package with another APK.

## SIGNED BUILD ONLY (optional after review PASS; still **NO INSTALL**)

```powershell
python -X utf8 -m tools.build_r5_kirito_only_pilot `
  --v05a-base "C:\SAOMD-v0.5a-OwnedProfile-Base-Delta-r3\signed\split-00-aligned-debugSigned-aligned-debugSigned.apk" `
  --r44-arm64 "C:\SAOMD-v0.5b-R44-Receiver-Observer-ARM64-Delta\signed\split-01-aligned-debugSigned-aligned-debugSigned.apk" `
  --bundle "C:\SAOMD-Bridge-Build" `
  --output "C:\SAOMD-R5K1-KiritoOnly-ARM64-Test" `
  --build-only
```

Outputs a single signed candidate under a NEW directory and `r5-k1-kirito-only-build-report.json` containing the exact candidate SHA256. Share the COMPLETE report before any real-device action. This builder contains **no ADB or install function**.

**Do not run any install command yet.** The next step requires the actually installed `127.0.0.1:5595` nine-split read-only hash preflight and your distinct, specific approval of that exact K1 candidate. The game itself may persist changes after startup, so use a disposable test instance if practical.

## Later *authorised* screen check

Full new app-process launch. Capture only `SAOMD_R5K1` Logcat and screenshots: Town → Party → Member Selection → Character Detail. Genuine expected one-Kirito source report:
`attempts=954,starter=1,skipped=953,forcedNull=951,alreadyMissing=2,exactOriginalSourceShape=true`.
Shared global roster getter should then show `globalNativeCount=1,firstLocalId=1`. This **does not, by itself, prove** that Party visually uses it; the game screenshots answer that.

If no loader event appears, the embedded agent attached too late; do not claim a Kirito-only outcome.

Source rationale: `docs/R5_R18_KIRITO_ONLY_NATIVE_BOOT_TEST.md` in the GitHub branch.
