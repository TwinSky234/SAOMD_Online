# Free tutorial Scout reconstruction V121–V123

24 October 2026. Experimental MuMu Android user 10 only. Existing BlueStacks clients and formations are outside this test.

## Rules authorized for this reconstruction

One free single draw for a newly registered account whose only owned character is starter 11001. Guaranteed rarity 5, equal odds across the seven entries in `catalog/tutorial_starter_approximate_v1.json`. This is an approximate private-server roster, not a claim about the original banner membership or rates. Four-star units are excluded from this guarantee.

## Integrated components

- Additive `saomd-tutorial-scout` Edge Function: authenticated `/catalog` and `/claim`, using the existing app credential hash. No credential is exposed to JavaScript or native result data. The function performs its own authentication; its platform JWT check is disabled consistently with the existing private credential endpoints.
- New private `saomd.tutorial_scout_claims` table, RLS enabled, with all public/anon/authenticated table privileges revoked. A player row lock serializes claims; the player UUID is the receipt primary key. A retry returns the saved character/claim rather than rolling or inserting again. Inventory acquisition and receipt commit in one transaction. No wallet UPDATE, formation change, or party-slot change occurs.
- First-login Java support schedules a bounded HTTPS worker and validates that the response belongs to its already bound isolated account. It reads credentials only through the existing private gateway. On a claim it fetches the authenticated owned profile and persists the existing owned cache. Responses return through the original Cocos GL queue.
- The native bridge binds the Java worker method only for an eligible fresh-player ledger. No JavaScript render-loop polling is added. Tutorial list request type 4 and draw route 4 use the separate free handler; regular paid Scout continues on its previous path.
- The original native banner parser accepts only the narrowly scoped tutorial 4005/type 4/one zero-price option when the fresh tutorial handler is enabled. Character delivery uses the existing compact identity hydrator and original Scout result event, with compact starter ID 1 and new character ID 2. The original banner, acquisition result and party-edit guide have now executed live; final tutorial continuation remains blocked as detailed below.

## Runtime findings and installed state

V118 booted and traversed the tutorial, then crashed in the translated Gadget runtime on GLThread 414 at 14:55:08, fault address 0x2. No tutorial claim existed. The new native response callback had been constructed lazily inside the Scout callback. V120 moved callback construction to startup. Its startup log confirmed binding, and at 15:03:33 its original GL thread successfully scheduled the Java worker and received the authenticated tutorial catalogue. No corresponding V118-style crash occurred in that observed call.

V120 still displayed a blank page because the historical image router accepted only `/sdcard/...` image paths, rejecting the verified tutorial PNG in the isolated private download root. V121 adds an exception limited to eligible tutorial ID 4005 and the exact `/data/user/<number>/com.bandainamcoent.saomdeu/files/download/images/lottery/image_lottery_tutorial_4005_s.png` path. Arbitrary private paths, traversal, other IDs and other filenames remain rejected.

**V121 is installed on MuMu user 10, with V118 Java support. The original banner rendered and one free claim delivered master 25002, [Wish Granter] Yuuki, rarity 5 / level 1, with zero diamond cost.** At 15:13:34 the authenticated inventory and native ownership readback both contained the starter and the acquired character. The original result callback returned, and skipping its placeholder animation opened the original tutorial party-edit guide with Yuuki visible. The animation displayed a grey dummy placeholder; original acquisition art is not established.

Pressing Done at 15:15:04 crashed at engine RVA 0xb2d2a0, reached from 0x12bc708. The original scoped character lookup 0xdddfa8 returned null for the second local character before the caller attempted a protected-level read at null+0x70. This is a character ownership/session lookup failure; it does not establish a quest-clear response or justify switching formation. Its precise cause remains unresolved. After restart, MuMu returned to Name Entry. The claim is durable and remains exactly one; no second grant or forced completion was performed. Updating the script still requires restarting the app, and the unfinished startup completion handoff repeats Name Entry/tutorial. No clear-data, account deletion, account-cap change or forced completion was used.

Signed base SHA-256: `9d834f9fe921e0ddeeea44ccd09a282bba45668a49ce241855c77c00c49d3b1c`.
Signed ARM SHA-256: `cc88094b4d4c289efd61a032997c23ecf899e45263a3baca11b451696fc2591a`.
Native bridge SHA-256: `93e38f478c5be870fb172825ee1be22f8bc8807b8a29c70e823bace8d3628e7a`.
The native game engine, Gadget loader, and all five other installed splits are preserved. Only observer support DEX, boot script and tick bridge changed; the original tutorial PNG was staged separately in the test profile's resource directory.

## Validation and limits

