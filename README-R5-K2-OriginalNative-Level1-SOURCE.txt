SAOMD R5 K2 — ORIGINAL protected native Kirito Level1 (SOURCE ONLY)
29 September 2026 SGT

K1 has ALREADY PASSED on your actual 5595: Town, Party, Member Selection
("Characters 1"), original Kirito native local ID1, and quest playability.
DO NOT uninstall/reinstall K1 or change saves. K1 currently is genuine LV70.

K2 retains K1 bootstrap byte-for-byte and embeds the pre-existing v0.5a
same-thread verified /v1/owned-profile bridge. ONLY if original successful
current profile verifies ONE original rarity1 Kirito11001, Level1, Party Slot1
Kirito: the native ORIGINAL protected Level setter 0xC6F510 is used. Original
writer 0xB383D8 and stat recalculation 0xC6F044/0xC6F1C0 remain native.
If verification arrives too late at first creation, K2 leaves the working
native LV70 untouched, then attempts verified original-protected LV1 on next
ORIGINAL 0x11AC684 Member Selection use. If no verified profile or account
already progressed to Level2+/earned other characters, K2 does not reset it.
Scout, charged draws and backend writing stay disabled. Future dynamic Asuna
earned-character support is NOT bundled in K2.

THIS ZIP IS SOURCE ONLY. It does not include APK/native ELF/signing keys.

Install source files over your EXISTING Windows project:
  $ErrorActionPreference = 'Stop'
  $project = "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
  $zip = "$env:USERPROFILE\Downloads\SAOMD-R5-K2-OriginalNative-Level1-SOURCE.zip"
  Expand-Archive -LiteralPath $zip -DestinationPath $project -Force
  Set-Location -LiteralPath $project

K2 validation before any build:
  node --check .\client\r5_k2_native_starter_level_source.js
  node --test .\tests\test_r5_k2_verified_starter_gate.test.mjs .\tests\test_r5_k2_native_level_mock.test.cjs
  if ($LASTEXITCODE -ne 0) { throw 'K2 native/source tests failed. STOP.' }
  python -X utf8 -m pytest .\tests\test_build_r5_k2_level1_pilot.py -q
  if ($LASTEXITCODE -ne 0) { throw 'K2 signing source guard tests failed. STOP.' }

Read-only review of the exact ACTUALLY INSTALLED K1 predecessor:
  $base = "C:\SAOMD-v0.5a-OwnedProfile-Base-Delta-r3\signed\split-00-aligned-debugSigned-aligned-debugSigned.apk"
  $k1 = "C:\SAOMD-R5K1-KiritoOnly-ARM64-Test-R2\signed\split-01-aligned-debugSigned-aligned-debugSigned.apk"
  python -X utf8 -m tools.build_r5_k2_level1_pilot `
    --v05a-base $base `
    --installed-k1-arm64 $k1 `
    --bundle "C:\SAOMD-Bridge-Build" `
    --review-only
  if ($LASTEXITCODE -ne 0) { throw 'K2 K1-predecessor review failed. STOP.' }

OPTIONAL: only after the review passes, ONE NEW signed K2 ARM64 BUILD, NO INSTALL:
  python -X utf8 -m tools.build_r5_k2_level1_pilot `
    --v05a-base $base `
    --installed-k1-arm64 $k1 `
    --bundle "C:\SAOMD-Bridge-Build" `
    --output "C:\SAOMD-R5K2-GenuineKiritoLevel1-ARM64-Test" `
    --build-only
  if ($LASTEXITCODE -ne 0) { throw 'K2 build failed. STOP.' }
  Get-Content "C:\SAOMD-R5K2-GenuineKiritoLevel1-ARM64-Test\r5-k2-protected-kirito-level1-build-report.json"

Send COMPLETE output of the K2 signed build/report. DO NOT INSTALL K2 YET.
New signed candidate SHA must first be reviewed; separate fresh actual 5595
nine-split hash preflight and NEW explicit approval are required for ONE
inherited ARM64 update. No uninstall, pm clear, auto retry/rollback or Scout.

When separately authorised and installed later, the actual acceptance will
still require K1's "Characters 1", K2 genuine native protected readback=1
after original v0.5a owned verification, real Party/Detail LV1, and a quest
playability test. No claim of successful Android K2 Level1 is made by this ZIP.

Detailed provenance and guardrails:
  docs/R5_R20_K2_ORIGINAL_NATIVE_LEVEL1_AUTH_SOURCE.md
