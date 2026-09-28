# SAOMD v0.3 — 5595 in-place, two-APK upgrade path

**User storage constraint:** Do not ask for another BlueStacks instance. The only acceptable target for all subsequent standalone updates is existing `127.0.0.1:5595`, currently running the verified v0.2 game. Preserve the working 5575 PC bridge and 5585 v0.1 too.

The earlier `tools/Install-Standalone-v03.ps1` in `SAOMD-Standalone-v0.3-Autoboot-APK-Build-Overlay.zip` was designed for a FRESH instance and **must not be used on 5595**. Likewise, do not run the full nine-APK v0.3 builder merely to test these two changed APKs; it unnecessarily stages and signs all three gigabyte-sized asset packs.

## Prepared new space-saving delta overlay

Conversation file: `SAOMD-v0.3-On5595-Space-Saving-Delta-Patch.zip`; verified SHA-256 `bcd8ccff8535acfda385aa66d95017b3789147a8c87c4b21a10a96953d16d7ed`, size **12,251 bytes**, four source files:

- `tools/build_standalone_v03_delta.py` uses the exact prior corrected v0.2 and v0.3 source helpers to rebuild just the base APK and ARM64 Gadget split from the locally integrity-verified diagnostic set. Reads and hashes the original nine but never copies/signs the seven unchanged gigabyte-sized/other splits. Signs exactly two APKs with the pinned signer, checks their APK v1 certificate against the user's observed installed v0.2 fingerprint `1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`, and deletes its temporary unsigned stage. Aborts on any mismatch; report `standalone-v03-delta.json`.
- `tools/Upgrade-Standalone-v03-On5595.ps1` hard-codes the target `127.0.0.1:5595`; verifies the delta/baseline JSONs, SHA-256 of all four involved signed APKs, certificate fingerprints via JDK `keytool`, installed build 555 and nine-package paths. Pulls only installed base and ARM64 APKs to temporary Windows folder to SHA-check against `C:\SAOMD-Standalone-Boot-v0.2-r2\signed\`, then removes those temporary verification copies. Updates via Android Pie `pm install-create -r -t -p com.bandainamcoent.saomdeu -S <two-file-size>` and writes only new `base` and ARM64 splits. Android's inherit-existing session retains other seven installed splits and app-private data. On failure abandon session, do not uninstall or clear. Two pushed temporary APKs cleaned up after session.
- `tests/test_standalone_v03_delta.py`, `docs/STANDALONE_V03_ON_5595.md` are regression tests and detailed instructions.

**Local test tree:** merged v0.2 with binary-manifest fix, v0.3 earlier overlay, and new delta overlay. `python -m pytest -q tests/test_standalone_boot.py tests/test_standalone_v02.py tests/test_standalone_v03.py tests/test_standalone_v03_delta.py` -> **24 passed**. Python compilation and four-file ZIP CRC/byte equality checked. Tests mock Apktool/signing; this does not prove the Android partial update will work on the user's emulator. Android Pie's PackageInstaller documents `MODE_INHERIT_EXISTING` and its `pm install-create -p` shell option. If the actual certificate or APK hashes differ, the updater intentionally refuses to modify 5595.

## First action: build ONLY two changed APKs, no installation yet

Extract previous v0.3 *source* overlay (if not yet extracted), then this new delta overlay, both into the existing helper:
`C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test`.

```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
python -X utf8 -m tools.build_standalone_v03_delta `
  --bundle "C:\SAOMD-Bridge-Build" `
  --v02 "C:\SAOMD-Standalone-Boot-v0.2-r2" `
  --output "C:\SAOMD-Standalone-v0.3-Delta"
```

Read `standalone-v03-delta.json` and require exactly two signed APKs, matching cert SHA256 and `scout_enabled=false`/`charged_draws_enabled=false`. Ask the user to paste the first actual Windows output **before** invoking installer. Actual delta build should be roughly 50MB of signed APKs, with some temporary scratch and input hashing, instead of copying/signing 2.7GB again.

After the build report is inspected and successful, the guarded upgrade command (do not run preemptively) is:

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\Upgrade-Standalone-v03-On5595.ps1 `
  -Bundle "C:\SAOMD-Standalone-v0.3-Delta" `
  -V02Bundle "C:\SAOMD-Standalone-Boot-v0.2-r2" `
  -Adb "C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe"
```

The v0.2 on 5595 is a regression baseline until the user explicitly proceeds to this inplace update. This procedure is intended to preserve v0.2 private app data on signature-compatible replacement; do not imply full zero risk or modify the user's primary 5575. In case Android refuses partial APK inheritance or storage is insufficient, stop and ask for the exact error; never suggest uninstall/clear storage.

Subsequent diagnostics: clear logcat, launch normally on same 5595, verify Town, `SAOMD_AUTOSTART` and `SAOMD_IDENTITY` logs. Server new-registration feature is still OFF by default: enrollment HTTP 503 may be expected while local encrypted installation ID creation/reuse and public manifest HTTP 200 can be checked. No charged Scout draws or download bar yet.