Focused tests cover exact claim payload restrictions, unbiased equal sampling, separate tutorial versus paid routing, fresh-account refusal, callback construction at boot, exact private image-path restrictions, and the compiled native startup gates. APK signature/alignment checks passed. Live unauthenticated GET/POST requests were both rejected with HTTP 401. Database metadata confirms RLS enabled and no client table access. The security advisor's no-policy INFO is intentional for this server-only claim table.

The backend character catalogue independently confirms all seven selected IDs have rarity 5. Party-slot fingerprint before the test was `fa33b0dff628f8c58642defc2d63f614`. No existing account, wallet, selected formation or party-member write is part of this integration. The server acquisition and immediate original native ownership readback passed. Tutorial completion, restart persistence and a playable new-player continuation have not passed. The existing-account party fingerprint excluding the isolated claim player remained `a94906aa39950c37576a853003705d41` before the party-confirmation attempt.

Source: `client/experimental/tutorial_scout.js`, `client/experimental/first_login_mode.c`, `android/java/org/cocos2dx/lib/SaomdOriginalFirstLogin.java`, and `supabase/functions/saomd-tutorial-scout/`. Local signed artifacts and private logs remain outside Git under `outputs/mumu-first-login-v118`, `v120`, `v121`. V119 was an unchanged build artifact and was never installed.


## Quest progression reference and remaining handoff

The user confirmed the completed fight was the opening Asuna training fight, then supplied original-online reference screenshots showing Chapter 1 complete at 3/3, Chapter 2 Beater unlocked, and Mission available after Quest 2-1. These references establish the requested onboarding outcome. They correct an earlier overly categorical explanation that training could never contribute to Chapter 1: the tutorial completion handoff must be checked before drawing that conclusion. The Chapter card's 3/3 counter is not evidence of three separate quest IDs.

The checked build555 appearance data requires quest 1001001 (Horunka) for quest 1002001 (To Tolbana). The existing server rule unlocks Mission after 1002001. The isolated player currently has zero saved main-story clears. No actual Horunka clear callback has been captured, and the tutorial-to-main-story completion handoff is not integrated. Do not fabricate a battle receipt to bridge this gap.

Static follow-up located the original end-of-intro path: dispatcher 0xe90b44 step 7 calls 0xe90374, which submits tutorial/clear through 0xdeea58 with tutorial type and terminal step (type 1 maps to step 8). Its original success listener is 0xe8f7e8. The success branch calls 0xfc5670(type,true) and emits the original success-clear event. The data lookup before marking completion resolves `clear_tutorial_{}_eu`, an Adjust analytics token. It must not be misinterpreted as a script granting quest progress. The retired server-side tutorial-to-quest transition still needs verification and integration. The compiled mode gate already reads the native tutorial-clear flag for eligible fresh accounts, but its Java ledger has no connected verified completion notification.

The screenshot's three missions match the bundled mission/reward tables exactly: mission 101 Log in once -> reward group 940105 -> Memory Diamond x5; mission 801 Scout 1 character -> 940101 -> Memory Diamond x1; mission 1001 Complete chapter 1 -> 9402101 -> reward type 101 / ID 101, The World of Swords. Current saomd-api has no mission-claim endpoint. Correct restoration therefore needs saved onboarding/story state, native list projection, per-objective progress and idempotent reward claims; enabling the Mission icon alone is insufficient. No new mission rewards or quest clears were written during this audit.

A final read-only check still found one tutorial claim and the existing-account party fingerprint `a94906aa39950c37576a853003705d41`, matching the earlier baseline. No further emulator update was installed for this audit.


## V122 party-reader repair and V123 receipt replay

V122 reuses the already installed formation-reader hook to call the fresh tutorial handler before normalizing the returned native record. That handler requires the authenticated delivered two-character plan and the exact same GameApi pointer; existing profiles, absent claims and other API instances are rejected. It reuses the existing original-constructor hydrator and independently revalidates native ownership, without selecting a formation or writing party fields. No new global getter, frame callback or native engine patch was added. The pinned boot builder applies the same narrow change to the embedded formation module.

Live V122 passed frame 300. At 15:47:53 it replayed the one saved Yuuki result, and between 15:48:03–19 the original party reads repeatedly revalidated two owners. No corresponding V121 null-character fatal was present in that captured run. The user reported proceeding to an equipment screen and then being directed back to Scout. A bounded read-only native-memory check found current tutorial type 3 and two owned characters; the local session still used dummy owner 1, so this run does not establish a database-ID mismatch.

