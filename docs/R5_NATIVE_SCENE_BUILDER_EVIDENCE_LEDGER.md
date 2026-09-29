# R5 original native scene-builder evidence ledger (build555, SOURCE ONLY)

29 September 2026 SGT. Derived specifically from the user's **already supplied** `SAOMD-v05b-Focused-UI-Builders-R2.txt` (1,937 lines; original pinned ELF SHA256 `71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952`), plus R4.4 actual receiver dispatch `0x11ABC4C` at callsite `0x11AC6DC`. No new device trace, source extraction or APK needed. A method reading the original global roster is not necessarily a native inventory UI screen. NEVER label unknown sites by guessing.

## Native GameApi character source

Original accessor `0xDDA7F0`: `ADD X0,X0,#0xE0; RET`. It returns the **shared pointer-vector header**, not the list of backend-owned characters; each entry is a borrowed native character pointer, NOT an account grant. Native character +0x10 contains a local-owned ID (e.g. generated Kirito71); protected getter on character+0x18 yields catalogue master (Kirito11001); +0x70 is generated local level (Kirito70). Supabase backend-owned ID is a third namespace. Complete account ownership comes solely from authenticated `GET /v1/owned-profile`.

## Scoped source evidence, not unsupported screen labels

| Original RVA | What original disassembly actually establishes | Scene attribution / R5 status |
|---|---|---|
| `0x11218C0` | Global vector passed to `0xCB060C` local shallow-copy helper; local size subsequently used in formatting | Scene unresolved; do not substitute arbitrary inventory count. |
| `0x112C7DC` | Direct accessor; local protected getter `0xB2C9D0` at `0x112C800` | Scene unresolved. Field offset determines getter meaning. |
| `0x11A7F04` | Direct global roster reader within larger local routine | Scene unresolved. |
| `0x11A91FC` | Original copy `0x11A9208`, filter `0xFA14BC`, sorter `0xFA6208`, BLR `0x11A9254` vtable+0x740. | Paired selector-like routine, but R4.4 saw zero +0x740 calls. Do not claim same scene as +0x760. |
| `0x11AA35C` | Reads original begin/end into X21/X22; count computed by `SUB X8,X22,X21; ASR #3` `0x11AA3E8..F0` and written to a local temporary used in a formatting call. | Count consumer beyond this local path not completely established. Former R5 register override is **disabled**. |
| **`0x11AC684`** | Original shared header obtained; local copy `0x11AC690`, filter `0x11AC6BC`, sort `0x11AC6C8`, scoped virtual call `0x11AC6DC` vtable+0x760 with local vector x1, followed by local buffer free after return. | **Observed Member Selection** from R4.4 scene-marked actual runtime; virtual receiver target `0x11ABC4C` 5/5. Scoped R5 source-only owned-eligible filter exists, not yet Android-integrated. |
| `0x11B4C40` | Original direct accessor; nearby UI-associated reads/calls. | Scene unresolved; no authorization to classify as inventory. |
| `0x11B8D88` and `0x11B8E70` | Accessor/direct copy and protected getter near `0x11B8E94`; exact field offset/consumer matters. | Scene unresolved. |
| `0x11B9D94` | Another accessor into independent local pointer-vector copy via `0xCB060C`. | Scene unresolved. |
| `0x13B709C` | Loops shared original character pointers, reads protected value at char+0x290, master at char+0x18, applies candidate per-character function `0x13B75E0`, may append a 32-bit item into receiver+0x808 buffer. | Candidate source of derived UI filtering, **not** proven inventory/Town/Party. DO NOT globally change helper `0x13B75E0`. |
| `0x13B8930` | Iterates global original pointer list; checks protected char+0x40, master char+0x18 and value char+0x290; invokes `0x13B75E0`; constructs a row via `0x13B8BD0`, writes master at newly created row+0x4FC. | Candidate per-character row construction, scene unresolved; do not alter shared original source pointer/object or assume row+0x4FC is original character storage. |
| `0x13BA120` | Iterates original pointer list with native metadata test; reads master char+0x18 and protected char+0x290, calls `0x13B75E0`; creates row via `0x13B8BD0`, writes master to generated row+0x4FC. | Candidate per-character row construction, scene unresolved. Need exact UI receiver/ownership before a scoped change. |

## R5 release integration policy

- **Actually observed:** the one scoped Member Selection caller/receiver; one original authenticated v0.5a profile verifier; original roster getter; two candidate Level-text register sites `0x11AED34` and `0x11AF8D8`.
- **Not established:** actual Inventory, Town, Party, Character Detail and Favourite native screen entrypoint/renderer ownership and complete displayed counts; original playable Level1 native object hydration (as distinct from overwriting one Level label).
- **No permanent mutation allowed:** original shared GameApi+0xE0 vector, its 952 native object allocations, original char+0x70, original native save, or another account's Party. An eligible selector may legitimately be empty while account inventory has one owned Kirito.
- **User action bridge:** `client/r5_native_formation_intent.mjs` converts an *explicit*, current-epoch original native pointer/local ID selection into authenticated catalogue master IDs for the existing `planR5PartyChange` / `planR5FavoriteChange`. This pure adapter does not claim the actual Android confirm button is hooked and cannot dispatch requests itself. Backend write, when implemented, must go through current-credential `PUT`, expected revision, and a freshly authenticated same-account profile re-read; no automatic starter Kirito reset.
- **Release remains BLOCKED** until all character-facing native routes, authoritative count, playable level and real explicit Party/Favourite native events are implemented/validated. No signing, install, Scout or charged draws.

The above is a scoped source analysis only. Nothing in the supplied 1,937-line focused disassembly establishes a complete mapping from all native builders to the five user-facing scenes. A future integration must not invent one.
