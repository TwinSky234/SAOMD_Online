# v0.4.5 static native getter callsites: one dedicated Kirito search

Date: 2026-09-29 SGT. This is **source/static analysis only**, no further Android install after the earlier verified v0.4.5 phase-burst test. User confirmed Town, Party and Member Selection all worked on original existing BlueStacks `127.0.0.1:5595`.

## Evidence from user-uploaded report

User uploaded full `SAOMD-v0.4.5-Caller-Static-Analysis.txt` (ChatGPT file citation `turn464file0`, 264 lines). Analysis script verified SHA256 of signed local v0.4.4 ARM64 split `55a15c29c430395a81535c553a930c30ef0445a4535bfe6b2074fd88887bce03` and original embedded build-555 native `71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952`. All seven v0.4.5 native getter return RVAs resolve to **DIRECT AArch64 BLs** to protected master getter `libcocos2dcpp.so+0xb2c9d0`.

**Crucial conclusion:** the event at return RVA `0xe915b0` from v0.4.5 burst expected phase `Party-B` is inside code around function prologue `0xe9157c` with `bl +0xdce210` GameApi, `bl +0xdda7f0` followed by begin/end pointer-pair load, sets `mov w22, #0x2af9` (**11001 decimal**, Kirito master), loops through character pointer entries, calls master getter at `0xe915ac` and compares each returned master to 11001, then on match at `0xe915c4` calls level getter `+0xb2d224` at instruction `0xe915c8`. This **explains 71 observed calls with one Kirito11001 and 70 other masters** as search steps, NOT 71 owned Party characters or a validated native Party owned-list reader. Expected phase label is only clock alignment, not proof of scene ownership. Actual local DummyDriver Kirito owned ID71, offline generated character level70; SERVER's sole owned starter is master11001 at character level1, rank1/EXP0. Keep IDs and levels separate. No native filtering deployed.

Other six return RVAs `0xb7eb2c`, `0xd7b7d8`, `0xb80424`, `0xb80748`, `0xb649a8`, `0xb64b20` also direct BL master getter but pass **different native object substructures**, e.g. `x19+0x1e8` / `x0+0x88`, and often nearby `+0x278` lookups. Therefore a global master-getter rewrite or direct central vector splice is NOT justified; it could affect unrelated game/model/render paths. A 0/invalid getter result by itself does not prove corruption. Member Selector and Town Return were visually fine but later 650ms sampled windows recorded no protected getter calls; caches/direct pointer reads remain possible. v0.4.5 completed 8/8 spaced short bursts, total 7,466 sampled calls, read-only unchanged save/backend, server inventory count1.

## Next source-only targeted drilldown package

Prepared exact `SAOMD-v0.4.5-Kirito-Lookup-Static-Xrefs.zip`, 10,327 bytes, SHA256 **`6ef96a401de52496253c17718cce840a109aedae089c30e3debb329e9c3f2aaf`**, ZIP CRC / four exact source-file byte checks PASS. It includes:
- `tools/trace_v045_callers_static.py` unchanged original hash-pinned prior helper.
- `tools/trace_v045_kirito_lookup.py`: pure local AArch64 static inspection. Refuses if old signed APK or original native .so hashes mismatch, ELF architecture/segment bounds invalid, hardcoded Kirito MOVZ at `0xe915a0` changes, or native direct master/level getter BL targets at `0xe915ac` and `0xe915c8` differ. Outputs full bounded code range `0xe9157c..0xe9169c` (inspect post-level behavior) and neighbor `0xe91548..0xe9157b`, code by `0xdda7f0`, scans only EXECUTABLE ELF64 PT_LOAD data (cap16M aligned ARM64 instructions) for direct BL/B incoming to `0xe9157c` and `0xdda7f0`, prints bounded neighboring code for first30 site hits. Capstone optional; user's previous report had Capstone. Indirect BLR / function-pointer/vtable calls are explicitly NOT covered. No ADB, Android install, native write, network or backend access; writes only user-selected TXT.
- `tests/test_trace_v045_kirito_lookup.py`: 8 synthetic independent unit tests for executable-only scans, direct B/BL forward/backward, non-executable bytes ignored, bounded scanning/excerpt, reject wrong signed APK, malformed segments.
- `docs/V045_KIRITO_LOOKUP_FOCUSED_XREFS.md`: user walkthrough and interpretation.

Offline verified: **8/8 unittest PASS** in 0.003s, Python compile PASS, CLI help PASS; full ZIP CRC and exact source bytes PASS. Not executed against the user's exact native image because their signed APK is on their Windows machine; next user step obtains real XREF analysis. No v0.4.6 APK exists or is planned from this finding.

## NEXT USER STEP — download source ZIP and run static analysis ONLY

Extract ZIP over existing `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test`, then run:

```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
python -X utf8 -m tools.trace_v045_kirito_lookup `
  --apk "C:\SAOMD-v0.4.4-TownParty-Delta\signed\split-01-aligned-debugSigned-aligned-debugSigned.apk" `
  --out "$env:USERPROFILE\Downloads\SAOMD-v0.4.5-Kirito-Lookup-Xrefs.txt"
```

Request uploaded TXT. Stop on any SHA/ELF/instruction mismatch, do not bypass. This stage is purely static; keep installed v0.4.5 on original 5595 unchanged. Next interpret direct xrefs and post-level branch to decide which consumer could accept server-authoritative ownership; also implement authenticated `GET /v1/owned-profile` in Java before any native owned-only game UI mutation. Existing main registered backend one Kirito level1 only; parked manual TwinSky234 952 row account unchanged; Scout and paid draws off.
