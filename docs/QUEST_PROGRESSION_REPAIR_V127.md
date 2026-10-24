# Quest progression repair: V126 trace and V127 candidate

## Live failure and recovered completion

MuMu user 10 completed Horunka / Quest 1-1. The original result object had vtable RVA 0x21dca48, quest ID 1001001, difficulty 1, duration 1.600838 seconds and rank 1 (the screenshot showed S and all three bonus objectives). clear_user_exp, clear_character_exp and total_gold were zero. The backend still had zero story clear rows/receipts.

V126 added bounded diagnostics at existing completion hooks, without changing eligibility or awarding rewards. The 17:39:28–29 trace captured runtime stage 100100101 and saveSeen=true. Result arrived 666 ms after save with an available unlocked main-story cache, but postSaveClear1=false, so the old bridge rejected it. This is not evidence that Horunka was unfinished.

At the user's explicit request to save that completed run, the verified clear was recovered through the existing app-local durable story intent and authenticated Java worker. The recovery used one deterministic idempotency key, did not decrypt/expose credentials, and let the normal backend prerequisite/type/difficulty checks validate the request. Database readback confirms one Horunka battle clear with native stage 100100101 and exactly one receipt. MuMu's local authenticated progress cache confirms clearedQuestIds=[1001001], unlockedQuestIds=[1001001,1002001], missionUnlocked=false. The intent is a recovery of an observed real clear, not an invented tutorial-to-Horunka conversion. No reward grant was attached.

Existing-account party fingerprint remains a94906aa39950c37576a853003705d41. Existing BlueStacks clients were neither updated nor played. MuMu user 0 remains untouched. No formation selection/member write is part of this repair.

## Correct completion witness

The previous 0xd636ec hook intercepts a scalar store for clear_state in a different serializer. The actual quest/save serializer begins at 0xd6bdc8 and writes quest_clear at 0xd6bfe0, before dispatching save. The native key is located at 0x1b82bc7. Waiting for a later unrelated clear_state=1 therefore cannot reliably witness this offline save flow.

V127 records the actual serialized quest_clear and requires exactly 1, a captured stage ID, save dispatch, a nonnegative age no greater than 30 seconds, and a currently unlocked, not-yet-cleared main-story quest. Before journaling, it also checks the original cached Result object: correct vtable, matching quest and difficulty, finite positive duration and successful rank range. False/missing/other serialized values, stale saves, clock reversal, wrong results and give-up/failure rank values are rejected. The existing Java durable journal, same-key retries, server validator and cache refresh are retained. No flags, quests or rewards are force-completed by this code.

The boot builder hash-checks the original embedded story module before replacing its marked block with the reviewed bridge source. The native engine, Gadget loader and other installed splits remain unchanged.

## Validation and installed candidate

22 focused story/bridge checks pass, including an actual execution of the pure eligibility rule with the formerly rejected clear and negative cases. Result-reader fixtures reject mismatched identities/difficulties, non-success ranks, invalid times and cyclic trees. One pre-existing Windows line-ending-sensitive source assertion was normalized to LF so it checks startup behavior on either checkout format. The compiled startup/snapshot proofs also pass.

The native field boundary proof executes the actual AND/store-call instructions and confirms the scalar values passed to the original setter. It does not execute protected-value decoding or a full live quest save. See analysis/saomd240/quest-save-clear-field-v127.json and tools/verify_quest_save_clear_field.py.

V127 is installed only on MuMu user 10 with data preserved. Signed ARM SHA-256: 86a756d323a11964ed38417bb0b4c72978a3071e0d54a06faf22b44fc7d3b130. Base remains V118; bridge remains V125. The Quest 2-1 test confirmed serializedQuestClear=1, stage 100200102, saveSeen=true and backend eligibility=true, but the early cached-result guard remained pending. The user reported all chapters unlocked and no clear mark. Automatic Quest 2-1 persistence was not verified; V127 is superseded by V129 below.

## Whole-game scope and remaining work

