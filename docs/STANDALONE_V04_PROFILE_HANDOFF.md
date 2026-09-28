# v0.4 read-only profile handshake — two-APK delta on 5595

Date: 2026-09-28 SGT. Deliverable is the conversation download `SAOMD-v0.4-ReadOnly-Profile-On5595-Overlay.zip` (**19,219 bytes**, SHA-256 **d86bc1f0a55e323ba56ea41a2d2ef15f65e9220edbbd0db0f4d6c5f46bc5c386**). Extract its six new files over the already corrected v0.2/v0.3 sources in the existing Bridge-Test folder. This is SOURCE, not a signed APK. Do not make another BlueStacks instance.

Files: `tools/build_standalone_v04_delta.py`, `tools/Upgrade-Standalone-v04-On5595.ps1`, `android/smali/SaomdStandaloneProfile.smali`, `client/standalone_boot_v04.js`, `tests/test_standalone_v04_delta.py` and `docs/STANDALONE_V04_PROFILE_PILOT.md`. Full instructions are in the latter ZIP document.

**Account distinction:** New v0.3 auto-registration is linked by a Keystore-encrypted bearer to the newly created Supabase account, which last showed 0 backend diamonds, 0 owned rows and 0 draws. Older manual personal backend `TwinSky234` separately showed 200 diamonds, 952 inventory rows and 51 draws. The game DummyDriver independently generates an offline roster, often 952 visible runtime entries; that is not proof of a user's recovered historical save. No transfer or overwrite is permitted before explicit owner/account reconciliation.

v0.4 builder reuses the original hash-verified diagnostic files and v0.3 corrected source helpers, patches copied v0.3 smali, adds `SaomdStandaloneProfile` and an autonomous bounded read-only native observer, splices only `classes.dex` into copied base, signs ONLY base and ARM64. Seven previously installed asset/config splits are inherited by Pie64. It verifies installed-v0.3 exact signed SHA256 (base `1207a30ce8259ba52ac17ca82f70cea935693c63bf2555bd355e17457b5c67fd`; ARM64 `c54d9d13658110c70f2d9ee333e461cd76d1e6c2d0f9f4ef058ea32f09e4438f`) and the unchanged Android signing certificate `1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`.

The new Java helper runs on the existing background identity worker, AFTER its enrollment verification, using the same private credential for **GET /v1/me** and **GET /v1/player-state**. It compares the response player UUID with the locally saved public identity receipt and validates complete snapshot scope. It logs safe status and server inventory count under `SAOMD_PROFILE`, but never logs the bearer or writes to native GameApi, original saved state, wallet or server inventory. The native Gadget script hooks the previously verified build-555 GameApi factory `0xdce210`, checks DummyDriver vtable `0x2203158`, and makes at most 30 bounded, read-only attempts to count generated runtime character objects and inspect displayed local diamonds. Its marker describes `DummyDriver-generated-offline-roster`, NEVER a certified persisted account. No draw endpoints called.

**Offline checks:** `python -m pytest -q tests/test_standalone_boot.py tests/test_standalone_v02.py tests/test_standalone_v03.py tests/test_standalone_v04_delta.py` -> **27 passed** (includes mocked Apktool/signer full delta pipeline, not a real APK assembly). Node JS syntax and Python compile passed; Smali label checks passed; ZIP CRC and member byte round-trip passed. Actual smali compilation/signing on Windows and Android in-place operation remain unverified until the user's build; do not assert v0.4 runs yet.

FIRST user action, BUILD ONLY:

```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
python -X utf8 -m tools.build_standalone_v04_delta `
  --bundle "C:\SAOMD-Bridge-Build" `
  --v03 "C:\SAOMD-Standalone-v0.3-Delta" `
  --output "C:\SAOMD-Standalone-v0.4-Profile-Delta"
```

Ask for full build output, then guarded preflight only (do NOT install blindly):

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\Upgrade-Standalone-v04-On5595.ps1 `
 -Bundle "C:\SAOMD-Standalone-v0.4-Profile-Delta" `
 -V03Bundle "C:\SAOMD-Standalone-v0.3-Delta" `
 -Adb "C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe" `
 -PreflightOnly
```

On passing preflight, repeat without `-PreflightOnly` to request the Android `-r -t -p` two-split inherit-existing update on **127.0.0.1:5595 only**; no uninstall/Clear Storage or extra emulator. After game launch capture `SAOMD_AUTOSTART`, `SAOMD_IDENTITY`, `SAOMD_PROFILE`. Expected server side for NEW account: authenticated-me-ok; server-state-read-only-ok inventoryCount=0; UUID match; original Town remains intact. Native observer's count could report around 952 default roster or a read-not-ready marker, but is NOT a true local-save import. The user still needs to choose whether/how to reconcile the old manual account's inventory/draws with the new player code before enabling Scout.

**Future**: verify native original local profile fields and true saved records; choose migration policy for two accounts; implement explicit dry-run reconciliation with separate server account records and ID mapping; only after completed/replayed state verification, add read-only Scout banner gallery, original artwork delivery, and durable charged draw journal. No production wallet update or Scout charge in v0.4.


## Apktool smali catch-all hotfix after first Windows build attempt

User confirmed v0.3 third launch on 5595: `installation-credential-reused`, `enrollment-confirmed-existing`, `health-http-200`, and `manifest-http-200`. Initial v0.4 command did not finish: Apktool 3.0.3 failed while writing `SaomdStandaloneProfile.getJson()` DEX code_item with `TryListBuilder$InvalidTryException: Multiple overlapping catch all handlers with different handlers`. In the initial overlay, an inner `:stream_start .. :stream_end` catch-all overlapped the outer `:http_start .. :http_end` catch-all with different handlers. Apktool quit before signing or installing; currently installed v0.3 on 5595 remains unchanged.

**Hotfix deliverable:** `SAOMD-v0.4-Apktool-GetJson-Catchall-Hotfix.zip`, verified **5,165 bytes**, SHA256 `cd3e10d7a36dbc82a5132cd7be23ac93fec85f3c1c54819d8e482d8198e9e19c`. Contains `android/smali/SaomdStandaloneProfile.smali` (replacement), `tests/test_v04_getjson_catchall_hotfix.py` (new), and `docs/V04_APKTOOL_HOTFIX.md`. Profile helper now uses precisely **one** `getJson()` catch-all region, initializes the stream reference to null before network start, and closes the response via `closeQuietly(InputStream)` after success or in the exception handler, before disconnecting HTTPS. No auth URL/permission/save or gameplay logic changed. New regression tests explicitly forbid overlapping/nested catch-all regions. Offline suite with correction: **30 passed**; Python compile, Node check and ZIP round-trip verified. Actual Windows APK rebuild remains unverified.

**Next user action:** extract this ZIP over the existing Bridge-Test helper and replace the one smali source; the new output folder must differ from the previous partially created v0.4 output:

```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
python -X utf8 -m tools.build_standalone_v04_delta `
  --bundle "C:\SAOMD-Bridge-Build" `
  --v03 "C:\SAOMD-Standalone-v0.3-Delta" `
  --output "C:\SAOMD-Standalone-v0.4-Profile-Delta-r2"
```

Wait for full successful two-APK signing report, then run guarded v0.3->v0.4 upgrade `-PreflightOnly` with **new** `-Bundle "C:\SAOMD-Standalone-v0.4-Profile-Delta-r2"`, `-V03Bundle "C:\SAOMD-Standalone-v0.3-Delta"`, and pinned ADB on 5595. Inspect before installing. Never use a new emulator, uninstall, or clear storage. Do not claim actual smali compilation succeeded until new Windows log confirms it.
