# v0.4.3 standalone — synchronous native master-ID map source overlay

**Device state entering this stage (2026-09-28):** Same original BlueStacks Android Pie64 at `127.0.0.1:5595` successfully installed v0.4.2 ARM64-only diagnostic; user confirmed Town visually normal. Uploaded `SAOMD-v0.4.2-Return-Test.log` (32? source ref `turn399file0`, 24 file lines) proves original GameApi live DummyDriver char vector becomes **952** objects ~12sec after app startup (16 early uninitialized samples, complete sample17, 3 consecutive complete samples), v0.4 Java identity reuses same installation account, authenticates and retrieves **server inventoryCount=1**; no local/save/server writes or Scout. Main public code `SAO-0A3A7E7FB70EE041F5A9` owns only master11001 Kirito, server character level1, player rank1, rank_exp0, first party/favourite Kirito. Separate manual `TwinSky234` backend with 952 records remains parked and NEVER migrated.

Existing static evidence `docs/offline-roster-candidate.json` predicts master11001 in the generated DummyDriver roster with **local offline owned ID71 and generated level70**, but this has NOT yet been verified on 5595. The registered backend's `inventory.native_id` is an unrelated separate ID namespace. Before changing Town and party, validate live master-ID getter rather than assuming 71 or copying level70 into rank1 fresh user. Existing `client/native_player_state.js` documents protected read-only native getters: `readMaster(character+0x18)` at build555 `libcocos2dcpp.so+0xb2c9d0` and `readLevel(character+0x70)` at `+0xb2d224`, offline ID at `character+0x10`.

**New source overlay ready:** `SAOMD-v0.4.3-Kirito-Live-ID-ARM64-Only-Overlay.zip`, **19,203 bytes**, SHA256 **`203edbe658949c572764aebeee1b20d93e886f5dbd21233cc12a6a2bfc4a1cb3`**. Six files:
1. `client/standalone_boot_v043.js`: onLeave-only bounded native GameApi observer; uses 3 confirmed complete vector returns then one synchronous scan of at most 1024 generated objects, verifies distinct local owned IDs/masters and checks number of master11001. For unique match, reports `native-kirito-master-confirmed` with ACTUAL generated local ID and dummy level, separately labels expected backend starter level1, counts and `backendInventoryApplied:false`. If any failure, emits category `native-kirito-mapping-incomplete`, fails closed; no backend/server/native/save writes, no credentials, no Scout. Does not hold native pointer after onLeave; maximum 120sec / 320 samples.
2. `tools/build_standalone_v043_kirito_probe.py`: new-only output folder, strictly pins v0.4 two-split report and signed base (SHA256 `c61b4267f49bb1a0adad3db3b11a8c91ed2a4e3b0baa088158c89d290dbee38b`), v0.4.1 ARM64 lineage, and latest signed v0.4.2 ARM64 **SHA256 `4be39ed2336e4d6781169eaa04d3f895bb382ba4b0218d9710af090217831cd0`**, same signing cert `1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`; copies only v0.4.2 ARM64, changes script, preserves original game/Gadget/AXML/config and signs ONLY ONE ARM64. No installation.
3. `tools/Upgrade-Standalone-v043-On5595.ps1`: PS5.1-friendly guard using DISTINCT, case-insensitive-safe `Known*Sha` and `*File` names, checks v0.4/v0.4.2/v0.4.3 reports + local APK byte SHA/cert, connects ONLY 5595, checks nine package paths and build555, pulls actually installed base+ARM64 and byte-compares to pinned v0.4 base/v0.4.2 ARM64; `-PreflightOnly` exits without writes. If separately approved, one split inherited install with seven others + base retained, no uninstall/clear.
4. `tests/test_standalone_v043_kirito_probe.py`
5. `tests/test_v043_kirito_live.test.cjs`
6. `docs/STANDALONE_V043_KIRITO_MAPPING.md` detailed four-step Windows instructions and interpretation.

**Offline verification:** 55 Python helper/source/mock-signing tests passed (v0.2 through v0.4.3 included), 5 Node tests passed (including actual mock protected getter behavior with transient onLeave-only references, uninitialized-vector and duplicate-master guards); `node --check` & Python compile passed. ZIP CRC/byte-for-byte roundtrip of six members passed. **Actual Windows v0.4.3 APK signing and Android native getter execution NOT YET VERIFIED.** No v0.4.3 installation was performed or requested in this stage.

**NEXT USER STEP: extract ZIP over existing `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test` helper. Build ONLY:**

```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
python -X utf8 -m tools.build_standalone_v043_kirito_probe `
  --v04 "C:\SAOMD-Standalone-v0.4-Profile-Delta-r2" `
  --v041 "C:\SAOMD-v0.4.1-LateRoster-Delta" `
  --v042 "C:\SAOMD-v0.4.2-Return-Delta" `
  --bundle "C:\SAOMD-Bridge-Build" `
  --output "C:\SAOMD-v0.4.3-Kirito-Mapping-Delta"
```

Ask user for **complete build output before installing**. Then separate **-PreflightOnly**, ONLY after build success:

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\Upgrade-Standalone-v043-On5595.ps1 `
  -Bundle "C:\SAOMD-v0.4.3-Kirito-Mapping-Delta" `
  -V04Bundle "C:\SAOMD-Standalone-v0.4-Profile-Delta-r2" `
  -V042Bundle "C:\SAOMD-v0.4.2-Return-Delta" `
  -Adb "C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe" `
  -PreflightOnly
```

After actual device preflight succeeds, repeat without `-PreflightOnly` for one-split install, clear ONLY logcat, launch normally, enter Town, wait ~130sec and capture `SAOMD_AUTOSTART:V`, `SAOMD_IDENTITY:V`, `SAOMD_PROFILE:V` into `SAOMD-v0.4.3-Kirito-Live-ID.log`. Expect event `native-kirito-master-confirmed` unique master11001 (local ID *to be verified*, do not assume 71), or a fail-closed category. User must confirm Town remains normal. No Scout until native owned-only UI is separately implemented/tested.

Project target remains unchanged: new public-code account has 1★ Kirito11001 level1 as only owned character, player rank1 with cap255, Kirito default party/favourite; old manual `TwinSky234` parked; future v0.5 Town/party owner-aware adapter, then customization/equipment, Scout, gift box/items/quest drops and rank EXP. **Do NOT mutate native vector by splicing 951 objects without tracing external Town/party references, or auto-merge DummyDriver 952.**