The read-only whole-catalogue audit covers 6,096 bundled quests: 249 in main story, four tutorial-world entries and 5,843 event-world entries. The existing persistent main-story bridge covers 249 only. There are 4,367 quests with quest_appearance rows and 1,729 without them; absence must not be interpreted as unlocked. Event-specific visibility/prerequisites need their original path. Eighteen quests have explicit key conditions. Reward-group references resolve, but that does not recover RNG, multipliers, key payer/timing, EXP distribution or first-clear eligibility.

The requested remaining scope includes all quest progression, drops, earned keys, key-required quests, deterministic and bonus rewards, Mission/Claim All/Receive, Gift Box, original downloads/username/tutorial/free Scout, Town banners/shortcuts/Shop and the full multiplayer cycle. Only verified original rules may be enabled. Bonus-mission masters are still missing locally and in the imported source catalogue; no three-diamond award was inferred merely from the result screenshot. The broader quest-run mutation repository remains unrouted. Full rewards, missions, gifts and all-event progression are not restored by V127.

Whole-catalogue summary: analysis/saomd240/whole-quest-restoration-coverage.json. Reproduce the full report with tools/audit_quest_restoration_coverage.py; original build510 provenance and bundled build555 masters are explicitly separated.

## V128/V129 async response and chapter candidate

Save response consumer 0xe3cb60 reads API=[x0+8], success=byte[x1]. Result consumer 0xe3c86c reads API=[x0+8], Result*=pointer[x1], success=byte[x2]. V129 tracks pending saves per API and journals only after both successful save acknowledgement and matching successful Result. Either callback order is accepted. Failed saves, stale evidence, invalid results and superseded API entries cannot journal. Java's durable intent and backend validation remain the persistence path.

Chapter vector getter 0xdd2e40 returns rows whose byte +5 controls availability (0xdb326c to 0xdb3274). The offline branch at 0xdb34a4 to 0xdb34b4 enables the widget again. V129 projects availability from authenticated unlocked quests with an exact pinned quest.bin catalogue of 249 main-story quests in 39 chapters. Only boundary 0xdb34a8 is intercepted; global offline mode and event worlds are retained.

The cleared-quest callback did not run in V127. Before story chapter lookups, V129 projects authenticated clears into API+0x650 with the same original map helper 0xb386c8 and vector append helper 0xb2c308 used by callback 0xe28630. Main-story vectors are replaced idempotently; event chapter vectors are retained. This is a native cache projection, not a new clear, reward, tutorial flag, account reset or formation write. Per-difficulty quest-status/bonus objects are not yet fully reconstructed; trophy counts and chapter COMPLETE remain live verification targets.

V128 reached 300 frames but rejected its fingerprint because the startup adapter already hooked global offline predicate 0xba3f5c. No V128 progression hooks installed. V129 uses the specific chapter boundary instead. V129 bridge-ready and 300 forwarded frames are confirmed on MuMu user 10. Signed ARM SHA-256: 9406b7e472a3d9ddda470f2fd44b4e0665f4dd2ee5f39ae83f19e7aad1c07758. Base remains V118, compiled bridge V125. No BlueStacks update, credential extraction or account/formation reset occurred.

25 focused tests pass: async acknowledgement order, stale/failed evidence, matching result, exact story catalogue membership, idempotent native projection and preservation of unrelated vectors. tools/verify_story_progress_callbacks.py verifies all hook fingerprints, callback argument instructions, chapter byte, offline override, original map/vector call sites and catalogue/master agreement; see analysis/saomd240/story-progress-callbacks-v129.json. These checks do not establish live saving or UI completion. The user has been asked to inspect World Map and complete Quest 2-1 on MuMu, leaving the result open.

Next: inspect live callbacks, local journal/cache and authenticated database receipt; verify restart persistence and native per-difficulty presentation. Full rewards, earned keys, drops, Mission/Receive/Gift Box and all-event progression remain unfinished under the verified-original-rules constraint. Do not force clear flags or infer rewards from trophy counts.