The second Scout attempt received the saved server response, but the process-wide claim-ID guard swallowed its result event. V123 keys native presentation by claim ID plus original catalogue/guide generation: the same guide cannot receive duplicate presentation, while a newly entered guide can receive the same authenticated saved result. Server acquisition remains exactly-once. A fixture covers first delivery, duplicate suppression and delivery to a new guide; this is not proof of live tutorial completion.

V123 ARM split is installed on MuMu user 10 with data retained and passed frame 300. SHA-256: `0866beeb3a7411e7bc46e8b5f00ef47f6bbeb7232b12822e372aa35851caa1a6`. It retains V118 Java base and the V120 compiled bridge. The follow-up guide test is pending. No BlueStacks update, new account, quest clear, mission grant or formation selection was performed.

## Original reference requirements retained

- Tutorial/story completion must lead to the original Chapter 1 completed state and Chapter 2 guide at the correct original stage. The screenshots are the requested outcome, not proof that the early Asuna demonstration alone should directly write a Horunka battle receipt.
- Completing Quest 2-1 unlocks Mission. Completed objectives must be claimable; Claim All must show the native Receive summary (the reference combines 5+1 diamonds and the chapter title).
- Gift Box is a separate pending-gift flow with item descriptions, expiry, single/bulk claims and its own receipt/idempotency requirements. The reference's bonus-mission gifts must not be manufactured as new unearned gifts.
- The original hash-verified town_object_button.bin confirms IDs 1 Quest/Depart, 2 Co-op Quest Board/View and 3 Scout/Enter. It also contains five later destinations (base, training, Diamond Shop, blacksmith, Weapon Shop), so restoring the first three is not evidence that all Town interactions are restored. Original visibility and release gates still need tracing.

[Read-only original evidence](../analysis/saomd240/tutorial-progress-missions-v123.json) is reproducible with tools/audit_tutorial_progress_missions.py. Mission and reward values are from bundled build555 tables; Town button bytes were independently matched to the actual build510 APK manifest. The original mission/reward masters remain absent from that APK. Native response schemas, mission/gift services and shortcut behavior are not certified by their strings or artwork.


## Verification at the V123 checkpoint

49 focused JavaScript tests and six Python startup/master-contract tests passed. The compiled native gate proof and signed APK alignment/signature verification passed. The additional native banner and formation-runtime suite passed eight of ten checks; its two source-text/M8-builder assertions also fail against unchanged HEAD (the first expects a registry.translate spelling where the source uses r.translate, the other assumes an obsolete builder ordering string). They were reproduced against HEAD and left unchanged rather than weakening unrelated assertions. Runtime fixture results do not establish a live guide completion.


## V124: completed tutorial rows lost on return to Town

The live V123 Party screen was the original character/equipment overview, with Kirito saying “I should equip new weapons when I find them” and the guide pointing to Town. It was not the separate equipment-lottery screen. Before following that prompt, read-only native AppDefault inspection found current tutorial type 7, type 3 cleared / step 1, and type 7 cleared / step 3. After tapping Town, the same process reported all 19 tutorial flags false and all steps zero, and restarted the Scout guide. This establishes an actual state reset rather than an additional undelivered reward.

Pinned build555 DummyDriver fetchTutorialAll initializes its response vector at 0x12c7f7c/0x12c7f80 inside the loop over tutorial types 1–19. Each iteration discards the preceding accumulated rows; the eventual callback only sees the last iteration. TutorialLogic's original response consumer at 0xe900b8 first resets every cached tutorial state, then restores only the response's rows. Consequently completed types 3 and 7 disappear on the next fetch. The offline client's normally bypassed tutorials exposed this producer defect when enabled.

V124 initializes that response vector once, on iteration 1, for authenticated fresh profiles with their private resource root published. Every other profile retains the original initialization behavior. The patch does not write a tutorial clear flag, select a formation, invent a quest completion, or deliver another Scout reward. The original response constructors, callback, state consumer and preference flush remain responsible for progression. The callsite wrapper preserves x0–x18, LR and NZCV and leaves callee-saved registers intact; its compiled helper is checked to contain no SIMD instructions or external calls.

The compiled CPU fixture covers 12 eligibility/iteration cases and checks integer-register, SP, LR and NZCV preservation. A simulated append boundary demonstrates that completed rows 3 and 7 survive to delivery instead of being discarded. That boundary is a fixture, not execution of the original C++ container constructor or a live tutorial completion. Existing native startup/asset CPU checks and eight focused Scout tests also pass. V124 is installed only on MuMu user 10 with data and the other splits retained. Signed ARM SHA-256: `c16e22a56994570bd8c23d9fbd0f2ec80bb073bcac9db5c4fe99b7f7cb6d7b51`; bridge SHA-256: `cda8fc1c3c1c23a0a34f7508c7e38b8cf9c690bab1d069a267d704a5bbd38747`. Live return-to-Town verification is pending.

