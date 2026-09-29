# SAOMD R5 K1 — ONE original Kirito in DummyDriver (first actual native-roster test)

Date: 29 September 2026 SGT. User requested specifically: **make Kirito the only initial character and observe whether Town, Party, Member Selection and Character Detail also reduce to Kirito.** This is intentionally a smaller EXPERIMENT than complete R5 dynamic inventory, Level1 hydration or Scout. No emulator/ADB/backend/save operations were made during source development.

## Source-level connection (not merely JSON preview)

Exact ORIGINAL build555 ARM64 source, independently disassembled from original full ELF SHA256 `71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952`, has a narrow existing skip path:

```
0x12BE088 MOV W1,#1           // original DummyDriver selects type=1 character IDs
0x12BE104 BL 0xB31CF4        // original character master lookup; W1=master ID
0x12BE108 MOV X26,X0         // result from original lookup
0x12BE10C CBZ X26,0x12BEC38 // missing master -> original advance WITHOUT constructing
...
0x12BEC30 ADD W8,W8,#1      // local/native owned ID advances only after construction
0x12BEC38 ADD X21,X21,#4    // source iteration advance
```

The new standalone embedded Gadget pilot `client/r5_kirito_only_dummy_bootstrap_pilot.js` hooks only the actual original master lookup at `0xB31CF4`, **and only when its exact return address is `0x12BE108`**. The real original 1-star catalogue master **Kirito11001** passes with its original pointer. All other successful offline sample-master lookup results return NULL from the narrow hook. The original game's own `CBZ` takes the existing missing-master skip; no global vector/header direct modification, missing spoofed character catalogue, raw protected level write, manual object freeing, HTTP or Scout call. Every required original opcode, BL call target, module size and 21 original global getter caller opcodes are pinned before hooks attach. If one is unexpected, the pilot refuses to attach.

From the already verified `infinity_used_ids.bin`, **954** type=1 source rows consisted of 1 Kirito + 953 non-Kirito rows. Two of those other rows already refer to missing original masters, so genuine expected diagnostic is `attempts=954,starter=1,skipped=953,forcedNull=951,alreadyMissing=2,exactOriginalSourceShape=true`. This is a **source-pilot expectation**; only actual Android capture can establish runtime outcome.

The pilot also observes the ORIGINAL `GameApi+0xE0` character std::vector read through all 21 verified original direct `0xDDA7F0` callers. Once a complete valid construction pass has occurred, it logs one bounded count per caller as `shared-original-character-vector-read`: expected `globalNativeCount:1,firstLocalId:1,oneKiritoExpected:true`. Caller `0x11AC684` was previously associated with real Member Selection; a roster getter count does NOT by itself verify the actual rendered Party/Town/UI. If a screen uses a distinct list, observe the visual outcome instead of treating this count as proof.

**K1 deliberately does NOT change Level:** original DummyDriver still constructs Kirito at level **70**. We first establish that ONE real native object propagates to the game screens. Only if K1 works should follow-up use the original protected Level setter `0xC6F510` with a genuine authenticated server Level1 and then append backend-earned original `UserCharacter` objects. Keep original full 955-master `character.bin` untouched. The R17 slim asset candidate remains separate source work and is NOT required for this runtime experiment.

## Safe build-only connection to the working signed R4.4

`tools/build_r5_kirito_only_pilot.py` produces at most ONE new signed ARM64 SPLIT containing this K1 script. It requires the exact old **signed v0.5a BASE SHA256 9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b**, **currently installed signed R4.4 ARM64 predecessor SHA256 538f2a792e7119919928d305c7a928401bcf5eceb53b2212dadbbd5dc4f3a3a1**, and the ORIGINAL signing identity **1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953**. It finds the exact old R4.4 agent by previous known source SHA **9ec608fa1fa1d0460c70cf0ea6ff039fa7b009ff873adecbf8af21f9fe827866**, retains original native ELF/Gadget/config/manifest and all other ZIP entries byte-for-byte; only this script changes and the same signer resigns it. Uses old pinned local Bridge-Test builder helpers and `C:\\SAOMD-Bridge-Build\\dependencies\\signer.jar`. No source stage, signing step, review or CI calls ADB or installs any APK. It produces a JSON manifest with the exact candidate hash.

CI contains five Frida mock tests plus Python builder safety tests. Their PASS is SOURCE/MOCK proof, not live-game acceptance. One downloadable source-only overlay ZIP can be built in GitHub Actions after the tests pass; it contains no full game APK, account token or private signer.

## One real Android acceptance test — ONLY after later approval

Never assume this pilot is hot-injectable after the current 952 objects have already been constructed. It must be embedded and active at a **new full app-process boot** before original DummyDriver loader runs. Once a signed new candidate exists, first obtain a read-only baseline from `127.0.0.1:5595`: original package build555 and nine split paths, original v0.5a BASE and R4.4 ARM64 SHA hashes, signer and new candidate hash. Request the user's **new explicit approval** for precisely ONE inherited ARM64-only update. No previous R4 permission carries forward, and no automatic retry/downgrade/uninstall/data-clear is allowed. Prefer a disposable clone/test environment if available because the original game may independently persist state during its own startup.

After one separately authorised install and NEW full app-process boot, capture the `SAOMD_R5K1` Logcat events and actual screenshots in this order:

1. **Town:** record visible character and whether any additional owned characters appear.
2. **Party:** check character thumbnail, available character count, current Party1 member.
3. **Member Selection:** does the original game show JUST Kirito and count1, not old 952?
4. **Character Detail:** inspect actual Kirito artwork, original 1-star identity and the existing DummyDriver **Level70** (Level1 remains subsequent work).
5. Return to Town, relaunch once if safe, and inspect persistence/any unexpected fallback.

If Logcat shows `pilot-unavailable`, `completedRun:null`, invalid `exactOriginalSourceShape`, no `globalNativeCount:1`, a blank Party, or a screen still showing unrelated offline characters, that is **an actionable test result**, not a claim K1 succeeded. Upload/screenshots/Logcat are necessary; no emulator was controlled by the GitHub connector here.

**Current state:** source connected, signed candidate NOT locally built (the pinned signed R4.4 APK and signer are on user's Windows PC), ZERO emulator interaction, no live visual confirmation, no APK installed, backend and Scout OFF. `readyForUserApkInstall:false` until actual build/preflight/new approval.
