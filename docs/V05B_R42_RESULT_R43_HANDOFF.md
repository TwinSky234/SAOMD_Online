# v0.5b R4.2 original static report analysed; R4.3 offline follow-up

2026-09-29 SGT. User uploaded full **SAOMD-v05b-R42-Static-List-Path.txt** (883 lines, 35,221 bytes). Actual historical static-source signed APK SHA256 `55a15c29c430395a81535c553a930c30ef0445a4535bfe6b2074fd88887bce03`; original `libcocos2dcpp.so` SHA256 `71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952`. Guarded direct BL instructions and BLR x8 at 0x11AC6DC all PASS. Offline only; **no APK installation, ADB, device interaction, game memory, backend or save changes**.

## Instruction-backed R4.2 findings

- The original executable has exactly **three direct BLs to helper ONE** `0xFA14BC`: `0x1122184`, `0x11A9234`, `0x11AC6BC`.
- Exactly **three direct BLs to helper TWO** `0xFA6208`: `0x1122190`, `0x11A9240`, `0x11AC6C8`. The three pairs are consistently ordered (helper ONE then TWO). This does not imply all three callers belong to Member Selection.
- **Helper ONE** consumes a vector through x19. At `0xFA174C` it loads vector begin/end; `0xFA1774` loads an entry and checks multiple entry/config fields. At `0xFA1A34..0xFA1A68` it calls `0x983A40` in an entry-compaction branch and updates `[x19,#8]` (end). This supports **conditional filtering/erasure of a local pointer-vector**, not a verified account ownership predicate. The original global GameApi +0xe0 vector was already shallow-copied into caller's stack-local vector at `0x11AC690`.
- **Helper TWO** obtains config via chained lookups; at `0xFA63AC..0xFA63C8` it computes mode−1, verifies mode in 1..11, and jumps through signed-relative table base `0xFA68C8` using `BR x8`. Several mode-specific branches load local vector begin/end, prepare callbacks and BL `0xFAFE60`. This is a configuration-dependent dispatch with **possible ordering/selection**; comparator semantics and mode labels are not yet independently established.
- The R4.2 windows end at `0xFA1A84` and `0xFA6808` and do not contain the full helper bodies or jump table. The caller still passes local SP vector via `x19` virtual slot `+0x760` (`BLR x8` at `0x11AC6DC`) and frees local entry storage after the virtual call. The receiver class, actual target and retention behavior remain unresolved.

**DO NOT:** hook generic `0xCB060C`, splice/free original shared 952 pointers/objects, call sensitive native getters to guess identity, install historical v0.4.4, or call this an implemented authenticated owned-only projection. The real backend-owned N and one-time level-1 1-star Kirito starter are distinct from original offline native generated characters; starter is not permanently locked in Party/favourite. Scout remains OFF.

## R4.3 prepared follow-up source (NOT installed)

Conversation ZIP: `SAOMD-v05b-R43-Local-List-Followup-SOURCE-R1.zip`, **13,495 bytes**, SHA256 **`7282a965bc28c90f4c3a1198380c72d58e2052885eb092b74179d85356f97293`**. Five files: unchanged original R4.2 helper module (SHA256 `05e2fcfaf901b7b3b52477c80173e4dd1d5054200570af02866473c4b5e26bb1`), new `tools/trace_v05b_r43_local_list_followup.py` (SHA256 `ae103e229b109340482cc4c24eafce54d176a34c6f5fed2fe746837c022027b5`), new synthetic `tests/test_trace_v05b_r43_local_list_followup.py`, this documentation (wording may differ between committed and ZIP), and `README-v05b-R43.txt`. Scripts/tests live in the attached ZIP; this GitHub file is a continuity handoff, not a claim that code was separately committed.

R4.3 accepts ONLY the exact historical original signed static APK/ELF, validates R4.2 accessor and four pinned callsites, checks the exact 3+3 original executable direct XREF pairing, and validates `BR x8` before decoding the bounded 11 x signed-rel32 jump table. Source-only disassembly expands three callers, missing helper ONE/TWO tails, `0xFAFE60` and `0x983A40`, plus six bounded source static config previews. Every output location is original ELF RVA. Report path exclusively created, never silently overwritten. No BlueStacks/ADB, Frida, package edit, credentials, network, game save or backend calls.

Local Python source `py_compile` PASS; 12 synthetic tests executed: 11 PASS / 1 SKIP (optional Capstone absent in preparer), zero failures. Clean ZIP extraction then repeat unit suite PASS; ZIP CRC and exact 5/5 member bytes PASS. **User's actual Windows R4.3 static report NOT YET RUN**, so do not claim helper mode semantics or any installed v0.5b R4.3.

## Next ONE user step

Extract attached R4.3 ZIP into existing `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test`. Run:
```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
python -X utf8 -m unittest discover -s tests -p "test_trace_v05b_r43_local_list_followup.py" -v
python -X utf8 -m tools.trace_v05b_r43_local_list_followup `
  --apk "C:\SAOMD-v0.4.4-TownParty-Delta\signed\split-01-aligned-debugSigned-aligned-debugSigned.apk" `
  --out "C:\Users\chio1\Downloads\SAOMD-v05b-R43-Local-List-Followup.txt"
```
If Capstone missing, install Python's `capstone` package only, then retry with a NEW output filename if necessary. Upload full `SAOMD-v05b-R43-Local-List-Followup.txt`; on STOP, send STOP text without bypassing guards. Do **not** downgrade to the v0.4.4 historical source. Installed existing 5595 build555 nine-split baseline (v0.5a BASE SHA `9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b` + R4.1 ARM64 SHA `ab8015398187066750a881a10efcc376d6c142c7144c43dbd8d22c40ca7d8e60`) untouched.
