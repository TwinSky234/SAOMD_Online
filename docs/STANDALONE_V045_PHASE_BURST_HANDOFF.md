# v0.4.4 capture result and v0.4.5 phase-spaced native getter observer

**Date:** 2026-09-29 SGT. Same original BlueStacks Android Pie 64 build555, **127.0.0.1:5595**. No new emulator, uninstall, Clear Storage or modifications to old 5575/5585. Main automatically registered public Player Code `SAO-0A3A7E7FB70EE041F5A9` (encrypted credential retained on Android) continues to own **only master11001 Kirito, character level1, player rank1, EXP0, favourite and party slot1 Kirito** on Supabase. Older manual `TwinSky234` account with 952 inventory entries is parked, NEVER migrated or edited.

## User's uploaded v0.4.4 device evidence

User uploaded full `SAOMD-v0.4.4-TownParty-Trace.log` (FileCite ref `turn451file0`, 28 log lines), confirming the v0.4.4 read-only native ARM64 observer **installed and ran** on 5595. Java loader remains v0.4, manifest/health HTTP200, reuses existing encrypted installation identity, enrollment confirmed, authenticated me okay, `server-state-read-only-ok inventoryCount=1`, backend UUID verified, `native-save-unchanged`. At 02:41:11.941 the client had a complete live native DummyDriver vector of **952** generated objects, and at 02:41:15.323 its protected getter confirmed the exact one Kirito master11001 at local DummyDriver owned ID **71**, offline generated level **70** (backend authoritative character level is **1**, never import generated level70 into new account). The `native-reader-trace-started` event was emitted at 02:41:15.330.

**IMPORTANT LIMITATION:** The GLOBAL native master getter hook hit its **20,000 call cap in its first 10-second reporting window** at 02:41:25.338 and immediately detached, `reason:bounded-read-cap`. Recorded 14,850 positive non11001 getter results, 5,150 zero/undecodable values, 0 returned master11001, 25 caller categories; the capped first 24 name slots put **14,818 calls into `additional-callsites`**. This is mainly high-frequency native getter noise BEFORE a complete Town→Party→MemberSelection→Town navigation analysis could be recorded. Zero Kirito calls here **DOES NOT** prove that Party/Town do not use Kirito, and the invalid-return category is not itself proof of native corruption. This trace is insufficient to safely splice, delete or filter 951 objects. The capture reports `noNativeChanges:true`, `serverOwnedRosterApplied:false`, `nativeSaveModified:false`, `scoutEnabled:false`. User has not yet separately confirmed in text whether ALL v0.4.4 Party/Selector screens displayed normally; ask for confirmation with next build result.

## Corrective v0.4.5, source-only ZIP prepared (NOT yet Windows-built or installed)

Active-conversation file `/mnt/data/SAOMD-v0.4.5-Spaced-Town-Party-ARM64-Overlay.zip`, six-file **SOURCE overlay**, 23,594 bytes, SHA256 **`3dd1e2f3584b1c3acb62b8b28a8dda0e89b8fef634f328abeb11acce3a5cb01d`**. Exact member CRC/byte roundtrip PASS.

