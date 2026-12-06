# R5 R21 — K2 actual Android Level70 failure diagnosis; K2.1 corrective source

User ACTUALLY installed K2 signed ARM64 SHA256 `e6a6544e42d040b5c675efcef4b3bb96aff57387cb4dff65395f790e24f5403e` on BlueStacks `127.0.0.1:5595`, preserving v0.5a BASE and nine build555 splits. Actual first-boot `SAOMD-R5K2-FirstBoot-20260929-212618.log` and screenshot show **Kirito STILL LEVEL70**. Explicit original K1 source filter remains fully successful and shared original native vector is ONE Kirito localID1. No 952 came back; no first real Level1 yet. DO NOT represent K2 as Level1 success.

K2 first-boot same PID6390 chronological:
- 21:26:31.322 `SAOMD_R5K2 original-v05a-bridge-unavailable`.
- 21:26:31.323 `SAOMD_R5K1 pilot-init`.
- 21:26:31.335 `SAOMD_R5K1 filter-attached`.
- 21:26:31.340 `SAOMD_R5K2 k2-native-hook-unavailable`.
- 21:26:44.089 `SAOMD_R5K1 dummy-construction-loop-complete` `attempts954 starter1 skipped953 forcedNull951 alreadyMissing2 exactOriginalSourceShape:true`.
- 21:26:52+ and 21:27:52+ `shared-original-character-vector-read count1 localId1 oneKiritoExpected:true` including real Party/Member Selection getter `0x11AC684`.
- Repeated legacy Growthbeat `Failed create HttpURLConnection` present in BOTH earlier K1 and K2; not evidence of new K2 cause.

## Confirmed static native-hook defect (independently matches observed log ordering)

K2's `pinOriginal` compared original RAW instructions `[0xDDA7F0,0x91038000]` and `[0xDDA7F4,0xD65F03C0]` **after** K1 installed its valid Frida `Interceptor.attach(base+0xDDA7F0)` hook in `k1Init`. Instrumented instruction bytes must NOT equal original raw bytes. K1 itself ALREADY verifies both instructions in `guardOriginal` *before* its hook. Thus K2 retesting the live prologue falsely aborts K2's entire native setter installation. Fix commit `c02f5d2d`: remove K2 duplicate accessor-entry opcode proof, preserve strict original protected-setter proof and untouched direct `0x11AC684 BL -> 0xDDA7F0` proof. Add regression mocked authentic K1 interceptor patched prologue to `tests/test_r5_k2_native_level_mock.test.cjs` commit `348445b5`. This is a **source proven race**, not a reason to change original binary or remove K1.

## Java bridge defect (high-confidence, exact thrown reason previously suppressed)

The K2 agent is autonomous `Frida Gadget interaction:script`, not Frida REPL or frida-trace; it concatenated raw source referencing global `Java.perform()` but did NOT import/include `frida-java-bridge`. Original `armBridge` was invoked first, synchronously at early boot before K1. Its bridge `install` fails closed synchronously if `typeof Java==='undefined'` or `Java.perform` missing; the log swallowed reason. Official Frida 17 documentation says Java bridge is NOT implicitly bundled in standalone scripts and must be explicitly `import Java from 'frida-java-bridge'` then compiled by `frida-compile`: https://frida.re/docs/bridges/ . This is the expected cause (actual log didn't output exception details, so don't pretend the precise runtime reason was measured). 

K2.1 includes standalone ESM source tool `tools/build_r5_k21_source.mjs`: raw installed K1 original JS SHA pinned `9e249ea1d9de05f687241ee8d45e9d3212383b650e2fd6fbd5796ce9497f0a34`, existing v0.5a validator/bridge, patched K2 original setter code plus explicit `import Java from 'frida-java-bridge'`. CI pins `frida-java-bridge@7.0.13` and `frida-compile@16.4.1` to turn that into a single STANDALONE Gadget script. The compiled source artifact, not unresolved raw ESM import, is the only permitted K2.1 ARM64 Gadget replacement. Updated original Java bridge source `client/r5_original_v05a_bridge_source.js` catches otherwise asynchronous Java.perform callback/class-loader failures and logs a safe generic code rather than raw Java exception/account info. K2 source logs safe discriminated codes for failures, no pointer, credential, account, profile or URL.

`tools/build_r5_k21_level1_pilot.py` uses **only CI-compiled, SHA-attested Java-bundled standalone agent** in a new source overlay; still inherits exact signed K1 BASE/ARM64 original source and original ELF/certificate, modifies ONE embedded JS Gadget entry only, no ADB/install/uninstall/backend/Scout/saves. Existing installed K2 SHA `e6a6544e...` remains untouched unless the user later approves fresh K2.1 install. No source/test/CI success is genuine Android Level1 acceptance.

## Real acceptance after signed build & separate explicit authorization

1. K1 native roster remains one real Kirito 11001 local ID1; `Characters 1`.
2. K2.1 emitted `original-v05a-verifier-bridge-armed` (or explicit `original-v05a-bridge-java-class-hooks-unavailable` requiring further investigation). Verify original v0.5a verifier genuinely executes and returns current one-owner Level1 profile; no assumed Level.
3. K2.1 emitted `k2-native-protected-level-hook-armed` after K1 `filter-attached`, no duplicate getter opcode error.
4. Only if original v0.5a verified current authoritative profile Level1: `original-constructor-native-level-readback-pass nativeLevel:1` OR the original 0x11AC684 Member Selection deferred setter `deferred-original-protected-setter-native-level-readback-pass nativeLevel:1`.
5. User screenshot Party + Character Detail displays actual Level1, stat recalc; enter quest and report gameplay. If backend verifier genuinely does not produce current snapshot, remain Level70 rather than forcing Level1. NO unsanctioned raw protected field write and no false success.

**Status until device proof:** K2.1 is an uninstalled fix proposal; K2 actual on 5595 remains K1 singleton + LV70. No reason to change nine-split account save, reset registered player or repeat all previous K1 testing.
