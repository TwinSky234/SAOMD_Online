# v0.5b — user R1 vector-reader findings and focused R2 source-only follow-up

**2026-09-29 SGT.** User confirmed that **Town, Party and Member Selection all display normally on installed v0.5a**. Earlier on-device log PID 8242 confirmed `v0.5a owned-profile-verified inventoryCount=1 partyCount=1 native-save-unchanged`. Thus v0.5a signed installation, authenticated read-only owned profile and post-update UI smoke test have all **passed**. This does NOT yet mean the game's visible 952 DummyDriver characters have been restricted to authenticated ownership; v0.5a intentionally did not mutate native roster.

User uploaded `SAOMD-v05b-UI-Vector-Readers.txt` (858 lines; SHA256 `4cdeeb7fad115da23f1d5c41fae8392fdb04291ce0eef68a007e1895d8280eba`). It validates original native build555 ELF SHA256 `71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952`, exact GameApi +e0 accessor RVA `0xDDA7F0` (`add x0,x0,#0xe0; ret`) and **all 21 expected distinct direct executable BL sites**. Direct B/BL analysis does not cover BLR/vtables or cached pointer consumption. None of these 21 sites is yet proven to be a particular screen's owned-list construction.

## Actual disassembly observations

- **Do not overinterpret the original R1 report's “master-getter” / “level-getter” labels.** Targets `0xB2C9D0` and `0xB2D224` are generic protected-value getters; the meaning depends on the pointer/field offset supplied. `0xB58554` passes `char+0x40`, so this is not automatically a master-ID read. The known Kirito gate `0xE915AC` passes `char+0x18` (master), then `0xE915C8` passes `char+0x70` (generated level). Other reader sites use `char+0x290`, which is NOT proven to be the same level field.
- `0xE90DF0` and `0xE91590` are tied to explicit `mov ... #0x2af9` (Kirito11001) scans. `0xE91590` is the existing native prerequisite gate, NOT the authenticated owned/party enumeration path.
- Candidate transient vector-copy/transform paths include direct accessor calls at `0x11218C0`, `0x11A7F04`, `0x11A91FC`, `0x11AA35C`, `0x11AC684`, `0x11B4C40`, `0x11B8D88`, `0x11B9D94`; they call the shared helper `0xCB060C` shortly afterwards. No scene label is established.
- `0x112C7DC` and `0x11B8E70` each look for a global target in a vector using a protected `+0x18` value and then invoke a virtual callback through a field at `x19+0x880`: potentially selection/lookup pathways, NOT proof of Party UI ownership.
- `0x13B709C` and `0x13B8930` iterate characters, read multiple protected fields and invoke helper `0x13B75E0`, whose precise predicate is still unknown. `0x13BA120` contains another per-member loop. These are worth source follow-up before any scene instrumentation.

## Correlation with the user's earlier v0.4.5 PhaseBurst log

Eight 650ms windows were labelled by EXPECTED (not guaranteed) navigation. Town A/B and Party A sampled heavy generic getter traffic at other return RVAs such as `0xB7EB2C` and `0xD7B7D8`. Party B's 71 returns at `0xE915B0` (one Kirito after 70 non-Kirito checks) match the hardcoded 11001 gate, **not 71 owned members**. Both Member Selection windows recorded zero generic getter samples: this DOES NOT disprove scene direct vector reads, caching, indirect dispatch or timing mismatch. Direct scene attribution remains missing.

## v0.5b R2 package, source-only

Prepared `SAOMD-v0.5b-Focused-UI-Builder-Static-R2.zip`, **19,913 bytes**, SHA256 `3c3e8328a357ee16a149745fbb53e9684cbebd2dfbe09559af77d2220fca854a`. Eight entries: three unchanged R1 helper scripts, NEW `tools/trace_v05b_focused_ui_builders.py`, both R1 and R2 tests, source-based findings document and README. ZIP CRC/member-byte roundtrip PASS, Python source `py_compile` PASS, combined synthetic ARM64 ELF tests **15/15 PASS**. These checks are local source tests; the focused R2 tracer has NOT yet been run against user's actual pinned Windows signed native image. The tracer only accepts exact pinned old signed v0.4.4 ARM64 to read its unchanged original ELF; validates 21 expected sites and statically expands 13 candidate code paths plus helper bodies `0xCB060C` and `0x13B75E0`. It refuses overwrite of output TXT and performs NO ADB/install/native hooks/API/DB/save modifications.

**NEXT ONE STEP** (extract ZIP into the existing `SAOMD-BlueStacks-Bridge-Test`; no game installation):
```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
python -X utf8 -m tools.trace_v05b_focused_ui_builders `
  --apk "C:\SAOMD-v0.4.4-TownParty-Delta\signed\split-01-aligned-debugSigned-aligned-debugSigned.apk" `
  --out "C:\Users\chio1\Downloads\SAOMD-v05b-Focused-UI-Builders-R2.txt"
```
Obtain the new TXT report. If it exists already, use a new filename. The installed v0.5a BASE, inherited v0.4.5 ARM64, nine splits, Keystore/receipt, existing 5595, backend Edge v16 and separate old manual account remain untouched.

Only consider a later **surface-specific UI projection** (authentically owned dynamic N entries, server level/Party/favourite, separate master/backend-owned/local IDs) after identifying a safe scene list-builder. Never splice/free the 951 unowned generated objects from GameApi +e0, rewrite protected getter globally, or permanently force starter Kirito into slot1.