The original build510 ARMv7 eight-step introduction was also executed in an isolated CPU fixture. Its stage/event dispatch sequence matches the bundled build555 sequence; version difference alone does not explain this loop. See `analysis/saomd240/original-build510-intro-sequence-v123.json` and `tools/verify_build510_intro_sequence.py`. Menu event target numbers are not independently verified screen names.


## V125: empty Town profile snapshot also resets completed guides

The user reported V124 still repeated Scout, and clarified the crash occurred only after pressing Scout again following the return to Town. The 17:02:38 result callback returned; the 17:03:07 fatal was inside Gadget on recreated GLThread 478. The process was closed when diagnostics were collected. Restart readback found all tutorial preferences zero again. Do not describe V124 as a successful live repair or treat that fatal as occurring on the first Scout.

There is a second consumer entry: the original GameApi profile callback at 0xe3957c clears the TutorialLogic row map (0xe8ebc0), imports response rows through 0xe91a50, then calls 0xe900b8 at 0xe39600. The explicit tutorial-list success listener also calls the same consumer at 0xe8f3cc. Thus fixing only DummyDriver fetchTutorialAll's vector accumulator does not cover an empty tutorial snapshot carried by the offline user/profile refresh. Read-only live inspection confirmed TutorialLogic's begin node equals its map sentinel, and confirmed V124's vector-init patch is actually installed.

V125 redirects those two checked consumer callsites through a native gate. Only for the authenticated fresh profile with its resource root published, and only when the row map is empty, the gate declines to replace locally completed tutorial state with that empty offline snapshot. Nonempty responses, existing profiles and unpublished-resource contexts use the original consumer. No completion flag, step, party member, formation selection, story clear or reward is written by this gate. This is local-state preservation for the reconstruction, not a recovered official server completion service. Cross-device/server onboarding persistence is still unfinished.

The compiled fixture passes eight empty/nonempty snapshot-gate cases in addition to 12 accumulator cases and the existing startup proofs; eight focused Scout tests pass. V125 signed ARM SHA-256 is `3c6235a22d0becbd9d6c9d6b4c9d580f083948c2b7eb5412f840c0e24ad65338`; bridge SHA-256 is `634f72602a4a1e86dd81612db0a864f45c8c72627ad48ebc57c8671831dbbf7d`. It is installed only on MuMu user 10 with data and all other splits retained. Startup reached frame 300 and authenticated eligibility was published. The user has been asked to stop on Town, without a second Scout attempt, so completed flags can be inspected before another crash. Live continuation is pending; the recreated-thread Gadget crash is not claimed fixed. Existing BlueStacks profiles/formations and backend state were not modified.


## V125 live confirmation and quest handoff still pending

The user confirmed completed guides now stay saved on return to Town. The captured runtime logged the empty-snapshot guard at 17:13:58 and 17:14:34. Read-only AppDefault inspection found introduction type 1, Scout type 3 and Party/equipment type 7 cleared. A subsequent controlled restart of MuMu user 10 retained all app data; the user independently confirmed the save, and readback again found those three flags true. This verifies local restart persistence for the tested guides, not all onboarding/server synchronization.

The next issue is main-story progression. The user expects Quest 2-1 after onboarding and requests progression across every quest, including events/co-op, while keeping formations unchanged. A read-only backend check found zero story clears and zero story receipts for the isolated tutorial-claim player. Existing-account party fingerprint remains `a94906aa39950c37576a853003705d41`. No clear, reward or party write was performed to force the next chapter.

Further direct original APK inspection found a separate Horunka setup: build510 ARMv7 0x7bc326/0x7bc32a loads quest ID 1001001, then passes it to the original master lookups at 0x7bc330 and 0x7bc33c. Bundled build555 has corresponding setup 0xe9098c, and its caller 0xbe9e0c is gated by TutorialLogic type 2. The separate opening dispatcher selects runtime stage 300100101. Bundled quest data calls quest 3001001 “Memory Defrag” / Tutorial Quest1 and quest 1001001 “Horunka” / Quest 1-1. This proves separate client setups; it does not establish the retired server automatically awarded Horunka for the Asuna demonstration. The exact intro-to-main-story clear handoff still needs tracing, and no fabricated battle receipt should be inserted.

The installed main-story bridge covers only 249 SAO/ALO/GGO quests and excludes event worlds. Broader progression, difficulty/medal persistence, mission/gift claims and reward/key semantics remain unfinished. Do not describe V125's tutorial persistence fix as restoring every quest.