- `client/standalone_boot_v045.js`: reuses verified native factory `libcocos2dcpp.so+0xdce210` and protected master/level getters `+0xb2c9d0` and `+0xb2d224`. Validates one unique Kirito/local ID by synchronous 3-complete-vector read; NEVER retains a GameApi pointer after onLeave. Instead of a continuous global getter hook, registers **eight independently capped short 650ms bursts**, at **+12,+20,+35,+43,+60,+68,+85,+93 sec relative to live roster confirmation**, phase guidance Town×2, Party×2, MemberSelection×2, TownReturn×2. `Interceptor.attach` happens only during each burst and completely detaches between phases, max **2,500 sampled getter calls per burst** (a saturated early Town burst does NOT cancel later Party bursts), **128 distinct named relative caller RVA sites** (+overflow), top12 per burst; caller RVAs not pointers or credentials; per-phase counts. `native-reader-burst-finished`, `native-reader-trace-finished` events. If no getter calls, explicitly inconclusive about cached pointers; reports phase labels as expectation, correlate Logcat time and actual actions. Bounded 106 sec after native ready, original factory watch max16 further synchronous observations, 120s max startup. No server/native/save/wallet/party writes, no Scout, no charged draws.
- `tools/build_standalone_v045_spaced_reader.py`: validates v0.4→v0.4.1→v0.4.2→v0.4.3→**v0.4.4 actual previously signed ARM64 SHA256 `55a15c29c430395a81535c553a930c30ef0445a4535bfe6b2074fd88887bce03`**, signed base SHA256 `c61b4267f49bb1a0adad3db3b11a8c91ed2a4e3b0baa088158c89d290dbee38b`, pinned cert SHA256 `1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`, unchanged original game library and Gadget. Builds/signs exactly one new ARM64 split, no install, requires new output dir.
- `tools/Upgrade-Standalone-v045-On5595.ps1`: PS5.1-friendly; pinned new/old report SHA/certs and **actually installed** base+v0.4.4 ARM64 byte hashes from `adb pull`, only 5595, nine original package paths/build555, `-PreflightOnly` returns before any APK push/install. No PowerShell casefold SHA-vs-FileInfo variable collisions (distinct `$KnownArm044Sha` and `$OldArm044File`). Only after separately approved preflight can updater attempt single ARM64 inherit-existing replacement.
- `tests/test_standalone_v045_spaced_reader.py`, `tests/test_v045_spaced_reader.test.cjs`, `docs/STANDALONE_V045_PHASE_BURSTS.md` detailed Windows and UI navigation guidance.

**Verified OFFLINE:** 66 Python relevant combined tests PASS; 22 Node native/mock tests PASS (including 9 new phase-spaced behavior, early cap cannot cancel later windows, getter detached between windows, source-only/identity/duplication guards); JS syntax and Python compilation PASS; ZIP 6/6 CRC and byte equality PASS. Two initial Node test EXPECTATION failures were due to indexing emitted phase events while the time-advance test fixture also triggers legitimate intervening zero-call phase events; tests now select explicit phase identities; final 22 tests PASS. **Real Windows v0.4.5 signing, actual signed hash, Android preflight and device navigation remain untested.**

## NEXT USER ACTION — BUILD ONLY

1. Download ZIP from active conversation, extract over `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test` (replace existing files where prompted). Keep `C:\SAOMD-v0.4.4-TownParty-Delta` and older signed lineage intact.
2. Execute ONLY:

```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
python -X utf8 -m tools.build_standalone_v045_spaced_reader `
  --v04 "C:\SAOMD-Standalone-v0.4-Profile-Delta-r2" `
  --v041 "C:\SAOMD-v0.4.1-LateRoster-Delta" `
  --v042 "C:\SAOMD-v0.4.2-Return-Delta" `
  --v043 "C:\SAOMD-v0.4.3-Kirito-Mapping-Delta" `
  --v044 "C:\SAOMD-v0.4.4-TownParty-Delta" `
  --bundle "C:\SAOMD-Bridge-Build" `
  --output "C:\SAOMD-v0.4.5-PhaseBurst-Delta"
```

**STOP after the real Windows build** and request complete output, confirming one signed split, zero signer errors, unchanged cert and real generated v0.4.5 ARM64 hash. Do NOT install yet; v0.4.4 currently remains on 5595. If Windows build passed, separately give `Upgrade-Standalone-v045-On5595.ps1 -PreflightOnly` with v045 bundle, v04 base bundle, v044 previous bundle and pinned ADB. Require actual installed base and v044 ARM64 hash PASS; then separately approve one-split inherited install without preflight.

After future successful install: clear LOGCAT ONLY, launch game. Navigate Town until ~40 sec from launch → Party until ~65 sec → one member selection screen (DON'T save/change party) until ~90 sec → Town until at least ~125 sec. Bursts are relative to native ready (~18s into launch from prior runs); labels are guidance and actual Logcat timestamps must be correlated. Capture tags `SAOMD_AUTOSTART`, `SAOMD_IDENTITY`, `SAOMD_PROFILE` into `SAOMD-v0.4.5-PhaseBurst-Test.log`. Confirm UI screens work. No Scout, no new instance/uninstall/clear-data. v0.5 owned-only native UI NOT YET implemented; this is diagnostic preparation only.
