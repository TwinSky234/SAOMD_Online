# R5 R20 — K2: Original protected native Kirito Level1, only after original v0.5a verifier

Date: 2026-09-29 SGT. **Source-only engineering; K2 not signed/installed.** Existing working user-confirmed K1 must not be reinstalled or modified until a new separately authorised candidate is ready.

## New ORIGINAL ELF discovery (not a cosmetic Level overlay)

The user already supplied the ORIGINAL historical EU build555 `split_config.arm64_v8a.apk`. Independently extracted `lib/arm64-v8a/libcocos2dcpp.so`: SHA256 `71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952`, size 38,381,824 bytes. Independently disassembled these exact original bytes (AArch64):

| Native original RVA | Verified machine word | Instruction and significance |
|---|---|---|
| `0x12BE1EC` | `97e6c5d1` | BL `0xC6F930` — original DummyDriver computes starter Level70 (rarity cap+20). |
| `0x12BE1F0` | `2a0003e1` | MOV W1,W0 — level argument to genuine setter. |
| `0x12BE1F4` | `aa1903e0` | MOV X0,X25 — just-constructed original Kirito UserCharacter. |
| `0x12BE1F8` | `97e6c4c6` | BL **`0xC6F510`** — original, actual native Level setter. Return address `0x12BE1FC`. |
| `0xC6F520` | `9101c260` | ADD X0,X19,#0x70 — points at integrity-protected Level field, not a raw int. |
| `0xC6F524` | `97fb23ad` | BL **`0xB383D8`** — native protected integer writer. |
| `0xC6F52C` | `97fffec6` | BL **`0xC6F044`** — authentic native Level-dependent stat recomputation. |
| `0xC6F53C` | `17ffff21` | B **`0xC6F1C0`** — original finalization. |
| `0xB2D224` | `a9be4ff4` | Original protected Level getter entry; use on protected char+0x70 for readback. |
| `0x11AC684` | original BL target `0xDDA7F0` | Original Member Selection `GameApi+0xE0` character vector route, independently actually observed in successful Android K1 log and screen. |

`0xC6F044` itself reads actual protected level through `0xB2D224` and the original protected character master through `0xB2C9D0`, then calls original native stat computation; thus simply changing a UI text string or JSON `level` would NOT meet the goal.

## Minimal K2 source — authenticated 1star singleton only

K1's installed `client/r5_kirito_only_dummy_bootstrap_pilot.js` is SHA-pinned at **`9e249ea1d9de05f687241ee8d45e9d3212383b650e2fd6fbd5796ce9497f0a34`** and assembled byte-for-byte unchanged, not redesigned. Four more explicit pieces form a single Frida agent:

1. `client/r5_authenticated_snapshot_contract.mjs`: previously tested exact original v0.5a same-thread HTTPS-owned-profile validator (uses original verification success and live player identity; no duplicate request or credential logged).
2. `client/r5_original_v05a_bridge_source.js`: in-process original profile verifier bridge; its `current()` snapshots are invalidated across verification/account-generation changes.
3. `client/r5_k2_verified_starter_gate.mjs`: authorises K2 only if original bridge supplied a current complete *one-owned* profile with real Kirito master**11001**, rarity1, actual backend **Level1**, Party slot1 Kirito and valid original account/formation revision. If missing/incomplete, two-owned, Level2+ progression, wrong Party or stale, **no override**.
4. `client/r5_k2_native_starter_level_source.js`: at original call return `0x12BE1FC` and ONLY on genuine native local ID1+protected master11001, change original `W1=70` to authenticated `W1=1` **before** the game calls original `0xC6F510`. Check actual protected readback with original getter. If v0.5a verified profile isn't ready during initial K1 construction, intentionally preserve the tested Level70 and defer exactly one original setter call to the next independently observed `0x11AC684` original native Member Selection getter, in the game's actual synchronous native UI call (no timer, no Java-worker pointer write, no raw field write); require the original vector to contain precisely the true native Kirito localID1. Re-check same `epoch` and snapshot object immediately before invoking setter and afterwards. Only allow Level70→Level1; never undo legitimate new server Level2+ progress.

`tools/build_r5_k2_integrated_source.mjs` assembles the five individual source components and refuses changed K1 hashes, forbidden writes/Scout operations or unexpected exports. `tools/build_r5_k2_level1_pilot.py` reviews and optionally stages/signs ONE K2 ARM64 split only from **the actually installed signed K1 predecessor** SHA `af6a24925b07c5b9f96c2b15cf68b87bddb06333576176c3015ca329762f5413`; original signed v0.5a BASE SHA `9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b`, signing cert `1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`, original ELF and all other ZIP entries preserved byte-for-byte. **No install/ADB function exists in the builder.**

## Tests and acceptance boundary

- Pure gate regression: genuine singleton v0.5a Kirito1 versus missing/unverified, offline-952, party-mismatched, duplicates, newer Level2 and identity drift.
- Frida mock: exact original protected constructor call, native readback1; profile initially unavailable yields unchanged Level70 then original Member Selection native same-thread protected setter when current verified profile arrives; irrelevant setter sites untouched; modified original opcode disables K2 but K1 remains attached.
- Python K2 synthetic APK stage: all other original native/Gadget/config/manifest members preserved; previous signed SHA pinned.
- Actual signed K2 and real-device **NOT yet tested**. Tests prove mock/source semantics only. K2 needs separate fresh 5595 nine-split hash preflight and NEW explicit single-install authorisation. Do NOT install K2 automatically or delete current K1 account/save.

Required **future** Android log evidence: original K1 singleton still 954/1/953, verified `SAOMD_R5K2` original v0.5a profile bridge, plus either `original-constructor-native-level-readback-pass nativeLevel:1` or `deferred-original-protected-setter-native-level-readback-pass nativeLevel:1` after opening Member Selection. User should inspect real Party+Character Detail native LV1 and try a quest; no claim native Level1/gameplay PASS until screenshot and actual log prove it. If original v0.5a verification is not available, K2 intentionally remains at K1's Level70 rather than guessing/account-overwriting. **Dynamic earned Asuna/N-character native construction is NEXT after this genuine Level1 proof, not falsely included in K2.**
