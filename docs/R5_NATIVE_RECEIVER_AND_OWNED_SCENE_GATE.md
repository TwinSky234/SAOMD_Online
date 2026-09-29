# R5 started: one-time offline receiver inspection + dynamic owned-only scene contract
2026-09-29 SGT.

## Previous final R4.4 actual observation

The user's uploaded `SAOMD-R44-Buffered-Full.log` shows PID13068 trace-finished at 08:29:24.028 (150017 ms). Virtual call `0x11AC6DC` via +0x760 dispatched **five of five** times to original ELF RVA **0x11ABC4C** (zero suppressed). +0x740 site `0x11A9254` was not seen in that run. The same PID logged an older Growthbeat background-thread exception at 08:26:54.648 but native observer completed. This identifies a receiver target, not its ownership or lifetime.

## R5 concrete source work committed

- `client/r5_owned_scene_contract.mjs` commit `b9ee77302d3e229d360bf4b0fee77cd41bc43878` is an immutable, **offline-only** contract built on the pre-existing `previewRegisteredOwnedUiProjection`. Its visible native candidates derive only from a COMPLETE authenticated `GET /v1/owned-profile`, verified account receipt and complete native identity observation. Generated 952 DummyDriver entries cannot grant ownership. New account one 1-star original master11001 Kirito at **SERVER character level1** (not local DummyDriver level70). Later N legitimately earned characters and user-chosen Party/Favourite are supported without permanent Kirito-only gate. Missing owned native model or invalid account identity fails closed rather than displaying a partial authoritative roster.
- `tests/test_r5_owned_scene_contract.test.mjs` commit `37d68a8177b7818697953c4e172712a54023f0f0`: **8/8 Node tests PASS locally**. IMPORTANT: this is logic readiness, **NOT live Android inventory integration**.

## Why ONE source-only check is still necessary

The exact original native ELF byte content is ONLY on the user's Windows machine (historical signed v0.4.4 source APK); it was NOT uploaded and is NOT in the repository tree. We have therefore not yet disassembled actual `0x11ABC4C` receiver body. Its handling of caller's stack-local pointer-vector must be understood before writing a safe UI hook: at `0x11AC6DC` the caller passes local vector address in x1 and then frees temporary vector storage after the virtual handoff. A native patch that assumes the callee retains/copies data safely or frees original 952 objects risks crashes or corrupting state.

Prepared user source archive `SAOMD-R5-One-Time-Receiver-and-Owned-Scene-SOURCE-R1.zip` at /mnt/data, **20,794 bytes**, SHA256 **149dcc7eff8ba269115e623d97a52b8edfa6aeffa2a8ec8073399fed7a7fc8f7**. This is SOURCE ONLY, not APK, not installed. The ZIP includes 9 files: pinned original R4.2 ELF mapper, new R5 `tools/inspect_v05b_r5_receiver_once.py`, 10 test Python unit tests, README and this handoff, plus isolated R5 JS prototype with dependencies and 8 Node tests (isolated under r5_offline_model/, so extracting does not overwrite earlier source JS). New script verifies exact historical signed APK SHA **55a15c29c430395a81535c553a930c30ef0445a4535bfe6b2074fd88887bce03**, ELF SHA **71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952**, original accessor/four BLs and exact five-instruction virtual handoff; retains original 24KiB receiver executable neighbourhood bytes, full word-by-word disassembly with literal-pool fallback, original caller bytes/disassembly, up to 28 bounded first-hop original direct BL target windows, SHA/target provenance. It creates ONE exclusive six-member small evidence ZIP. No BlueStacks/ADB/Frida, native memory, player ID/credentials, game save, backend/network, APK modification or install. Python syntax PASS; **10/10 synthetic Python tests PASS**, **8/8 R5 Node model tests PASS**, source ZIP CRC and byte equality PASS. Actual original executable inspection is pending user's one-time offline run; don't claim tested on real APK.

### ONE NEXT USER ACTION; NO APP TEST NOW

Extract R5 source ZIP over `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test`; run:

```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
python -X utf8 -m tools.inspect_v05b_r5_receiver_once `
  --apk "C:\SAOMD-v0.4.4-TownParty-Delta\signed\split-01-aligned-debugSigned-aligned-debugSigned.apk" `
  --out "C:\Users\chio1\Downloads\SAOMD-R5-Receiver-One-Time-Evidence.zip"
```

Upload that one `SAOMD-R5-Receiver-One-Time-Evidence.zip`. It includes original code bytes so after initial run we can analyze/inspect locally within R5, rather than repeatedly requesting static extraction. Do NOT install historical APK, change already installed R4.4 or re-capture previous observer. After report, implement scoped authenticated local-vector projection and server-level/UI count with ownership persisted in backend, prepare new **R5** signed candidate for separate review/explicit single-install approval, then perform planned one-time Android starter/Party/relaunch verification. Scout/charged draws OFF until owned-only inventory actually works. A later earned master absent from original native pool requires proper model hydration rather than hiding it.
