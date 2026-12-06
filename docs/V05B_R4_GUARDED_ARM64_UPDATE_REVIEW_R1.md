# v0.5b R4: guarded one-ARM64 inherited update source (R1)

29 September 2026 SGT. This document follows the **ACTUAL completed Windows R3 device preflight PASS**. Installed target `127.0.0.1:5595`: nine splits, package `com.bandainamcoent.saomdeu`, versionCode555, BASE v0.5a SHA256 `9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b`, inherited ARM64 v0.4.5 SHA256 `b6ff062c7727453b482a2767ab3c49e0ebb8188667ad522c9c569be2495908d2`. The separately built but **NOT YET INSTALLED** new v0.5b R4 signed ARM64 `C:\SAOMD-v0.5b-R4-Scene-Observer-ARM64-Delta\signed\split-01-aligned-debugSigned-aligned-debugSigned.apk` SHA256 `ac06c532f70a1e8964dc1e0a86d41983b69ccebd4498a9dc53896d56abfe8487` has matching signer SHA256 `1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`. User supplied full proof of R3 preflight, but this is **NOT permission to install**.

Created user source-only ZIP `SAOMD-v0.5b-R4-5595-Guarded-ARM64-Review-R1.zip` (7,743 bytes; SHA256 `958fc87bbfd9bf306b992f47c3a829ce6b0fb32fa8d20cb8de9f302b00240167`):
- `tools/Install-SAOMD-v05b-R4-ARM64-Guarded.ps1` (SHA256 `2f5aa8b9182fb73f89885a9a6f9ba466791605276aa7fa61db9d0277fa70f94a`). This is a **new** dedicated ARM64-only script, NOT the historical v05a BASE installer. Mutually exclusive explicit `-ReviewOnly` and `-Apply` with read-only mode the default param set but switch still required. Pins by SHA the EXACT R3 preflight `Test-SAOMD-v05b-R4-PreflightOnly.ps1`, digest `ae3fb40f3711a342a09cdcf23d029c6912e38796b34a1d1b9cb6c0ffb8155b22`. `-ReviewOnly` verifies new local ARM64 and cert, invokes fresh R3 actual-device preflight and exits **before** any installation. `-Apply`, not yet authorized or recommended, requires exact interactive phrase `INSTALL SAOMD V05B R4 ARM64 ON 5595`, repeats same pinned actual-device preflight immediately before any install, validates signed new APK again, checks selected package/version/nine split names, calls exactly ONE `adb -s 127.0.0.1:5595 install-multiple -r -p com.bandainamcoent.saomdeu <ONLY_NEW_SIGNED_SPLIT01>`; inherits v05a BASE + seven other splits. On success reads nine split paths, version555, read-only pulls installed BASE and ARM64 and byte/cert compares unchanged BASE vs newly installed R4 ARM64. No automatic retries/rollbacks, uninstall/clear/push/ADB connect/game data/backend/Scout access. If ambiguous install result user must supply complete output and never rerun automatically.
- `tests/test_v05b_r4_guarded_installer_source.py`: **9/9 STATIC source-safety tests PASS** in a CLEAN empty ZIP extraction (one installer line, exact confirmation, hash and cert pin, read-only exit before install, no case-insensitive R4 report collision, selected 5595, nine split structure, post-pull). **No native Windows PS5.1/ADB runtime was available** in packaging container, so USER'S new actual Windows `-ReviewOnly` is PENDING.
- `README-v05b-R4-GUARDED-REVIEW-R1.txt`: only safe command to run now.

ZIP CRC and 3 member byte-for-byte roundtrip PASS. Keep original proven R3 preflight source present in existing project; ZIP intentionally does not include it or overwrite it.

**NEXT USER ACTION (READ-ONLY REVIEW, NOT INSTALL):**
Extract ZIP over `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test`. Then:
```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
python -X utf8 -m unittest discover -s tests -p "test_v05b_r4_guarded_installer_source.py" -v
if ($LASTEXITCODE -ne 0) { throw "Guarded installer source test failed. STOP." }
powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\Install-SAOMD-v05b-R4-ARM64-Guarded.ps1 `
  -V05a "C:\SAOMD-v0.5a-OwnedProfile-Base-Delta-r3" `
  -V045 "C:\SAOMD-v0.4.5-PhaseBurst-Delta" `
  -R4 "C:\SAOMD-v0.5b-R4-Scene-Observer-ARM64-Delta" `
  -ReviewOnly
```
Expect renewed full prior R3 preflight seven PASS messages and final `PASS: R4 GUARDED REVIEW ONLY. Fresh actual device baseline confirmed. ZERO APK installation commands run.` STOP and send user output. **Do not supply -Apply command at this stage**. After actual review passes, request explicit user's authorization if they wish to change installed ARM64. No installed APK or Supabase action has occurred in this checkpoint.
