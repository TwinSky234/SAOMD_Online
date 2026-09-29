# R5 R19 — FIRST REAL ANDROID K1 KIRITO-ONLY TEST: PASS

Date: 2026-09-29 SGT. Scope: `127.0.0.1:5595`, SAOMD EU package `com.bandainamcoent.saomdeu` build555, signed `v0.5a BASE + R5 K1 ARM64`, K1 signed ARM64 SHA256 `af6a24925b07c5b9f96c2b15cf68b87bddb06333576176c3015ca329762f5413`.

This document records **ACTUAL USER-SUPPLIED ANDROID RESULTS**, not source/mock predictions. User uploaded 3 screenshots (Town, Party, Edit Party/Member Selection) and the complete first-boot `SAOMD-R5K1-FirstBoot-20260929-204919.log` (27 lines). Evidence is a conversation attachment, not uploaded into GitHub; do not put its private Android logs/account into public docs. First previous successful installation with fresh seven-point device hash preflight/post-install byte verification was reported in PROJECT_STATE and must not be repeated.

## K1 original DummyDriver source objective: ACHIEVED

K1's original native master-lookup return override (only at caller return `0x12BE108`) lets **one genuine original one-star Kirito master 11001** be constructed, returns null for other sample-masters, and lets the original native DummyDriver's own missing-master skip branch advance without making other characters. This was NOT the uninstalled separate `infinity_used_ids.bin` candidate and did NOT modify the original full 955-master `character.bin`, protected native level, or save directly.

Actual first-boot Logcat evidence (same app PID 4558, original timestamps SGT):

- 20:49:27.637 `pilot-init`, stage `early`.
- 20:49:27.650 `filter-attached` with original master getter `0xb31cf4`, exact caller return `0x12be108`, expected 954 rows, master ID11001.
- 20:49:39.276 `dummy-construction-loop-complete`: `run:1, attempts:954, starter:1, skipped:953, forcedNull:951, alreadyMissing:2, exactOriginalSourceShape:true`. This exactly matches original static R17 predictions.
- Repeated original shared `GameApi+0xe0` character vector reads **ALL native count1/local ID1** at caller RVAs `0xe91590` (20:50:10.817), `0x11b4c40` (20:50:10.886), `0x11aa35c` (20:50:27.342), `0x11ac684` (20:50:27.430), and `0xdac434` (20:52:38.168). Each `oneKiritoExpected:true`.
- 20:53:51.550 **second** `dummy-construction-loop-complete` has same 954/1/953/951/2 exact shape, proving a further loader pass also remained limited to one actual master; not automatically evidence of a separate app-process relaunch.

Actual screenshot/functional evidence PROVIDED BY USER:

1. Town image: original Kirito correctly walks/displays in loaded Town, no visual regression reported.
2. Party image: Party1 contains the original one-star Kirito (visible LV70); other party slots `None Selected`.
3. Edit Party/Member Selection image: one Kirito card shown and footer **`Characters 1`**, no additional offline characters.
4. User independently played quests to ensure game mechanics still worked, reports **quests working correctly**. Do not claim systematic full quest regression suite or every unvisited game scene was formally verified.

**Conclusion within tested scope**: Native *constructor-level* source filtering works. Common original Party and Member Selection screens picked up native singleton roster automatically; no additional per-screen overlays needed for tested views. This confirms the user's proposed architectural direction rather than the earlier lengthy UI filter strategy. Preserve signed working K1 baseline; do not reinstall R4.4, no rollback/automatic retry, no need for repeated all-six-screen tracing.

**One unrelated/unsorted runtime observation**: At 20:49:28.385 app Logcat shows `AndroidRuntime FATAL EXCEPTION: growthbeat-thread`, `com.growthbeat.GrowthbeatException: Failed create HttpURLConnection`. Despite this legacy Growthbeat thread exception, same PID subsequently logged the successful roster pass/read counts, and user experienced functioning Town/Party/quest. Attribution to K1 is NOT established; track separately if it affects future boots. Keep this caveat visible.

## Actual remaining features — NEXT R5 K2, not yet done

- K1 intentionally retains **original DummyDriver gameplay Kirito Level70**. Next: make the genuine sole starter native object authoritative backend **Level1** through the original integrity-safe writer `0xC6F510` in correct constructed object context, not visual label masking, JSON `level` field or raw write to `char+0x70`. Preserve correct original one-star art, stat scaling and game quest behaviour.
- After genuine native starter Level1, implement N-character *dynamic source* rooted in authenticated registered backend inventory, using original full 955-master catalogue and original constructor/hydrator. Newly earned Asuna must APPEND, not restore 952 dummy items; backend Party1 and Favourite choices from current account must persist through restart without forcing Kirito back after later choices.
- Do NOT activate Scout/charged draws or modify backend inventory/saves at this stage.
- Any new signed K2 candidate requires independent source/mock validation, unchanged original BASE, signer and pinned actual current K1 ARM64 as predecessor, fresh 5595 READ-ONLY hash preflight, new specific user consent for ONE update. Current K1 on device is **working**; no user action needed until next candidate is actually prepared.

**Status**: `nativeOneKiritoStarterActuallyVerified:true`; `originalSharedNativeCountOneActuallyVerified:true`; `townPartyMemberSelectionActuallyVerified:true`; `questsReportedWorking:true`; `genuineBackendNativeKiritoLevelOne:false`; `dynamicBackendEarnedRoster:false`; `scoutEnabled:false`; `readyForAdditionalInstall:false`.
