# R5 original native receiver 0x11ABC4C — actual one-time inspection COMPLETE
29 September 2026 SGT.

## Input provenance
User uploaded `SAOMD-R5-Receiver-One-Time-Evidence.zip`: SHA256 `50b0b30c72dcbe5ec14023845071d62379edabff5b856e0100628c2f271345f4`, six members, ZIP CRC PASS, manifest pins historical signed source APK SHA256 `55a15c29c430395a81535c553a930c30ef0445a4535bfe6b2074fd88887bce03`, original ELF SHA256 `71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952`, and prior R4.4 five/5 live receiver hits to RVA `0x011ABC4C`. Retained original receiver 24,576 bytes SHA256 `a51bf6d7cfc01aba4c799e9e791ccaf21588cfa56392630adc94b4266d3f9f2e`; caller 208 bytes SHA256 `c759fe547c878c2c890ab6f066291c56e2463f846884ecb93ad5a3a1f2077b72`. BOTH bytes match manifest independently and 11 selected original machine words validated against disassembly; no game/process/device/backend accessed.

## Main receiver scope resolved, one-time task concluded

The virtual handoff at caller `0x11AC6DC` has actual callee `0x11ABC4C`. The relevant ORIGINAL entry range appears to be `0x11ABC4C..0x11ABF00 RET`; `0x11ABF08` begins a distinct routine. The retained 24KiB range contains additional adjacent functions, not all one function. Pinpoints:

| RVA | Original source operation | R5 significance |
|---|---|---|
| `0x11ABC8C` | `mov x20,x1` | Receives caller's vector HEADER address |
| `0x11ABCD4..0x11ABCE0` | `ldp x8,x9,[x20]`; `(end-begin)>>3`; `cbz` | 8-byte pointer vector; empty input is handled |
| `0x11ABD00` | `ldr x8,[x8,x25,lsl#3]` | Iterates each pointer in the vector |
| `0x11ABD04` | `ldr w22,[x8,#0x10]` | Master character ID at original row object offset +0x10 |
| `0x11ABD0C..0x11ABD1C` | Resolve master via `0xDCE210` / `0xDDDF70`; null skip | Uses original catalogue metadata |
| `0x11ABEBC..0x11ABEC4` | Get virtual +0x700 from `[x19+0x8c8]`; pass SP+8 row descriptor; BLR | Sends row descriptor to renderer; secondary UI renderer semantics still separate |
| `0x11ABED0..0x11ABF00` | `bl 0x11ABF68`; restore; RET | Finalises view synchronously before caller resumes |
| caller `0x11AC6E0..0x11AC70C` | Load/free caller original stack-local vector entry buffer **after BLR returns** | Caller owns/frees temporary COPY's buffer; do not free or change global GameApi objects |

From the actual disassembly `x20` (input header address) is only saved to stack, assigned x1, read twice at `0x11ABCD4` and `0x11ABCF8`, and restored from stack in this bounded function; no observed store/return of the *vector header pointer*. This supports constructing a **separate, invocation-scoped pointer-vector** whose JS allocations stay live through this synchronous receiver call. It does NOT prove that downstream row-renderer won't use character objects indirectly; preserve original character objects, no ownership transfer.

## R5 source code progress

- Previously committed immutable backend-owned N/Party/favourite candidate `client/r5_owned_scene_contract.mjs`, tests `tests/test_r5_owned_scene_contract.test.mjs` (8/8).
- NOW added `client/r5_scoped_pointer_projection.mjs` and `tests/test_r5_scoped_pointer_projection.test.mjs` (9/9 Node tests PASS). This consumes only a COMPLETE authenticated owner-scene plan, processes a FULL (bounded) native source list, selects each owned master at most once while keeping the game's already filtered/sorted order, refuses partial/missing/duplicate owner mappings and repeated pointer identities, and does NOT mutate original 952 source or object data. The future native adapter may swap only the receiver's transient **x1 pointer-vector header**, scoped to `0x11AC6DC` return site, keeping a separately allocated header and 8N pointer array live until receiver onLeave; never hook generic copying, rewrite GameApi +0xe0 or destroy DummyDriver entries. Native level1 cannot be claimed from pointer filtering alone: local DummyDriver Kirito is level70; mandatory server-level presentation/hydration remains part of R5.

**R5 is NOT installed** and Scout stays OFF. Source logic PASS is not Android result. To wire authenticated owner data into native without embedding credentials or relying on a hardcoded Kirito list, R5 must modify the existing v0.5a BASE `SaomdStandaloneOwnedProfile` verifier to expose ONLY its *already validated* complete same-installation /v1/owned-profile snapshot via an in-process, restricted bridge (not a logged bearer, raw receipt or generated DummyDriver import). The existing v0.5a BASE APK/Smali source was not attached to this turn and is not present as source in current GitHub tree; the R5 native receiver evidence itself is sufficient and **must not be re-requested**. Before preparing a signed R5 BASE+ARM64 candidate, inspect actual v0.5a BASE verifier bytecode/source, add guarded snapshot handoff and enable scoped native filter with UI row count and SERVER level. Main expected user one-Kirito start at level1 then dynamic N earned. R5 native UI test later with separate one-install authorization. Never require repeat R4.4.

