# v0.5b R4.2 — static study of correlated local-list helpers

Prepared September 29, 2026 SGT. **SOURCE-ONLY. No device, game, APK, native-memory, account, Supabase or save modification.** Installed v0.5a BASE + R4.1 ARM64 on existing BlueStacks `127.0.0.1:5595` remains unchanged.

## Evidence from previous phase

The user's `SAOMD-R41-Scenes-20260929-073244.log` finished a 150-second continuous read-only trace (150 bins, 18 classified calls, none suppressed); they confirmed repeated navigation and responsiveness. The correlated callsite `0x11AC684` occurs inside `0x11AC65C` and copies GameApi's +0xe0 vector to a local pointer vector via `0xCB060C`. It then calls `0xFA14BC` and `0xFA6208`, hands `SP` (vector header) through `x19`'s vtable slot `+0x760`, and frees temporary entry storage. **The earlier user R2 static TXT contains only their callsites, not their function bodies.** The displayed count paths `0x11AA35C` and `0x11B4C40` cannot be treated as the same hook.

## R4.2 implementation

The SOURCE-ONLY overlay `SAOMD-v05b-R42-Static-List-Path-SOURCE-R1.zip` is attached in the conversation; SHA256 `ff0ce9bc11cdac6cbd04c95d7aa7938d646af81c080ebfa71aaca73dd2edaea8`, 10,165 bytes, four files: `tools/trace_v05b_r42_static_path.py`, `tests/test_trace_v05b_r42_static_path.py`, this document, and `README-v05b-R42.txt`. The source/script files are delivered in the ZIP (the GitHub handoff document does not imply they were committed separately).

The script accepts only the pinned **historical original signed v0.4.4 ARM64** split (`SHA256 55a15c29c430395a81535c553a930c30ef0445a4535bfe6b2074fd88887bce03`) as offline input and exactly one `lib/arm64-v8a/libcocos2dcpp.so` within it (`SHA256 71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952`). This source file contains the original native ELF as used by the later installed diagnostic lineage. **Never install/downgrade to v0.4.4**; it is a static source archive only.

The script uses a minimal ELF64 little-endian AArch64 executable PT_LOAD map; refuses invalid headers/ranges; validates exact original accessor opcodes and four known BL target locations (`0x11AC684`, `0x11AC690`, `0x11AC6BC`, `0x11AC6C8`) and the virtual `BLR x8` at `0x11AC6DC`. It scans only executable AArch64 words for direct B/BL references to the two helper entry points, listing capped locations plus uncapped totals. Capstone then disassembles one bounded `0x120`-byte caller window and two bounded `0x600`-byte helper windows. A window is **not** a proved function boundary. All addresses are module RVAs, not user or live pointers. The tool refuses to overwrite an existing report and fully renders before exclusive creation. No runtime hooks, native getters, adb, credentials, network, player data or backend calls.

## Next step for the user

Extract the source overlay to the existing `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test`, run `README-v05b-R42.txt`'s source tests and exact offline static-read command, then upload `SAOMD-v05b-R42-Static-List-Path.txt`. Do not reinstall R4.1, update the BASE, reset app data, alter GameApi global 952 or switch Scout on.

**What remains unproved:** meanings of both helpers, caller's concrete `x19` class, virtual `+0x760` target and whether/how its receiver copies or retains the local vector. Further source analysis may resolve helper transformations; if the virtual handoff still requires runtime evidence, plan a distinct scoped bounded read-only follow-up, with separate source/tests/build/device preflight and explicit new installation approval. Preserve backend-authenticated dynamic owned N and user-editable Party/favourite (one-time starter Kirito is not a fixed lock).

## Local validation scope

Source syntax compiles. Eight of nine local synthetic/guard tests PASS; one Capstone-dependent disassembly smoke test SKIPPED because Capstone was unavailable in the preparation container. Synthetic tests cover pinned instructions, direct-target sign extension, executable-only XREF detection (NX decoy excluded), wrong opcode/virtual-target refusal, bad headers, wrong signed input, and never-overwrite behavior. ZIP CRC and 4/4 extracted-member equality PASS. Native actual v0.4.4 Windows report **not yet run**; do not claim discovery of helper semantics until the returned report is reviewed.
