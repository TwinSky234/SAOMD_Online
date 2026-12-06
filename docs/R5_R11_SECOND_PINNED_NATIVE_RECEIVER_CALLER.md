# SAOMD R5 R11 — second ORIGINAL receiver caller, independently scoped and guarded (SOURCE ONLY)

Date: 2026-09-29 SGT. This was derived from **already-uploaded original ELF evidence**, NOT from guessed native UI labels or any new BlueStacks/device observation.

## New original machine-flow discovery

The user's prior `SAOMD-R5-Receiver-One-Time-Evidence.zip` has a manifest reporting **exactly two original direct BL cross-references** to `0x011ABC4C`: `0x011B9DB4` and `0x011B9EBC`. The separately supplied 1,937-line `SAOMD-v05b-Focused-UI-Builders-R2.txt`, site10 lines 1207–1270, disassembles the FIRST path and proves a bounded, *locally owned, synchronous* 8-byte pointer-vector route:

| Original RVA | Disassembled instruction | Grounded interpretation |
|---|---|---|
| `0x011B9D90` | `BL 0xDCE210` | Original GameApi acquisition |
| `0x011B9D94` | `BL 0xDDA7F0` | Original shared GameApi+0xE0 vector HEADER, not backend-owned inventory |
| `0x011B9D98` | `MOV X1,X0` | Source-header argument |
| `0x011B9D9C` | `MOV X0,SP` | New independent stack-local vector header |
| `0x011B9DA0` | `BL 0xCB060C` | Original 8-byte pointer shallow-copy helper (body proven lines 1770–1810) |
| `0x011B9DA4` | `MOV X0,SP` | Local vector passed to next original helper |
| `0x011B9DA8` | `BL 0xFA697C` | Original local filter/transform; exact logic not claimed from this bounded evidence |
| `0x011B9DAC` | `MOV X1,SP` | Provides local vector to receiver in x1 |
| `0x011B9DB0` | `MOV X0,X19` | Original receiver instance |
| `0x011B9DB4` | `BL 0x11ABC4C` | **SAME** previously resolved original receiver; return address `0x11B9DB8` |
| `0x011B9DCC..0x011B9DF8` | Reads `[SP]`, `[SP+8]`; trims and frees with original `0x97BF60` | Original caller owns/frees its own COPY's buffer **after** synchronous receiver call |

The original full-ELF scan also saw `0x011B9EBC: BL 0x11ABC4C`, but original focused site10 at lines 1307–1321 does NOT establish a fresh, bounded x1 local-vector argument immediately before this second wrapper call. It is **not eligible for scoped filtering** on present evidence.

## Actual R11 source work

`client/r5_combined_native_source_pilot.js` commit `75e14f1068557cc7a965ad8b83c6426f12e45ac6` keeps the established Member Selection virtual caller `0x11AC6DC -> return 0x11AC6E0`, and conditionally recognizes an additional return address **`0x11B9DB8`** only when NINE original 4-byte instructions `0x11B9D94..0x11B9DB4` match an exact expected ARM64 encoding derived from the original assembly:

`[0x97F08297, 0xAA0003E1, 0x910003E0, 0x97EBDA1B, 0x910003E0, 0x97F7B2F5, 0x910003E1, 0xAA1303E0, 0x97FFC7A6]`.

These words are instruction *encodings computed from the original R2 disassembly*, NOT an independent new full-ELF raw-byte capture of these addresses. **The actual installed candidate must pass byte equality at runtime** before the new direct call can be intercepted. If any word mismatches, R5 disables ONLY this additional callsite and leaves the already pinned virtual Member Selection path untouched. No unverified original direct wrapper `0x11B9EBC` is modified. BOTH filtered caller paths use the already-existing same-account original roster ownership index, bounded 8-byte local-vector intersection, fail-closed EMPTY temporary header, preserve original eligible/filter order, retain temporary array/header through the synchronous receiver return, and never modify the original GameApi+0xE0 952-vector, original character objects, native save, local Level70 or backend.

This is **real source-level native integration progress** (one additional bounded original UI-list receiver), but the UI screen owning `0x11B9DB4` still has not been independently attributed through an actual scene transition. Do NOT claim Town/Inventory/Party/Favourite coverage or Android runtime success merely from finding this path.

`tests/test_r5_combined_native_runtime_mock.test.mjs` commit `7f56dcea5fa21099db02d6d93b8a2aadcc35b17f` adds separate source-fixture regression cases for a legitimately authenticated owned-only direct call, missing original verifier failing to EMPTY, a one-word signature mismatch disabling only this direct call, and intentional refusal to intercept unproven wrapper `0x11B9EBC`. GitHub CI must be checked for the latest commit before claiming all tests passed.

## Still not completed

Actual six-screen Android ownership/rendering, real playable/server-native Level1, all count/level consumer proof, user-confirmed Party/Favourite native callback transport, earned missing-model hydration, and later separately authorized single inherited signed APK update remain unverified. User requested NO intermediate ZIP downloads, repeated R4.4 observers or emulator action. R4.4 on 5595 remains installed unchanged, backend and save untouched, Scout/charged draws OFF.
