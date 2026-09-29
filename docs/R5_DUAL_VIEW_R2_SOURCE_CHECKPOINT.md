# R5 source R2: authenticated owned inventory versus Party selector eligibility

2026-09-29 SGT. The existing live installation on BlueStacks serial 127.0.0.1:5595 remains v0.5a BASE + R4.4 ARM64; no R5 build/sign/install, native save mutation, or backend write has happened.

## Deliverable
A complete nine-file conversation artifact `SAOMD-R5-Dual-View-Count-and-Formation-SOURCE-R2.zip` was created in current turn. ZIP SHA256 **375e56da5fdcbd33864da39178aa071919a6a12c0537ef8b72f051ec2d57bb54**. All ZIP CRC entries pass. Main standalone source `client/standalone_boot_v05b_r5_scoped_dual_view_source_r2.js` SHA256 **f32e33dea896145d4f3389a6a40b1c7f4f308620e47bb589673172ec85528189**. Pure contract hashes: `r5_verified_dual_view.mjs` **3ce95edcc6de55a7899685b4d7b609d27e9b825f70767358e033da6936f23c7e** and `r5_formation_action_plan.mjs` **b4f5e92cb3c4d174177a8cccc89cf4f154d2cf2c65668e641f86e68681459e4d**. Files are in conversation ZIP, not individually pushed to repo.

The *previous R5 pilot* conflated authenticated owned inventory N with the filtered selection list N. This can incorrectly blank a selector when Kirito is already assigned and originally excluded by game's local filter. Actual original caller `0x11AC65C` creates separate local shallow-copy vector, passes it through `0xFA14BC` filter and `0xFA6208` sorter, and gives it to observed receiver `0x11ABC4C` at `0x11AC6DC`. R5 R2 instead explicitly separates:
- complete authenticated owned inventory N, checked against the original shared roster solely to find available original native pointer models, NOT to infer any ownership;
- eligible Member Selection view = game's original filtered/sorted local pointer sequence intersected with authenticated owner IDs. It may legitimately be empty when the only owned character is currently in Party. Kirito remains permanently owned while replaceable as starter Party leader.

## Count-only local register site implementation, SOURCE ONLY
Earlier user-supplied original source disassembly `SAOMD-v05b-Focused-UI-Builders-R2.txt` shows `0x11AA35C BL 0xDDA7F0`, `0x11AA360 LDP x21,x22,[x0]`; later `0x11AA3E8 SUB x8,x22,x21`, `0x11AA3EC ASR x8,x8,#3`, `0x11AA3F0 STUR x8,[x29,#-0x80]`. R5 R2 Frida SOURCE prototype verifies these exact instruction descriptions via `Instruction.parse` at runtime in addition to original R5 receiver opcode guards. On complete same-account verification plus exact unique native mapping, it substitutes only this count expression's *x22 register* with `x21+8*authenticated_count`; it does not alter GameApi+0xE0/global native 952 vector, pointers, allocated objects, or save. Member receiver filter is armed together with guarded count hook or both refused. Persistent EMPTY vector installed FIRST on scoped receiver entry so missing/invalid profile never selects original 952; allocations for selected native vector remain alive until original receiver return. This code is **NOT Android tested**, and exact count-site scene behaviour still needs live verification within completed R5 test, not a new R4 observer.

`client/r5_formation_action_plan.mjs` only forms *explicit user choice* /v1/party or /v1/favorite PUT request payloads with revision, distinct owned master IDs, slot1 required, no startup forced Kirito and no sending/network/credentials. Following a server transaction, future code MUST fetch a fresh authenticated owned profile before reporting change committed.

## Tests
- Previous v0.5a authenticated bridge 14/14 test cases PASS.
- R2 model / formation planner / agent guard 22/22 PASS.
- Combined **36/36 Node tests PASS** in local process; Frida agent `node --check` PASS.
- This does NOT constitute a signed delta or live native Level1 UI display.

## Outstanding R5 integration gates
Do NOT provide installer now. (1) Scoped Level1 native card/Party UI display must use the server's authoritative character level rather than DummyDriver Kirito generated Level70, preserving original shared objects. (2) Account verification/startup gating must prevent other player-visible native inventory screens from showing 952 on failure; inventory full count versus eligible selector count must be consistent. (3) Wire authenticated, transactional /v1/party and /v1/favorite user-action dispatch and fresh revision re-read. (4) Future Scout-earned master without a native model requires proper hydration, not discarding owned character. (5) Prepare a complete pinned R5 signed candidate, fresh read-only actual 5595 preflight, new explicit consent before ONE inherited install, then ONE Android starter/inventory/Party/relaunch acceptance. Keep Scout/charged draws OFF.

Previously uploaded exact native receiver evidence and signed v0.5a BASE have both already been analyzed. NO need to request them again, reinstall R4.4, or perform another R4.x extraction.
