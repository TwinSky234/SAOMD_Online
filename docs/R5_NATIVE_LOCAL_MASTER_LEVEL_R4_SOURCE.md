# SAOMD R5 R4 source checkpoint: CORRECT native local/master ID mapping + candidate native Level text return overlays
29 September 2026 SGT. **Source-only; never installed; no user action.** This checkpoint supersedes the old R5 Bridge R1 and scoped dual-view R2 native Frida SOURCE PILOTS; those pilot scripts are NOT fit to sign/install.

## Correctness bug found before installation

The earlier R5 Frida pilot's `parsePointerSpan()` treated `p.add(0x10).readU32()` as the **catalogue master ID**, so it attempted to match the authentic server-owned **Kirito master11001** against native **local-owned ID71** and could reject the true starter. Our already committed original source `client/native_player_state.js` unambiguously establishes:
```javascript
const localOwnedId = character.add(0x10).readS32();
const masterCharacterId = readMaster(character.add(0x18)); // original RVA 0xB2C9D0
const localGeneratedLevel = readLevel(character.add(0x70)); // original RVA 0xB2D224
```
Backend `inventory.native_id` (e.g., backend-owned integer68996) is a THIRD namespace. Never compare or convert these three by numeric coincidence. The old original receiver `0x11ABD04 LDR W22,[X8,#0x10]` similarly reads local ID and forwards it for lookup; it is not proof that W22 contains a catalogue master ID. **Do not install the previous R5 pilot/source ZIPs.** The existing live R4.4 read-only app never used these incomplete R5 scripts, hence neither game nor backend needed rollback.

## Actual new R5 source committed

- `client/r5_native_identity_contract.mjs`, commit `370c064b74b9a898a9695a4587387550c0b4d804`, tests `tests/test_r5_native_identity_contract.test.mjs` commit `8e0dcf4050b0e81cb7cf3523ac37e30c90eb3ab4`: requires complete original native scan with correct field provenance, global uniqueness of local-owned ID, catalogue master ID, pointer identity, complete same-account authenticated backend snapshot, and one native-model match per backend-owned catalogue master. Handles original 952 → one starter Kirito master11001/local71/server level1, and dynamic earned character master12001/local73/server level7. Missing later Scout native asset/model correctly blocks (hydration required).
- `client/r5_original_native_reader_source.js`, commit `b09e68e451c3dfe1301577e4c5ec6256e8f01f53`, updated to include pointerHandle compatibility and safer count hook at `049b26e2c9cc4d3ac0aeea32c94424cc8fa6bb1e`: actual SOURCE-only Frida helper. Scans original 8-byte object-pointer array with pinned `readMaster(pointer+0x18)`, verifies uniqueness, never reads master ID from local+0x10, returns both types explicitly and does no character/save/global roster writes.
- `client/r5_provenanced_dual_view.mjs` commit `d1eeeb84aa15eb060bbd2c8f614dc83900be2d9f`, corresponding test commit `5266de7e773c07f0dd65f0cf748a6dd6f763899c`: native eligible Member Selection is passed as *original pointer KEYS only*. The full native catalogue reader maps those keys to both local+master identities and the pre-existing backend-authenticated `r5_verified_dual_view` derives server-owned inventory N vs eligible selection M. One owned Kirito with zero eligible replacement choices is valid; Party membership does not erase inventory ownership.

## Two genuine original candidate Level1 display instruction sequences found inside user's ALREADY uploaded one-time 24KB original receiver neighbourhood

Disassembly proves that these adjacent scene row routines call the original native `readLevel(character+0x70)` and immediately forward returned W0 through `MOV W1,W0` to direct renderer setter `0x1020C84`:

| First detail candidate | Second detail candidate | Meaning |
|---|---|---|
| `0x11AED2C: ADD X0,X22,#0x70` | `0x11AF8D0: ADD X0,X25,#0x70` | Original level-field argument |
| `0x11AED30: BL 0xB2D224` | `0x11AF8D4: BL 0xB2D224` | Original level getter |
| `0x11AED34: MOV W1,W0` | `0x11AF8D8: MOV W1,W0` | **R5 candidate AFTER getter: override result X0/W0 register ONLY** |
| `0x11AED40: BL 0x1020C84` | `0x11AF8E4: BL 0x1020C84` | Direct original level text/value setter |

`r5_original_native_reader_source.js` pins SIX machine words around EACH candidate site from the original captured bytes, then conditionally overlays only the returned `x0` register with the server's character level on **exact same original object-pointer and local-ID match** in an already authenticated current owned-index. It NEVER overwrites original character +0x70 or the shared GameApi+0xE0 roster, so original generated Level70 remains internally untouched. These two source-only hooks are candidate row/detail UI fields, **not proof that all five user-visible native screens or battle stats use authoritative server Level1**. If exact original word mismatch, neither hook attaches. Frida runtime is untested.

## Safer count-only source change

The earlier R2 SOURCE count candidate hooked `0x11AA3E8 SUB X8,X22,X21` and rewrote **X22** (original vector end) to X21+8N. Even if it might be overwritten later, that is not the narrowest modification. R5 corrected candidate hooks `0x11AA3EC ASR X8,X8,#3` *AFTER* original SUB, assigns **X8=N*8** only after a complete fresh owner index/size check, lets the original ASR produce N and STUR persist the local count. Both original vector registers **X21 and X22 remain unchanged**. Runtime exact instruction-text guards required; this is only a candidate count scene, not proof every count screen has been covered. Commit `049b26e2c9cc4d3ac0aeea32c94424cc8fa6bb1e`, runtime mock test update `12682f835d57b0c5103db3de93a896a91d715d57`.

## Tests and release status

Local runnable source workspace `/mnt/data/SAOMD-R5-Native-Identity-Level-R4/` passes:
- Native identity contract nine tests;
- Native Frida source static safety five tests;
- Native Frida API mock-execution eight tests, including exact both Level sites, stale/false-pointer fail-closed behavior, and count-only scratch register protection;
- Provenance/dual-view composition five tests.
**Total 27/27 tests PASS, Node syntax PASS.** The four exact test files are committed, and CI workflow `.github/workflows/backend-tests.yml` commit `5c23ebda686fa2ca5499e46aad9be72e632f61ea` now runs them. An earlier GitHub Actions run on commit `1b5e6220c1a282bcc3b189fdeb91edd067176671` completed successfully; latest CI run is in progress at time of checkpoint, so do not claim it succeeded until checked.

## Remaining before the single user Android R5 test

This source code is **not yet** an integrated signed R5 APK: combine existing v0.5a same-thread original Java owner bridge, corrected native identity scan/dual-view/receiver filter, Level and count candidate hooks under all-five-scene fail-closed gate; ensure Party and Favourite user callback transport correctly calls previously validated authenticated backend API then re-fetches; prove missing original native model hydration for future legitimate Scouts. Original Count and Level site(s) must be attributable to the actual screens, not guessed; other roster/level paths must be covered so 952 never leaks. Produce a pinned build-only R5 delta for review, run fresh read-only emulator5595 nine-APK/hash preflight, obtain separate approval for ONE inherited update, then Android test. **NO new R4.x, repeat receiver extraction, BASE reupload, game uninstall, data-clear, live backend write or premature Scout.** Installed remains v0.5a BASE SHA9bdc... + R4.4 ARM64 SHA538f... untouched. User has elected NOT to download intermediate source-only ZIPs; all corrected code/test/docs are saved to their GitHub `codex/personal-backend`.
