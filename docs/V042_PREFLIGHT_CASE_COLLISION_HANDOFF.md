# v0.4.2 PowerShell case-insensitive digest-variable hotfix (2026-09-28 ~23:06 SGT)

After a successful **ONE ARM64 APK** Windows sign (0 errors, v0.4.2 signed ARM64 SHA256 `4be39ed2336e4d6781169eaa04d3f895bb382ba4b0218d9710af090217831cd0`), user ran `tools/Upgrade-Standalone-v042-On5595.ps1 -PreflightOnly`. It aborted at line 84, `Pinned v0.4/v0.4.1 lineage differs. No update attempted.`, BEFORE any ADB use / package mutation. Installed 5595 remains v0.4.1.

Root cause in original updater: Windows PowerShell variables are CASE-INSENSITIVE. Original pinned hash constants `$Arm04` and `$Arm041` declared near line 20 are silently overwritten by `$arm04` and `$arm041` FileInfo assignments from `SplitByNumber` near lines 58–59. The code at line 80 compares hex SHA256 strings to the accidentally overwritten FileInfo objects, thus fails deterministically. Local report/file SHA256 check calls *prior* to this assertion succeeded, but final installed-device bytes had not yet been tested.

Created source-only corrective ZIP `SAOMD-v0.4.2-Preflight-CaseCollision-Hotfix.zip` (8,608 bytes, SHA256 `84916bf7bfaf55a24586f4b85ecbccf75210c52a238933f369689de4002eec92`). ZIP members: `tools/Upgrade-Standalone-v042-On5595.ps1`, updated `tests/test_standalone_v042_return_probe.py`, `docs/V042_PREFLIGHT_POWERSHELL_CASE_HOTFIX.md`. Replaces only two constants with uniquely named `$KnownArm04Sha` and `$KnownArm041Sha`, changes three comparisons against these fixed constants, retains all existing pinned SHA256 literals, Android commands, no-change-before-preflight behavior and signer verification. Case-folded variable-name collision regression added, plus update to earlier pinned-name static assertion. Local **21 targeted Python tests passed** covering v0.4, v0.4.1, v0.4.2 helper/mock tests; node syntax and Python compile, ZIP CRC/byte roundtrip passed. NO real Windows execution after hotfix yet, so request actual -PreflightOnly output.

User should extract hotfix ZIP over **existing** `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test`, replacing updater and existing test; do **NOT** rerun signed APK builder, delete bundles, install, uninstall or Clear Storage. Keep `C:\SAOMD-v0.4.2-Return-Delta` intact. Then:

```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
powershell -ExecutionPolicy Bypass -File .\tools\Upgrade-Standalone-v042-On5595.ps1 `
  -Bundle "C:\SAOMD-v0.4.2-Return-Delta" `
  -V04Bundle "C:\SAOMD-Standalone-v0.4-Profile-Delta-r2" `
  -V041Bundle "C:\SAOMD-v0.4.1-LateRoster-Delta" `
  -Adb "C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe" `
  -PreflightOnly
```

Successful output should first print local hashes/signatures PASS, connect ADB, pull installed base+ARM64, print installed v0.4+v0.4.1 byte hashes PASS, then `PASS: v0.4.2 one-split preflight; no APK pushed, no install session, no app data changed.`. Stop and share the complete result **BEFORE removing -PreflightOnly**. Do not bypass the guard if any further mismatch appears.
