# v0.5b read-only original native character-vector UI-reader investigation

Prepared 2026-09-29 SGT after user's ACTUAL v0.5a Android success:
`09-29 05:05:44.414 I/SAOMD_PROFILE(8242): v0.5a owned-profile-verified inventoryCount=1 partyCount=1 native-save-unchanged`.
The signed v0.5a BASE and inherited signed v0.4.5 ARM64 are verified on the original `127.0.0.1:5595`, 9 splits/versionCode555. This confirms authenticated owned data verification, not yet native UI-owned roster replacement. User has not separately reported post-v0.5a visual Town/Party/Member Selection results.

## Source-only package

Artifact: `SAOMD-v0.5b-ReadOnly-UI-Vector-Reader-Study-R1.zip`, **12,615 bytes**; SHA256 **`5a566295ce5e8e26ed3c9172654d7fcb7db230b7886a5b5aa592c466381964c1`**. This is NOT an APK, does not install or alter an existing game, and contains no tokens.

Files:
- `tools/trace_v045_callers_static.py` and `tools/trace_v045_kirito_lookup.py`: EXACT unchanged two historical helpers from prior user package.
- `tools/trace_v05b_ui_vector_readers.py`: NEW static executable direct B/BL scan of GameApi character-vector accessor at RVA `0xDDA7F0` with strict `add x0,x0,#0xe0; ret` opcode validation; prints ALL expected 21 direct callers, bounded per-site disassembly and nearby direct protected master/level getter call sites.
- `tests/test_trace_v05b_ui_vector_readers.py`: synthetic ARM64 ELF tests for exact accessor, two executable XREFs, non-executable decoy exclusion, full reporting, bad accessor/count rejection and no overwrite.
- `README-v05b-STATIC-ONLY.txt`: user instructions and interpretation limits.

Local `unittest discover` **7/7 PASS**, Python `py_compile` for four Python sources PASS, ZIP CRC and 5/5 extracted member-byte verification PASS. It has NOT YET been run on user's actual signed APK; script fails closed unless previous signed v0.4.4 ARM64 SHA `55a15c29c430395a81535c553a930c30ef0445a4535bfe6b2074fd88887bce03` and embedded original game `.so` SHA `71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952` match. This v0.4.4 artifact is the static source of the same original native build555 game image as current inherited v0.4.5; it must NOT be installed as a downgrade.

## NEXT ONE SAFE STEP

Extract ZIP over existing `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test`, then run PowerShell:

```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
python -X utf8 -m tools.trace_v05b_ui_vector_readers `
  --apk "C:\SAOMD-v0.4.4-TownParty-Delta\signed\split-01-aligned-debugSigned-aligned-debugSigned.apk" `
  --out "C:\Users\chio1\Downloads\SAOMD-v05b-UI-Vector-Readers.txt"
```

If output TXT already exists, use a **NEW** output filename; do not overwrite. Send generated text report and brief visual Town/Party/Member Selection observations. No ADB, package update, game save, runtime memory or Supabase access. Existing v0.5a installed on 5595 untouched. Candidate UI vector readers must be correlated with prior eight v0.4.5 timed phase bursts and visual observations before any mutation, without conflating hardcoded Kirito prerequisite RVA `0xe9157c` with a general Party roster. Direct XREFs do not cover BLR/vtables/caches; never blindly splice/delete offline 952 vector or copy DummyDriver Kirito local ID71/level70 into authoritative player inventory. The one-time 1★ Kirito level1 is merely initial slot1/favourite; any genuinely owned character can later replace him, and Party/favourite persist. Scout/charged draws remain disabled until owned-only UI is proved.
