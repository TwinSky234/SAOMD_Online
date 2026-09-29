# SAOMD R5 R16 — Exact full ORIGINAL build555 ELF recovered and independently analysed (2026-09-29 SGT)

## Source and user action

The user's **earlier Library upload** `/split_config.arm64_v8a.apk` (38,400,362 bytes) was recovered without another request or device test. APK SHA-256 is `3bca0af7d4ef762ca7059a4acabd41add75501cf466a3e7ce3c1d8a68ec633e8`. Its sole original `lib/arm64-v8a/libcocos2dcpp.so` member is **38,381,824 bytes** and hashes **`71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952`**, EXACTLY the existing R12/R13 original ELF pin. This is the **original historical ELF**, NOT currently installed R4.4 patched ARM64 and NOT the prior 24KiB receiver ZIP.

Performed local, independent, read-only ELF64 little-endian AArch64 executable-segment direct-BL scan and bounded LLVM disassembly. All **13/13** earlier pinned original direct callsite→target pairs matched the complete ORIGINAL machine code. Source-only compact report: `docs/R5_R16_VERIFIED_FULL_ORIGINAL_ELF_STATIC_EVIDENCE.json`. A more detailed local independent raw report of all target site lists was generated (53,346 bytes; SHA-256 `db87cb60ca627292e7ff3aae8f94f39f89de091154c8a0eacf58344121633eb1`). Do not imply the original Android game was run here.

## Concrete genuine original ELF findings

The scan checked **416,246** executable direct BL instructions and identified these direct caller counts: original global roster getter `0xDDA7F0` **21**; original master getter `0xB2C9D0` **1,363**; protected native Level getter `0xB2D224` **938**; original UI Level setter `0x1020C84` **15**; local vector-copy helper `0xCB060C` **11**; original common receiver `0x11ABC4C` **EXACTLY TWO** (callers `0x11B9DB4`, `0x11B9EBC`, confirming the previous one-time receiver manifest). The observed Member Selection `0x11AC6DC` is a virtual `BLR` dispatch, so it is correctly NOT counted as a direct receiver BL.

All **21 genuine global-getter caller RVAs**, all 11 vector-copy caller RVAs and all 11 *bounded proximity-only* protected-Level-getter→UI-setter pairs are enumerated in the JSON. Proximity does not imply same function, scene ownership, safe hook location or gameplay Level1.

### Previously missing *actual* protected native Level-reader body

The original `readLevel` target `0xB2D224` is now backed by real ELF bytes, not a candidate BL inferred from the 24KiB receiver window. The visible complete entry-to-error-exit region `[0xB2D224,0xB2D2A0)` (0x7C bytes inclusive of the fail branch; first 0x78 bytes SHA-256 `b0c788e1b48ccb81f048c84fb471800e26d92e3d05c78018ff0139bf5bdda148`) loads a protected integer representation: at `0xB2D234` it calls validator `0xB2D2A0`, checks the result at `0xB2D238..0xB2D23C`, and its valid path `0xB2D240..0xB2D288` reconstructs a 32-bit value using original pointer/byte XOR operations before `ret` at `0xB2D294`. The failed integrity path `0xB2D298..0xB2D29C` calls `exit@plt`. The validator `0xB2D2A0..` examines the protected representation/check bytes.

**Consequences:** `char+0x70` is an integrity-protected encoded value, not a bare writable Level field; merely replacing original two Level-display register values or directly writing 1 into this object would NOT establish genuine playable native server-owned Level1 and could fail integrity. No original protected-value constructor/setter, original character gameplay model hydration, stat interpolation or battle-consumer path has yet been independently proved. The catalogue's Kirito11001 HP 1090 / Attack 263 / Defence 211 remain genuine SOURCE base values, NOT proven actual runtime playable Level1 values.

### New original sibling list path pinned for *research*, NOT enabled as a hook

Complete original ELF additionally backs the local copy/filter/sort sequence at `0x11A91FC` getter → `0x11A9208` shallow local copy → `0x11A9234` filter → `0x11A9240` sort → virtual `BLR X8` at `0x11A9254`, selected via object vtable offset **+0x740**. The previously R4.4-observed Member Selection sibling uses `0x11AC684` getter → `0x11AC690` local copy → `0x11AC6BC` filter → `0x11AC6C8` sort → virtual `BLR X8` at `0x11AC6DC` selected via **+0x760**. The latter is the existing R5 scoped source; **do NOT treat +0x740 as another observed receiver or patch it**. Screen label, callback and temporary x1 lifetime for the +0x740 path remain unproved.

## Next R5 source investigation, updated

The original full ELF input blocker from R12 is now RESOLVED. Use this identical pinned binary plus the complete static callsite lists to establish:
1. Actual original Town/Inventory/Party/Detail/Favourite ownership, row/count renderer and local-copy lifetimes, starting at source-grounded 21 getter / 11 vector-copy sites; do not silently shrink the original global 952-character vector or attach an unrelated wrapper.
2. Genuine original protected-value construction/setter, owned server Level1 model hydration and the original game's stat/scaling/battle-consumer call chain. Preserve DummyDriver and original native saves.
3. Authentic original Party/Favourite native confirm handlers, current v0.5a same-account verifier epoch, exactly one authorised revisioned backend PUT and a fresh original owned-profile verification, without resetting a later Asuna Party1/Favourite back to starter Kirito.
4. Only after (1)-(3), pinned signed candidate, actual `127.0.0.1:5595` fresh read-only nine-split preflight, the user's **new exact one-install approval**, and six-screen/relaunch acceptance.

No user download or upload required for this R16 static milestone. Existing installed v0.5a BASE + R4.4 ARM64 nine splits, all game/backend saves, 952 global DummyDriver objects, backend wallet and Scout-off state remain unchanged. **`readyForUserApkInstall:false` remains mandatory**. R16 is real original static native evidence, not a signed or tested Android build.
