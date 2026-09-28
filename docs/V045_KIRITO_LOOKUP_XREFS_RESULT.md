# v0.4.5 focused Kirito lookup: actual executable static XREF results

2026-09-29 SGT. **User-uploaded source**: `SAOMD-v0.4.5-Kirito-Lookup-Xrefs.txt` (ChatGPT file marker `turn476file0`, 603 lines). The signed local v0.4.4 ARM64 package and the original `libcocos2dcpp.so` passed exact native hash/instruction checks in the user's local tool. This was a LOCAL static analysis; no APK/BlueStacks/server mutation. Existing live device is original 127.0.0.1:5595 running read-only v0.4.5. User already confirmed Town, Party, Member Selection displayed normally.

## What the dedicated Kirito function ACTUALLY does

At exact native RVA `0xe9157c..0xe9167c`:

- `GameApi factory +0xdce210` → accessor `+0xdda7f0` which is **`add x0,x0,#0xe0; ret`**: start/end of original generated character pointer vector at GameApi+0xe0.
- Iterates that vector searching for **hardcoded master ID 0x2AF9 = 11001** using native getter `+0xb2c9d0` on each `character+0x18`. When found, reads generated Kirito's character level from `character+0x70` using getter `+0xb2d224`. The v045 live burst saw 71 getter calls (1 Kirito/70 other) at return site `0xe915b0` because Kirito occurs after 70 preceding entries; this is NOT Party membership count.
- Next reads another field of the selected character at offset +0x8, a second native getter call at `character+0x268`, and `+0xc6f930`; compares its result against the first read Kirito level. Semantics of these character fields and `+0xc6f930` are NOT yet verified, so don't label it a specific upgrade/quest condition.
- If the comparison satisfies its branch, retrieves a distinct vector at **GameApi+0xc8** through `+0xdda7f8` (independent of character vec), looks for object integer **0xBB9 = 3001**, calls protected getter `+0xb2d224` on that object's +0x8 and requires nonzero. Returns 1 if all checks pass; otherwise returns 0.
- Thus this is a boolean **feature/prerequisite gate involving Kirito progress plus another 3001 object**, not a general Party-owned roster enumerator and certainly NOT the correct place to permanently force starter Kirito into slot1 or favourite.

## Direct executable XREFs to `0xe9157c` (exactly THREE direct B/BL hits in ELF executable segments)

1. `0xcb7c6c`: calls native release/check helper `+0xdeffb4` with `w1=#0xB` (11), and calls `0xe9157c`; its true/false result is tested by `tbz`. Further calls at `0xe90530` etc. Exact feature meaning unverified.
2. `0xe894d0`: within conditional routine after `w1=#0x13` (19) and calls to `+0xe8f2e4`/`+0xe90530`; uses `tbz` of Kirito gate result to choose next branch. Exact feature/scene unverified.
3. `0xe8b5a0`: conditionally invokes Kirito gate after `+0xdeffb4` and `+0xe90530`, tests returned bit before another release/check path with 11 and 12.

These conditional callers support **feature availability/prerequisite** rather than a general Party list. An XREF time-correlated with Party-B cannot establish which UI owns it. Direct executable branch scan does not see BLR/vtables/registered callbacks.

## Other important finding: GameApi character-vector has many readers

`+0xdda7f0` is called directly by **21 executable B/BL locations**. Examples:
- `0xb5853c` and `0xb59460` iterate pointers and use protected getter with `char+0x40`.
- `0xda8cc4` iterates pointer vector with native member reads/writes in its own routine.
- `0xe90df0` also scans the entire vector with explicit master11001.
- Several `0x11218c0`, `0x11a7f04`, `0x11b4c40`, `0x13b709c` callers use it for UI-related object construction/iteration (precise scene attribution remains unverified).

**Do not splice/delete 951 generated native pointers, globally rewrite `+0xb2c9d0`, redirect `+0xdda7f0`, or inherit the DummyDriver's generated character level70 into a newly registered player.** It could break retained Town/Party/equipment references and unrelated native routines.

## Product contract correction: starter-only, editable party

Per explicit user clarification, each registered new player gets exactly ONE initial free 1★ [The Swordsman] Kirito master11001 **character level1**, initially in party slot1 and default favourite. The grant happens once; the player may later acquire others, swap Kirito out of active party, choose any owned favourite, keep Kirito in inventory and retain those choices through game relaunch/player-code updates. The source trigger `saomd.initialize_registered_starter` was earlier shown to run on player-code UPDATE; add durable one-time grant marker/gate before editable party API is enabled, avoiding reseeding an intentionally empty slot1. Future client must be driven by authenticated `GET /v1/owned-profile`, not the Kirito-specific boolean native gate. Registered backend user currently owns one Kirito and rank1; manual TwinSky234 historical roster parked untouched.

## Phase decision

Enough has been learned to **STOP following Kirito-specific gate as the main route to ownership filtering**. Focus source-only effort next on:
1. Defining persistent one-time registration grant, a server-owned dynamic Party/Favourite contract and regression coverage (no need to install another Frida-only build now).
2. Android Java authenticated read of complete `GET /v1/owned-profile` and fail-closed identity/ownership check (existing Java v0.4 currently only reads `/v1/me` plus old `/v1/player-state`).
3. Distinguishing UI-owned-list construction from global native model/cache references before any actual v0.5 UI filter; pilot with current Kirito-only owned profile because it owns only 1, but general implementation MUST also work with multiple later-owned characters, user-selected Party/Favourite.
4. Guarded in-place single-ARM64 update on original 5595 **only once a safe, tested v0.5 integration path exists**. Preserve eight inherited splits/keystore/recorded main backend identity; Scout/charged draws off until ownership integration is end-to-end tested.

The current uploaded report is complete for this scoped static drilldown; it does not establish a safe native mutation point by itself.
