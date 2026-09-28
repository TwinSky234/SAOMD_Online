# v0.4.1 late-scene native roster trace — same 5595, ONE APK only

User confirmed the installed v0.4 on existing BlueStacks Pie64 `127.0.0.1:5595` now logs all expected markers after backend starter seeding: `installation-credential-reused`, `enrollment-confirmed-existing`, `authenticated-me-ok`, **`server-state-read-only-ok inventoryCount=1`**, and `installation-to-backend-uuid-verified; native-save-unchanged` (2026-09-28 ~22:20 SGT). Town was also explicitly confirmed working. This proves read-only retrieval of only the new main account's starter Kirito, NOT that the game's original DummyDriver all-character roster has been replaced. Old manual TwinSky234 stays separate and untouched.

The previous v0.4 native observer had selected the first factory-returned GameApi and retried its character vector for only 30 seconds; it logged `native-runtime-not-ready reason=no-complete-vector`. Before attempting an owned-only Town/party native patch, we need to distinguish invalid/stale GameApi, different driver, null vector, late roster availability, and multiple GameApi instances. Removing the DummyDriver's 952 generated objects without identifying all references could crash Town.

**New validated source overlay:** `SAOMD-v0.4.1-LateRoster-ARM64-Only-Overlay.zip`, **17,339 bytes**, SHA256 `086b30adbe0b0be456ad683398358053e96661a14ff87f7f46e05066b8136307`. This is a small *SOURCE-only* ZIP delivered to the user in the chat, not a signed APK. Contents:
- `client/standalone_boot_v041.js`: read-only Frida observer; follows up to 12 separate validated DummyDriver GameApi factory results at known build555 offset `0xdce210`, samples bounded memory/range/roster readiness for up to 120 seconds, logs only status transitions and summaries (`native-roster-state-change`, `native-roster-progress`, `native-late-roster-observed`, `native-roster-incomplete`); no pointers, player credentials, address dumps, native writes, server calls or draws.
- `tools/build_standalone_v041_trace.py`: verifies EXACT previously signed v0.4 r2 baseline hashes (base `c61b4267f49bb1a0adad3db3b11a8c91ed2a4e3b0baa088158c89d290dbee38b`, ARM64 `7ed7431b6e90df618ef4c1c12e5d420f7513332a0549a0a1fbd25fd40671d351`), signing identity `1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`, and original game/Gadget hashes. Repackages/signs **ONLY ONE ARM64 APK** by changing `libsaomd_boot.js.so` in a COPY of the verified v0.4 ARM64; base and all original resources are untouched. Requires existing `C:\SAOMD-Bridge-Build\dependencies\signer.jar` but no fresh 2.7GB source pass or Apktool rebuild.
- `tools/Upgrade-Standalone-v041-On5595.ps1`: PowerShell5.1-safe named JSON map preflight, compares BOTH installed v0.4 base and ARM64 byte hashes against local originals, then optionally uses Android `pm install-create -r -t -p` partial inheritance with ONLY `split_config.arm64_v8a`. Eight old splits (the existing v0.4 base plus seven unchanged others) and all app-private data should be inherited. `-PreflightOnly` never pushes/installs. Refuses mismatches, does not uninstall or clear. Android single-split update **not yet device-tested**, so ask for preflight output before installing. No new BlueStacks instance.
- `tests/test_standalone_v041_trace.py`, corrected former v0.3 installer test (`test_standalone_v03_delta.py`) matching previously deployed PS5.1 JSON count hotfix, and detailed local `docs/STANDALONE_V041_LATE_ROSTER_TRACE.md`.

**Offline tests:** 40 Python helper/source/mock-signing tests passed; `node --check` passed; Python compilation, ZIP CRC & archive member integrity passed. This DOES NOT prove a successful actual Windows APK signing/Android execution. **NEXT user action = BUILD ONLY** after extracting the source ZIP into current Bridge-Test helper:

```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
python -X utf8 -m tools.build_standalone_v041_trace `
  --v04 "C:\SAOMD-Standalone-v0.4-Profile-Delta-r2" `
  --bundle "C:\SAOMD-Bridge-Build" `
  --output "C:\SAOMD-v0.4.1-LateRoster-Delta"
```

Stop and inspect user's full one-APK build report before running `Upgrade-Standalone-v041-On5595.ps1 -PreflightOnly`. Only after both windows build and installed baseline checks succeed, separately use same script without switch for ARM64-only partial update. v0.4 Java profile/identity remains unchanged and still logs v0.4; Frida observer logs version v0.4.1. Launch Town, wait two minutes, capture the three tags, do NOT use Scout. More details inside ZIP.

**Restoration contract** (unchanged): New public-code account is main; only backend-owned character starter master 11001 1★ Kirito, rank1, EXP0, party slot1 Kirito; old manual 952 inventory stays parked. `GET /v1/owned-profile` deployed in active `saomd-api` v15 but Android v0.4 currently only calls older `/v1/player-state`. No native-owned-only Town patch, gifting, quests, EXP credit or Scout enabled yet.
