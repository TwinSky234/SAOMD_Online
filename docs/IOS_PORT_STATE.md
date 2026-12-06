# iOS hook build state — 30 October 2026 (SGT)

## Current batch-port status

### Test25 compiled and packaged,31October2026

The new build host `hihi9999yty-oss/saomd-ios-build` successfully compiled source
6c115b5 in run41188783468/job124501069034. The compile/test and release steps
passed. The downloaded bridge and manifest hashes match. Locally prepared51
hooks preserve all original sections except selected hook words; actual Gum
reader and enter/exit trampoline validation passes. The thin Test25 IPA has
correct Test25 branding, bundle version60927 and the existing startup3 namespace.
ZIP integrity and embedded executable/library/plist readback pass. Packaging
now accepts explicit version/labels to avoid incorrectly repeating Test22.

This compiles the Shop, quest clear, objective-to-gift recovery and earlier
integration work. It does NOT activate the server-only reconstructed rank core,
new repeat-run EXP accounting or complete the event/drop restoration. These
remain pending. The IPA requires the existing copied resource cache, the same
iloader account and installation over the existing app. It has not been installed
or tested on the phone; no current account, formation or balance was edited.
See ios-test25-build-evidence.json. Earlier billing/access blockers below are
historical; the latest build succeeded under the new account.

### Mission service source synchronization,31October2026

The canonical repository now contains an exact functional source snapshot of
the live `saomd-missions` version10 service (six files, no secret values), which
had previously been absent from this iOS checkout. The active catalog supports
108 normal definitions and the selected four-daily private schedule; historical
definitions are retained separately. Tests check all112 active reward references,
274 objective-stage definitions, midnight SGT reset, rank/scout/login/chapter
eligibility, daily supporter/chat/quest evidence, claimed-period isolation and
exact Gift Box request IDs. All29 combined Node tests pass. No deployed function
or user data was modified. This is source parity/verification, not newly enabled
phone event reporting or a completed in-device claim test.

The new build account is authorized but not connected to the available GitHub
connector yet; see IOS_BUILD_HOST.md. A browser sign-in alone does not grant the
connector upload/build access. No IPA compilation has run under the new account.

### 31October update: rank estimate authorization and encounter recovery

The user now permits reconstructed rank thresholds. The versioned rank core
and exactly-once run-award core are in `_shared/reconstructed_rank.mjs` and
`_shared/rank_awards.mjs`; see PRIVATE_RANK_RECONSTRUCTION.md for explicit
anchors and limits. Three Node tests pass, including every rank transition and
transaction rollback. These are server core modules, not a deployed HTTP route,
database adapter or native rank update. Existing rank/EXP is preserved; no
account or formation has been written. The older verified-only question below
is resolved for rank thresholds only, not EXP sharing or drop roll semantics.

`export_ios_online_catalog.py` reads hash-pinned IPA masters and bypasses
unresolved stage schema fields instead of guessing their types. It recovered
4,829 stage quest groups,6,766 stages,16,805 enemy rows,1,423 positive-floor
stages,835 event/banner rows,687 event-quest groups and1,532 raw drop groups.
The recovery report records15 missing drop references. A positive floor field
does not itself classify an event as FCE; boss/spawn enums remain raw. The
local original-online-catalog.json is evidence data, not an enabled drop engine
or a new gameplay resource pack. No speculative loot or community-ID mapping
was activated. macOS build access and the native integration work listed below
remain outstanding; there is no new compiled IPA.

### Bullet of Bullets and Floor Clearing archive audit

The catalogue now links three Bullet of Bullets event definitions to their
quest, stage, rank, and first-reach reward records. The 4th event has ten
quests, 20 stages with enemy records, and 21 rank reward milestones. The
3rd event has rank tables but no event definition in this archive.

Ten standard Floor Clearing events contain floors 1 through 100 and their
milestone rewards. Every one of these 1,000 floor records lacks its enemy
vector. The Android asset pack in the repository has the same stage master SHA-256 as
the iOS archive. Historical enemy names establish floor associations where
available but leave encounter counts, spawn order, and positions unresolved.

On Test 78, the 4th event banner, native PvP layout, and sprite atlas are on
the phone. The layout also requests two missing legacy test sprites. The
reported close produced no new crash stack, so the asset lookups do not
establish the cause. The offline PvP availability and matchmaking driver
slots return without calling their callbacks. The catalogue alone does not
enable matchmaking, floors, or reward grants.

The PvP candidate resolves the two missing layout textures through the original
hash-checked black pixel in the asset cache. This is a neutral fallback while
the game loads event art. Five previously silent offline PvP requests now
dispatch their original failure callbacks on the main queue. The ARM64 callback
test reached the native error event once for each request. Live matchmaking,
arena admission, and result reporting still need a working server contract.

An earlier iPhone crash at `0x9f5430` has a precise native reproduction.
`PeriodScene::init` skips the original `QuestMultiSelectionUI` child in
offline mode. The event's panel selector dereferences that absent child
for tag `0x32b`. The iOS candidate creates and attaches only that original
child for event 460401, after checking the layout and its atlases. With the
child attached, the ARM64 harness reaches the original show transition and
records the selected tag. The harness also verifies the original match and
poll callbacks project the same host and guest slot order from synthetic
boards. The current Photon transport still admits co-op directory rooms
only, so that callback proof does not establish a live PvP battle.

The optional historical master pack from the archived original 1.42.93 CDN
download adds NEW Shadowy Castle and NEW Castle of Mirage. It has no enemy
vectors across 1,200 standard floors. Four floors in PIRATES of ALO and
Nibelungen Purgatory have 63 original encounter rows in total. The exporter
preserves their exact enemy fields and keeps the historical revision separate
from the iOS catalogue. No historical rows are injected into gameplay.

The full 1.42.93 download contains one stage master and empty tower tables.
The build609 start check exercises the original event and quest request. Its
offline callback reports success with an empty character list, while the
online callback applies departure status by owned character ID. The original
quest result parser reads floor rewards as floor numbers paired with master
reward group IDs.

The Shadowy Castle candidate covers floors 1 through 100 across 40 original
checkpoints. Floors 1 through 20 use archived gameplay and the community guide
linked from the wiki's Shadowy Castle in the Night event page. The later
sections use the guide's enemy families and the original checkpoint levels and
boss markers. A contemporary Taiwanese walkthrough corroborates the minibosses
and the three major bosses on floors 21 through 40. The original enemy master
confirms the selected IDs and elements. The water lungfish at floor 88 is
inferred from the guide's description of a King of Lakes variant. Enemy counts,
exact levels, positions and wave timing are reconstructed. The rare Ragout
Rabbit encounter is pending verified selection and reward rules.

The stage builder checks the base master checksum, verifies each complete
checkpoint against the original quest and floor order, and adds only the
candidate enemy vectors. It clears the remote encounter selector on those
stages so the original client constructs local spawn lists. The native harness
checks the spawn IDs and enemy IDs passed to resource preload for all 100
floors. With synthetic replies, the original iOS parsers read all 14 verified
floor and reward group pairs and accept the saved floor and next checkpoint
fields. The original titles are Challenger of the Shadowy Castle at floor 60
and Supreme Ruler of the Shadowy Castle at floor 100.

Test 116 (61021) packages the reconstructed stage master as a verified bundle
resource. The Apple build and all 113 hook sites passed verification. The
rank service checks the scheduled build, checkpoint order, and final stage. It
commits each milestone's original Gift Box entries with the rank receipt
under the existing player lock. Tests cover all 40 checkpoint gates, a
failed reward lookup rolling back a clear, and duplicate completion. Live
readback confirmed 14 original reward groups with 103 entries, including
both titles. The connected iPhone's cached event banner and title artwork
matched the original file hashes.

The server schedule is November 11 at 11:29 a.m. through November 30 at
11:29 a.m. Singapore time for Test 116. Test 115 is excluded. The unsigned
IPA keeps the Test 115 bundle identifier and cache. The first installed
playthrough, live Gift Box claim, and original character departure limits
still need verification. The rare rabbit encounter remains absent.

Test 117 (61022) corrects the Shadowy Castle entrance. The original offline
loader hid the first seven checkpoints per area and exposed the final one.
Test 116 also set a native resume field using the available checkpoint.
The bridge now exposes the same available checkpoint to the area card and
Start handler while clearing the resume field. Native tests reproduce the
floor 19 card and verify explicit starts at floors 1, 4, and 21 with the
corresponding saved progress. The live schedule now selects Test 117 and
retains the original end time. The active OS Episode 0 ranking also includes
Test 117. A physical playthrough with the new build is still pending.

Test 118 (61023) keeps the selected saved formation when Shadowy Castle opens.
The original entry event could try to rewrite the party and show P100604 if
that write failed. A native test reproduces the error and verifies that the
saved-party path issues no write. The live schedule now serves Shadowy Castle
to Test 118 and still includes the active OS Episode 0 ranking on that build.
The Apple build and hook checks passed. A physical playthrough is pending.

The original online Android 2.4.0 APK and the European and North American
2.6.1 bundles list the stage master as a separate download. The 2.6.1 base
APKs verified against Bandai Namco's signing certificate. Neither 2.6.1
install-time asset pack includes a stage or tower master. Both English manifests
point to a 548,218-byte `data/stage.bin` with MD5
`81515298f03c3f5e4def9f697743ac0a`. The Korean and Traditional Chinese
manifests list the same checksum. The original CDN hostname failed DNS
resolution, and Wayback returned an empty index for the English stage file
and the 2.6.1 master pack. The contents of that stage revision remain unverified.

### Quest completion and objective gifts — source candidate, not installed

Source c1c2e6f added observed save/ack/result main-story completion, an owner-bound
durable clear queue, saved prerequisite locks and the normal Quest2-1 Mission
unlock. Six original callback listeners bring the required signed-hook count
to51. The queue never saves credentials, whole GameplayInfo maps or formations.
Give Up and failed/unmatched results are not completion proof.

The next source candidate adds a numeric catalog generated from hash-pinned
original masters:6,686 source difficulty entries,6,685 distinct reward entries
(one duplicate has identical reward facts but different supporter metadata),
100 character-level table entries and six base rarity caps. These numbers do
not establish EXP-sharing, player-rank thresholds, drop rolls or key payers.

Verified elapsed/rank and death-count trophy witnesses are persisted separately
from clear selection, merged on later runs and delivered through the existing
Mission `bonus` endpoint only after the exact saved clear is authoritative.
The live SAOMD Mission function was read-only inspected atversion10; it creates
unique `story-bonus:<stage>:<slot>` Gift Box entries with pinned master rewards.
Retries cannot mint another gift. Native existing trophy records are marked
only after the server accepts delivery. The generic claim route remains
claim-only. No reward amount or user-specified item can be sent by this adapter.

Missing evidence remains unknown: all-enemies actualHP, damage, chest, party and
supporter objectives are not awarded from `quest_clear`. No objective nodes are
invented when absent. The deployed first-clear table retains one difficulty;
later-difficulty witnesses are retained locally but are not acknowledged as
delivered when that exact stage is absent from the database. This still needs
a verified per-difficulty backend ledger before both difficulties are complete.

Windows C++ completion, projection and objective evidence tests pass, including
rank boundaries, owner/result association, validate-before-write, unknown
condition withholding and event isolation. New Foundation queue/transport and
Objective-C++ linkage tests are wired into the macOS build but have NOT run.
The native CPU check executes the original quest parser with synthetic data;
it does not validate live iPhone callbacks.

macOS run41051394754/job124048050804 did not start. GitHub's annotation reports
failed recent account payments or an insufficient spending limit on the build
account. This is a build-host access blocker, not a compiler result. No retry,
paid spending, account change or new IPA was attempted after that rejection.
The earlier Shop-only source6ee1716 remains the latest successfully compiled
batch; the installed iPhone remains Test24.

Still unfinished: full enemy/objective observation, per-run repeat rewards,
gold/EXP delivery, character level/skill changes, player-rank rules, daily
quest/supporter/chat event delivery, broader event/co-op progression and result
recovery, chapter COMPLETE state and physical Mission/Gift receipt checks.
User's verified-original-rules constraint still applies; a question about
documented reconstruction for missing EXP/rank rules is pending. No current
account, wallet, inventory, selection or party formation was reset or edited.

### Town Shop integration — latest source6ee1716

The original Town BannerWidget now has a listener at61377c (signed hook45).
Its offline branch did not register the original diamond-shop touch callback.
The listener uses the original946380 Widget callback assignment, original
CustomButton RTTI and original visibility/touch methods in Town layouts1/3.
Quest layout2 remains untouched. Shop opens a UIKit free pack list with hosted
Stripe checkout in SFSafariViewController, durable order recovery, Receive
popup and a current `/me` wallet refresh through original407734 plus readback.
Owner/API/UserInfo/wire identity and formation witnesses gate the update.
An intervening native wallet change requires a fresh server read; it cannot be
overwritten by an earlier response. The page can close during pending HTTP;
the protected order journal remains recoverable on reopening.

The old Announce widget is hidden. The existing Mission widget remains gated
by original/saved Quest2-1 progression. A read-only database check for the
iPhone's current native identity found one account, zero saved main-story
clears, zero Mission claims/logins and zero available gifts. No record was
edited or seeded. Native quest-clear delivery still needs wiring before that
account can earn the correct Mission unlock; do not force-release it.

Native Shop ABI/wallet pins passed `verify_ios_town_shop.py`. Preparation
preserved the original sections except45 selected hook words. The existing
compiled Gum reader successfully resolved all45 converted Darwin20 records;
90 trampoline enter/exit cases passed. Those CPU fixtures do not prove UI.
Source6ee1716 compiled successfully in macOS run41047699465/job124035742404:
all82 PASS-labelled programs plus DownloadScreen, ARM64 UIKit/SafariServices
compilation and bridge linking. The previous sourcee696e65 also passed its
build41046797414. No updated IPA was packaged/installed; no actual live
Checkout was completed. Other pending work includes native quest/result/
reward/EXP/rank integration, Town promotional banners, and physical checks
of new-player/resource and co-op cleanup/profile behavior. Source integration
is not device validation.

### Stripe selection update

Deployment has since advanced to functionversion2 and an enabled live webhook;
see the deployment update in IOS_STRIPE_FREE_CHECKOUT.md. Health safely confirms
that Supabase now contains a live-shaped key and webhook secret (HTTP200).
Unauthenticated start and unsigned webhook return401/400. This confirms
configuration presence, not a completed live transaction. Native transport now
has durable explicit start/recover/terminal-ack methods with owner, URL and
receipt checks; macOS tests were added. Shop UI/presentation and native
wallet refresh are now wired in the source batch above. No raw secret was displayed, persisted locally
or committed; no real session or diamond credit has occurred.

User chose **live $0 hosted Checkout without card entry**, superseding the
earlier Free Claim-only plan and demo/test-card discussion. The connected live
Stripe account `SAOMD-Restoration_TwinSky234` is verified. New separate backend
source passes Deno type checking, eight contract/transaction tests and two
official-SDK webhook-signature tests. See `IOS_STRIPE_FREE_CHECKOUT.md` for exact
scope and secure server setup. No Stripe payment/session, API key, webhook,
database change, backend deployment or new IPA has been created. The connector
does not supply the server's restricted API key. Native Shop/client checkout
and the other requested restoration features remain unfinished; do not tell the
user that connecting Stripe restores them in the installed app.

### Latest build and expanded user requirements

Earlier read-only Town UI mapping (superseded by the Shop integration above):
original BannerWidget RTTI namef1a9f4, vtable1229748, init612288;
initWidget61377c (virtual510) copies its banner vector into widget2c0 and stores
the THIRD argument as a layout selector at2d8. It is an enum with branches1,2,3,
NOT a boolean Town flag. Root child is tag1. Exact existing node names:
announce_base, mission_base, diamond_shop_base, banner_base_quest_selection,
banner_base_town. Original node lookup15a0ec, visibility virtual160. Mission
button setup6148e8 installs original616620 callback. Diamond-Shop callback
vtable1229d60 has invoke6181e4 (must still inspect its signature/body before
hooking). These are iOS addresses, not imported Android offsets. New signed
sites/listeners and native read-only/UI-only tests remain necessary before
restoring these nodes; do not simply show an unconnected Shop button.

Source6fef6bf passes macOS run41037744249/job124002666634, all81 programs
(80 PASS-colon lines plus the DownloadScreen program), and ARM64 bridge
compilation. This supersedes the pending-compilation notes below, but not their
physical-device or gameplay limitations. No Test25 IPA was packaged or installed.
Bridge SHA23468eee789aa7345da061d4a22affe363d5d36045bdd2ac239d4641fdb99fbe.
Full machine-readable evidence: ios-build-41037744249-validation.json.

Additional required work explicitly added by the user in this session:
character EXP/level increases, ability/attack/skill unlocking and player-rank
progression with saved rewards; original fresh-player tutorial and beginner
Scout; a Link Start resource-version check with the original downloading screen
when files/banners actually need updates; restore Town Mission/Shop controls and
rotating Scout banners, replacing the obsolete Announce button. Existing account
and selected formation must remain unchanged. New-player flow must not reset or
replay the tutorial over an established account. Do not equate the current
read-only snapshots or compile tests with working progression delivery.

The user requested free diamond packs, with reference prices optionally shown,
and asked about a genuine Apple Pay $0 checkout. Apple permits zero totals in
the payment-summary API, but merchant registration, certificate and matching
entitlement are still required. User confirmed only a free Apple ID/iloader
setup, so native Apple Pay cannot be provisioned with the current account.
Proceed with clearly labelled Free Claim through the existing idempotent backend
credit path. No Apple Pay merchant, certificate, payment processor or signing
account change was created. The existing backend pack catalogue explicitly says
historical standard amounts, not a verified complete original SKU/price list;
do not relabel reconstructed or unavailable prices as official.

### Added scope: Missions, Gift Box and saved quest progression

The user explicitly requested these in the same iOS batch. Existing account-menu
hooks already route Mission/Gift list and single/all claim requests to the
registered backend; they are not proof that each phone UI consumer works.
New source connects Mission release1 to an owner-bound validated read of saved
main-story progression, including the original Quest2-1/1002001 unlock. It does
not clear a quest, grant rewards or bypass the new-player prerequisite. Read
responses now reject missing/inconsistent progress, contradictory Mission flags,
duplicate IDs, owner mismatch and cleared quests absent from the unlocked set.
Reads are bounded to one pending request and one per five seconds, with native
API/UserInfo/owner identity checked again before adopting a response. No native
formation or progress setter is invoked by this read-only gate.

Local checks: all13 backend story prerequisite tests pass; original ARM64 Gift
list callback and cleanup pass list-success/failure/count-only fixtures. Darwin
Mission/Gift std::function and string layout tests cannot run with Windows'
different libc++ ABI and must run on the macOS builder. New Foundation contract
tests and the changed runtime have not compiled yet. Full iOS quest completion
capture, objective/trophy persistence, Receive popup and restart-safe native
claim acknowledgement remain unfinished. No new IPA is ready or installed.

### Test25 work in progress: host return and lobby profile display

Test24 physical/user confirmations supersede the earlier pre-install notes:
both clients enter a playable quest and can complete it. The wrong character
appears on iOS in the lobby; the battle shows the correct character. MuMu's
display of the iPhone character is reported correct. iOS can join MuMu again
after completion without restarting. The repeat-session failure is specifically
the iOS-host path, not a proven general guest reconnect failure. Android's
Connecting banner during playable battle remains unresolved.

Captured first-host diagnostics: Depart acknowledged once, native9/SDK1 after
return, retained native Party, and subsequent Form Party rejected as controller
already active. A source-only candidate now checks a new authenticated Form
Party action, exact previously acknowledged Party and bound host generation,
ended native/SDK states, empty actor vector and all six slots, then calls the
original clearParty402528 and zero-phase setter3861a4. It verifies the selected
formation witness before retiring the old controller. Guest cleanup is unchanged.
This candidate is NOT compiled, packaged, installed or physically verified yet.

Local validation: 47 return/replay predicate assertions passed. Original ARM64
clearParty deletes only the Party holder; original zero-phase setter changes
only transient network483, preserving fixture GameApi/UserInfo. The original
peer parser preserves different leader11001/backup25002 records, levels and
slots; a shared-master fixture previously could not detect mixups between them.
Original DummyDriver1d92cc demonstrably chooses a random character master. The
live runtime now records admitted peer requests, delivered teams, rejection
reasons and no-room offline fallback counts for the remaining lobby mismatch.
No lobby-display repair or Android Connecting-banner fix is claimed yet.
No live account, inventory, saved formation or emulator installation was changed
during this work. Existing unrelated working-tree edits remain untouched.

### Test24 preparation: original host flag for Depart

Test23 physical/user confirmations: iOS party appears in MuMu search; joining
shows the same party number and both players; MuMu Ready is visible on iOS.
Actual build60925 log: routed_host_room_names1, host_room_name_rejections0,
room_emptyfalse, native5/SDK15, created_rooms1 and a directory heartbeat.
These establish create/search/join/Ready, NOT a playable quest. User then pressed
Depart and iOS LEFT the party. Captured post-Depart log native9/SDK1,
rejected_calls2, departure_acknowledgements0. Heartbeat/cleanup failures4 also
remain unresolved and must not be described as a healthy return/reconnect.

A precise static/native regression identifies an incorrect adapter predicate:
originalCoopDepartureReady read network322 as host. Original384938 reads322
ONLY to choose optional random room-name generation. Original host predicate
10e464 reads321 (after its independent GameContext restriction checks). Named
host rooms legitimately use mode322=0. The adapter now requires host321=1;
its original host predicate, owner, selected-team, ready actors/slots, requested
status3, quest/difficulty and room checks all remain in place. No native flag,
status, Ready bit or player slot is written. New diagnostics departure_attempts
and departure_failure_stage distinguish future remaining callback failures.

verify_ios_coop_host_mode.py executes unchanged ARM64 host10e464 for all four
host/name-mode combinations. Only the GameContext singleton boundary is modeled;
network and fixture GameApi remain byte-identical. Host-mode tests independently
reject guests even when name generation is enabled. Original Depart parser test
also passes requested-status, changed-status and removed-Party controls without
changing Party or fixture GameApi bytes.

FINAL compiled source31889da09dee161e0e8dff08cc75b45e5385cfa2,
run41011845723/job123919253102 passes81 programs including34 Depart admission
assertions. Reader44 sites/88 contexts, ZIP/build60926/bundle/cache checks pass.
BridgeSHA256fea9f0f37ec1da0831270421edaac3b072d4924772844dd20a32ca63f4257a04.
IPA outputs/ios-private-test-24-thin/SAOMD-iOS-Test24-CoopDepart-unsigned.ipa,
15577947 bytes, SHA256dd577ca77126e924798287eaebc7bec03c19231ba52c7124fc482706bb1d757d.
Install OVER same private app using same iloader signing account, never reset.
Not installed/phone verified yet. NEXT: iOShost, MuMuJoin+Ready, iOSDepart;
leave both open. Read departure_attempts/failure_stage and acknowledgements.
Full battle/results/reconnect and missing Town rendering remain unresolved.

### Test23 preparation: Android search repaired; iOS named-room creation

Test22 user confirms iOS party screen opens. Live party capture shows real
SDKstate15/native state5, created_rooms1 and selected-team publication1, but
native room name empty and directory heartbeats0. The reserved directory number
was never routed into the original native CREATE name/public-number fields.
A new signed listener38499c runs AFTER the optional original number generator,
BEFORE the original Hashtable/options/SDK JString are built. It routes only a
current owned host, its bound SDK generation, native create phase3 and matching
original Party ID/key/owner to its reservation. Original string assignment owns
the transient network2a0/340 copies. No native flags, slots or admission forced.
This is a candidate; its phone behavior is not verified.

Android's own co-op directory AND battle lifecycle were rejected at startup:
"Quest directory guard mismatch dd3c48" and "Battle lifecycle native guard".
The new story-progression adapter had already intercepted their shared read-only
getter before their original fingerprint checks. repair_android_coop_startup.py
moves the UNCHANGED story block after both co-op installers. All35 story pins
remain, and no moved-earlier hook overlaps them. Only boot-script order changes;
engine, account/profile code and native checks stay byte-identical. The signed
split was installed over MuMu127.0.0.1:16384 current user0, with private local
preferences backup. Its emulator-5554 ADB alias points to the SAME device/PID;
do not treat those names as different clients. No uninstall/reset done.

Fresh startup confirms quest-directory-adapter-ready, battle lifecycle installed
and story bridge-ready. User confirms search no longer hangs. Search logs show
HTTP ok and original-search-completed(empty list). Ten preferences files were
backed up: seven remain byte-identical; differences in three are Google/Facebook
session/timestamps and Smrtbeat telemetry keys only. No account/formation key
changes were observed. Private logs and preferences stay local, never committed.

Town now receives valid iPhone master11001/character1, loads correct peer profile,
and creates two player objects. User still reports avatar invisible. Read-only
native process sample shows two different position/correction triples; this is
NOT yet proof of a protocol field swap. Original type4 constructors on iOS and
Android use the SAME float key groups12..14,15..17,51..53 and same source actor
field offsets80/b0/a4. Do not swap vectors or force visibility by guesswork.
Town visible rendering/movement remains unresolved and separate from profile
hydration. Captured screenshot is local/private. No fake avatar or position set.

First Test23 source8a2ff77 failed a missing native-string-reader include; second
85b6693 passed routing checks but failed an outdated bootstrap hook-count test.
Both were corrected before packaging. FINAL source25751e230e1e55c394f544ace3e306133ff2126e,
run41009399073/job123911615849 passes81 programs including30 room-routing checks.
Reader44 sites/88 contexts; ZIP/build60925/bundle/cache verification passes.
BridgeSHA2566b845341f98c6cf48b46950a5a91f305df6f6bab5ef86576e1da9253af295f38.
IPA outputs/ios-private-test-23-thin/SAOMD-iOS-Test23-CoopRoom-unsigned.ipa,
15578073 bytes, SHA256ae5b81a18eeff0e3b2a8c29ec552c1a36dcbc58783ab84fbc059f639a9e85cc8.
Same bundle/signing account, install OVER existing app, never uninstall/reset.
NEXT: host same free event on iOS; Find Party/join from repaired MuMu; noDepart.
Read routed_host_room_names/host_room_name_rejections, native room empty, heartbeat
and peer slot/profile counters. Candidate NOT installed/phone verified yet.

### Test22 / build60924: Town character metadata and initial party connection

Test21 is physically confirmed connected: Town99562 on iOS and MuMu, native
connect successes2, incoming/outgoing real packets. The subsequent Form Party
trace confirms directory creation and original callback success (created_rooms1,
no pending HTTP), then a third SDK connect is blocked before original SDK entry.
The adapter incorrectly required the active directory number before the initial
NameServer/Master connection, when the native room string is still empty.
Allow that initial connection while retaining the owner, selected-team and
subsequent exact-room checks. New diagnostics identify the remaining gate if any.

Working Android p44869_private_photon.js requires authenticated Town snapshot
v1 metadata before loading a peer. iOS now adds the same int32 keys c0/c1/c2
(version/master/level) to its original type4 message using the actual owned
character row. Received metadata is bound to the native authenticated actor,
SDK pointer/generation, actor list and available master. The original profile
parser receives transient remote character records; current_party_id is preserved
explicitly because the original decoder otherwise changes offline selection.
No owned roster, selected formation, inventory or account is edited.

Original ARM64 execution verifies SDK byte type4 at key1, int32 character at
key4 and extension fields, long UID at key2, native MessageView integer readers,
scalar data getter773fb4 and complete temporary cleanup. The sizes accessor
773a0c is NOT a scalar data accessor and is not used. The byte getter1b289c is
NOT the integer reader; the correct integer reader is1b2920. This catches type
and pointer mismatches that fake packet tests alone cannot detect.

Source47e7935354f79e9f59aff2475fde126da93091f2; macOS run41005063068,
job123897986937 passed all80 programs (Town27, peer request28, Photon16497,
co-op controller14856 assertions). Actual compiled reader43 sites/86 contexts,
ZIP/build60924/same-bundle and external-cache checks pass. Bridge SHA256:
ef2e881c9796b138ca22575d00522aa6b0d74dc2d47e0a20f0200e4a2c9eb998.
Thin IPA outputs/ios-private-test-22-thin/SAOMD-iOS-Test22-TownCoop-unsigned.ipa
15578578 bytes, SHA256951414482f3228105c4818ab84e3c121a797ac213d96171f1f48d99563612a0a.
Install OVER same private app with same iloader account; never uninstall/reset.
NEXT: both clients same Town10sec, verify actual avatars, Form Party on iOS,
leave without Depart; inspect new gate and metadata counters through USB.
Full phone/cross-device party, battle/results/reconnect still require testing.
Mission/Shop Town controls, native draw dispatch, quest/result progression,
verified rank XP and complete reward delivery remain unfinished. Keep original
progression; the rank255 Android and fresh rank1 iOS are separate accounts.

### Test21 FINAL revision2 / build60923: two confirmed co-op blockers

Test20 USB read confirms request4202021/level2/event420201, eight valid native
fields, failing "Original entry requirements not integrated". The iOS value is
the original master difficulty2; Android/directory uses level index1. The prior
one-based-iOS assumption and hash-mismatch hypothesis were incorrect. Native
create/model/join/search/Depart now use original difficulty; directory publish
and replies explicitly convert at that boundary. All4935 eligible free quests
round-trip through the same verified masters. Key conditions remain excluded.
No quest unlock, key cost, reward, formation, roster or account writes added.

Photon reached region selection three times, then connectReturn(-2), with no
native connection success. Original authentication request emulation identifies
a separate precise bug: setter7a0a68 writes TOKEN/secret at Auth+48(hex), not
USER_ID. The original opAuthenticate then takes its token-only branch, emitting
only parameter221 and omitting application/version/region/user. Setter7a0a98
writes original USER_ID at+60(hex). Route binding/pins and prior auth-copy tests
now use it, keeping token+48 empty. Native request regression executes both
paths: old emits221 only, corrected emits224/220/210/225 with original op230.
The prior semantic userId-field72 reports are superseded; field96 is userId.

An isolated official .NET SDK probe (synthetic transport identity, no backend
account) connects to this Photon app/Asia with both default auth and legacy UDP
Auth/op230. Forcing the old token-only request reproduces returnCode-2 with
"Missing value210 (AuthenticateRequest.Region)". This is independent cloud
evidence, not a phone connection. No user-account credential used or changed.
Raw phone and network probe logs remain local/private in outputs. Original
native request/auth memory checks preserve the fixture GameApi bytes.

New connect-return diagnostics borrow/copy the original JString message, bounded
to512 ASCII characters. Original getter77bc94 proves length+14(hex), capacity+10;
the test includes spare-capacity strings. No native hook sites added.
Source3e6cd625a1ee047b02a58ea40f4f4d20e242e35b supersedes the unshipped
first Test21 sourcec679889 (difficulty correction only). No first-build IPA
was packaged/delivered. FINAL macOS build and thin IPA evidence follows.

FINAL run41000676383/job123884088159 passed all79 programs, including14856
co-op controller/conversion assertions and16497 Photon route/text assertions.
Compiled reader43 sites/86 contexts, ZIP integrity/build60923/same-bundle and
external-cache checks passed. BridgeSHA256:
34a6f88c06d477c1d92942dcf2a920753a6a3629ad4d347e154c703cdbffb5ae.
IPA: outputs/ios-private-test-21-r2-thin/SAOMD-iOS-Test21-CoopAuth-unsigned.ipa
15579036bytes, SHA2561f83eb67e73f87af981b86b6c4b6b0e5108c00cf0ef1323fd580c1c9745039f1.
Install OVER the same private app using the same iloader signing account;
never uninstall/reset. This final candidate has not been phone-verified.
NEXT: enter Town15sec, Form the same free-event party once, leave open without
Depart. Read USB for actual connection success and native host room delivery.
Full phone/cross-device co-op battle and result/reconnect remain unverified.

### Test20 / build60922: borrowed request decoding and actual connection failures

User reports Test19 still fails. Fresh USB report (kept local/private) confirms
the Town admission repair is active: two clients tracked, Town state2/SDKstate2,
797 native frames, 152 SDK connect calls, zero native connection successes.
Create reached the exact original caller40ac74 twice with eight fields, then
failed request-selection before directory HTTP. Account/profile readiness passes.
This is NOT a working Town/party connection, and Test19 did not solve co-op.

Create/join request reads now borrow entries by iteration rather than rehashing
the game's map through newer libc++. Strict field count/types, original quest
eligibility and ownership checks remain. A borrowed-map test changes/restores
stored hashes and verifies request reads still resolve the same entries.
A hash incompatibility is a hypothesis, NOT a confirmed phone root cause.
The new diagnostics report exact C++ failure reason, public field tags/integers
(quest, level, lock flags and event only; no comments/assets text/account IDs),
actual SDK connect accepted/refused counts, original connect-return errors,
disconnects, region selection results and observed SDK states. No fake state,
room, ready player, roster, formation or progression is written.

Source7d98fd8afd869313fc7af230fcf1a03942c51bf5, macos-15
run40844333684/job123348030331 passed all79 programs, including49 original
create/join/controller assertions and16492 Photon route assertions. Compiled
reader43 sites/86 contexts and ZIP/build/bundle/cache checks passed.
Thin IPA: outputs/ios-private-test-20-thin/SAOMD-iOS-Test20-CoopRequest-unsigned.ipa
15578735bytes, SHA256ec541fec92bee3f26e4b5e31e686fdcbda21e2c50e19471c78751836f966f034.
Install OVER same private app using same iloader account; never uninstall/reset.
Not yet installed/phone verified. NEXT: Town15sec then Form same free event;
read exact field rejection and native Photon error from USB before another fix.

### Test19 / build60921: Town constructor admission

User confirms Test18 Scout entry opens, but Form Co-op Party fails for
Graced by Goddesses on the Front Line (Int.), quest4202021/level1. This exact
selection is in CoopFreeCatalog (difficulty2); it is not an unsupported key event.
USB diagnostics show owned profile ready, Town scheduled and present at native
state9, one waiting constructor, no SDK connect/frame calls, two generic rejects.
Raw diagnostics remain private under outputs/ios-test19-integration/private.

Original ARM64 Network state machine10d138 changes1->9 at10d16c before the
connect gate. SDK constructor7907b4 initializes SDK+1b0 to0. Working Android
client/p44869_private_photon.js scopes the connect predicate to the actual
tracked network and also handles native state9. iOS incorrectly admitted only1.
Both prepared-client adoption paths now admit1 OR9, only with SDKstate0,
empty room, correct original vtable, witnessed private constructor and verified
owned profile. No state, scheduler, formation, roster or progression is written.
Route tests exhaust every network byte, SDKstates0..31 and empty/nonempty room.

Create diagnostics now report attempt count, original caller offset, field count
and bounded failure stage, without credentials, account IDs or comments. This
separates request selection, active controller, native capture and reply failures.
Town SDKstate is reported read-only too. Party creation and live co-op remain
unverified until the installed candidate reaches actual Photon/room callbacks.
No new native hook sites; existing thin-update bundle and resource cache retained.

BUILD: sourceb69c4968ec15e5c3b18b04b5f3b6262f5c1b2f5f,
macos-15 run40838866584/job123330104253 succeeded; all79 programs pass,
including16492 Photon route assertions. Actual ARM64 first-transition and
create/join/search request emulations pass without actual account/save access.
Compiled Gum reader validates43 signed sites/86 contexts. Thin IPA60921:
outputs/ios-private-test-19-thin/SAOMD-iOS-Test19-PhotonAdmission-unsigned.ipa,
15575920bytes, SHA256a25fe261764147dbfa16c769f5b67e3ee1d64e69fa9c35c18d4eda620e8eec2c.
BridgeSHA25627042a59ff6bdde2e46a11de47effe3e441cc142d49280973d91e8be325be72a.
Install OVER the same private app, same iloader account; never uninstall/reset.
Next: enter Town, wait15seconds, Form the same free event party, leave open;
read USB original_town_sdk_state/SDKconnects/create_attempts/create_failure_stage.
This candidate has not yet been installed or physically verified.

### Test18 FINAL revision2 / build60920: confirmed native entry blockers

User confirms Test17 MENU Notices works. Live USB read confirms build60919,
footer_touch_tags13=1,23 scene available, catalogue reads0; all native function
locks false, no profile errors. Photon prepared co-op SDK tracked, but no
SDK connect/frame/search/create attempts in this run. No native success/room.
Raw diagnostic remains local in outputs/ios-test18-integration/private.

SCOUT ROOT: original FooterMenuUI touchfb334 dispatches tag13. Dispatcher6901d4
maps13->23, emits FooterMenuEvent::pushShopEventName with payload type2. The
original listener registration21b258..21b2fc binds member virtual offset5a0
(constant e87430={5a0,1}); TownScene table10f8348 slot5a0=229b3c. That handler
returns at229b64 when Master::isOffline is true. No list request can happen.
The scoped offline hook now permits ONLY this exact handler return site for
the verified owned profile and actual scene whose virtual5a0 matches229b3c.
The original payload, busy-party check and scene transition execute unchanged.

New local original-ARM64 tool verify_ios_scout_entry.py reproduces zero Scout
transitions when offline, then original scene10/argument102/flag0 for payload2
when the scoped mode read is permitted. Only UI fade/secondary scene gate are
modeled; account API bytes unchanged. This is native flow evidence, not a live
banner/draw test. It also executes original690dc0 to verify offline co-op
rejection and the original lock/room rules.

CO-OP ENTRY ROOT: the footer was refreshed using direct owned gates, but the
sceneAvailable replacement still called original690dc0 and relied on nested
releasePresence interception. That could return the offline release8=false.
Scene19..25 admission now evaluates the SAME direct policy as the footer.
A native emulation caught the previous overbroad busy rule: scene20 uses690e64
and requires release8/lockclear even while already in a room. Scenes21/23 use
690e14 (not busy only; no release0/lock0 query). Scenes19/22/24/25 require not
busy plus their actual release/lock. These exact differences are now preserved.
Mission/quest/tutorial flags are not forced. No fake connected state is set.

New read-only Photon status original_town_client_present/tracked/network_state/
schedule_active distinguishes a missing Town client from an untracked/unscheduled
one without creating a singleton merely for diagnostics. Stock-device debugger
service probe returned InvalidServiceError; no process memory attached/modified.

FINAL sourceec91479 macos-15 run40835455225/job123319053362: all79 programs pass,
including71 footer policy checks; compiled reader43 sites/86 contexts passes.
Earlier run40834998369/sourcef67caa2 is superseded before any IPA packaging.
Use ONLY outputs/ios-private-test-18-r2-thin/
SAOMD-iOS-Test18-EntryFix-unsigned.ipa. No first-revision IPA was delivered.
Install over same private app using same iloader account; NEVER uninstall/reset.
Resources, account, selected formation and quest progression remain unchanged.

NEXT physical test: open Scout WITHOUT confirming a draw; check banners and
catalogue reads. Open MULTI and create/join a free-event party; inspect actual
SDK connect/native successes and Town-client status. Town presence, live co-op
battle/result/reconnect remain UNVERIFIED. Scout draw/Shop dispatch and rewards/
Mission progression/full startup remain unfinished; don't call Android parity.

### Test17 / build60919: menu restrictions, Notices and deferred SDK admission

User's Test16 export1582E038: account hydrated, wallet0, no profile errors,
prepared_sdk_adoptions1/existing_coop_sdk_tracked=true, but native_clients1,
sdk_connect_calls92, rejected_calls4 and native_connect_successes0. Footer
scene23 allowed and SCOUT bag visibly unlocked, but user reports no action;
Scout catalogue reads0. No Town number. This is NOT functional online parity.

Native MenuPopupUI init708694 contains four explicit offline menu disables at
return sites708a6c/708b88/708f70/709080, each original calls366ac(item,false).
Verified-owner scoped offline reads now bypass exactly those four UI disables.
Online releasePresence4fd7e8..f7f4 always permits IDs13..15, so owned policy
matches that rule as well as existing co-op/equipment restrictions6/8.
Mission1 remains original progression-gated; no fabricated clear/tutorial flag.
Do NOT switch global Master::isOffline, Driver3fbe54, StartScene/LoadScene or
other unverified branches. The isolated branch evidence is local under
outputs/ios-test17-integration/original-menu-validation.json.

Original Menu Notices node_announce binds outer callback70a3cc, closes its menu,
then inner lambda vtable12703b8/operator70a568 dispatches WebView type50. The
owned inner action is now routed to a UIKit/WKWebView viewer of the EXISTING
public saomd-notices/announcement service. Verified public GET200 and HTML.
The service returns text/plain for this HTML, so the viewer explicitly renders
validated HTML, fetches allowlisted detail links and offers Done/Refresh.
It has an ephemeral cookie/credential-free session, no redirects, no account
headers, nonpersistent web storage, JavaScript disabled, bounded2MB response
and stale-generation rejection. No database, schema, account or reward write.
This routes MENU -> Notices; the separate Town Announce control is not hooked.
Physical open/detail/close/reopen remains unverified.

The full Photon runtime previously permanently denied a scoped constructor
when profile readiness was transient. Constructor-only public private AppID/
version now records an original completed constructor as waiting. Original
Network connect/offline-read attempts can admit it only with verified current
owner, exact final type, empty room, native idle1, actual original constructor
return and preserved lifetime generation. No active-client memory rewrite,
forced state or success callback. Destruction retires pending observations.
New denied_sdk_connects/profile_pending_connects/untracked_sdk_connects and
readiness_failure explain future failures without exporting account data.

Scout is NOT fixed/verified by this batch. Original footer touch handlerfb334
now observes ended touches and native tag counts to distinguish tag13 not
reached from a later scene failure. It never synthesizes a Scout tap or draw.
Scout draw/Shop native dispatch, quest/reward/Mission progression and full
startup integration remain unfinished. No artificial Mission unlock was made.

Compiled source265fbab on macos-15 run40824999641/job123285901075: all79 test
programs passed;9 Notice URL isolation,71 footer and108 Photon route checks.
The actual compiled reader validates43 signed sites/86 invocation contexts.
IPA: outputs/ios-private-test-17-thin/SAOMD-iOS-Test17-Thin-unsigned.ipa.
Install OVER same private app using same iloader signing account; NEVER uninstall.
No game-resource recopy; accounts/selected formation/progression unchanged.

### Test16 / build60918: early private SDK preparation and SCOUT bag

Compiled source c23cb65 on macos-15 run40666259146/job122741401570.
All78 test programs pass, including71 footer checks and99 route/lifetime checks.
The original compiled graft reader accepts41 sites and82 invocation contexts.
Local original-machine checks verify35 offline1000/nativeGameApi+620 wallet
branches; original SDK string/auth/deep-copy/destruction fixture also passes.
No backend account, inventory, selected formation or quest flags were edited.

Physical Test15 evidence: user screenshot shows Multi unlocked but SCOUT bag
padlocked. USB reread confirms same-owner checkpoint, no profile errors and
existing_coop_sdk_tracked=false. The early co-op SDK was constructed before
owned-profile activation, so late constructor hooks could never bind it.

New prelude attaches at private bootstrap before native profile loading.
It observes ONLY original Network constructors with callers384604/36bd0,
SDK self=listener+8 and original caller10c798. Public private AppID/version
arguments go through the ORIGINAL SDK constructor, including its normalization.
No UID/authentication/account is used during preparation. A prepared client's
socket connect is blocked until verified native owned-profile activation.
Destructor/address reuse invalidates the observation. No live SDK field is
rewritten, no singleton recreated, no forced native connected state/callback.

Full-runtime handoff is an interceptor transaction: only observed, configured,
returned, live clients with exact final vtable, idle state1 and empty room can
bind the authenticated native UID. All other observations are denied. Failure
reverts partial hooks and restores the pre-owner gate in the same transaction.
The original SDK still decides actual connection success. Empty-room co-op
lobby connect is permitted only with no active/pending directory session;
nonempty-room connect retains the matching-session/native-attempt requirement.

Native footer tag13 redirects to Character Scout scene23. The named
button_home_shop/icon_lock_home_shop are the visible SCOUT bag, not Diamond
Shop scene21. Their separate forced lock atf971c..f9800 is refreshed through
the same exact scene/release/function-lock rules as other allowed footer nodes.
Mission/Shop do not get a blanket unlock; original quest progression stays.
Whitelisted original wallet-display call sites read actual native+620 instead
of offline1000 only after verified ownership; Driver/global offline mode stays.
The existing wallet setter re-emits the SAME balance to refresh labels.

IPA: outputs/ios-private-test-16-thin/SAOMD-iOS-Test16-Thin-unsigned.ipa
15,561,349 bytes; SHA256
c4cfa5fec58fa602e5f6c71ae6b4eb15f6ccb0c86baae807bae313435666a598.
Install OVER the same app with the same iloader account; NEVER uninstall/reset.
Existing3.33GB resources and131MB Scout artwork are reused, not in the update.

Physical connection/create/join/Ready/Depart/battle/result/reconnect remains
UNVERIFIED. Check photon_prelude, prepared_sdk_adoptions/deferred,
existing_coop_sdk_tracked, sdk_connect_calls, private_lobby_connects and actual
native successful connections. This is a connection/UI candidate, NOT Android
feature parity: native Scout draw/Shop dispatch, quest/reward/Mission progression
and full startup tutorial integration remain unfinished. Do not claim them fixed.
Raw USB diagnostics stay local under outputs/ios-test16-integration/private.

### Test15 candidate: original offline footer forcibly paints padlocks

Physical Test14/build60916: user confirms Character Party and Quest work.
USB export records6 accepted inventory reads,6 Character completion events,
all6 deferred through the original cached-event path. No profile errors; all
function_lock_1..18 false; native release6/8 true. User confirms actual visible
padlock icons on remaining menus. Existing save/progression not reset.

NEW native evidence: FooterMenuUI::init f9578..f971c unconditionally iterates
IDs[2,3,4,8,6], shows icon_lock_ability_board/home_blacksmith/coop_party/
equipment_lottery and disables Blacksmith/Co-op Widget touch. It does not
consult GameApi's release predicate. IDs4 and8 share the same co-op icon.
Original loop emulation reproduces exactly these4 visible locks and2 disabled
buttons, leaving all GameApi bytes unchanged. This explains why repairing
releasePresence alone did not clear the offline UI's lock decorations.

After original FooterMenuUI init and FooterMenuLayer onEnter, verified-owner
UI refresh consults BOTH original scene availability and feature release/lock
check. Only allowed entries have their lock icon hidden and Widget touch
restored. Canonical mapping: Ability24/2, Blacksmith25/3, Co-op20/8, equipment
Scout22/6, characterScout23/0. No Mission/Shop blanket unlock; no tutorial,
release preference, quest clear, account, inventory or formation writes.

FooterMenuUI vtable10e0968 has root+6b0. FooterMenuLayer vtable11f55a0 is a
DIFFERENT object: lookup its child tag1000 using original9f57ac, then verify the
child vtable before reading+6b0. Never treat the layer as a UI object. Node and
Widget RTTI addresses12a6168/1298f38 match original dynamic_cast; original
setVisible vslot160 and setTouchEnabled560 are used. No raw UI node retained
outside the invocation. Signed sites f8d08 and4fbdb0 added; total41.

Photon diagnostics add SDK connect-entry count and whether the existing co-op
singleton SDK is actually in the verified route registry. No guessed adoption,
forced native state, private-room creation or claim of live co-op success.
The refresh evaluates original690dc0 scene19..25 rules directly: validated
co-op singleton state!=5, original function lock clear and owned release
policy. It does not depend on intercepted function re-entry from inside a Gum
observer. Canonical scene/release pairs are checked; active-party blocks are
preserved.

Test15/build60917 FINAL revision2 compiled source7753a1a on macos-15 run
40649345403/job122685514323: all78 programs passed, including60 footer
policy assertions. Actual reader validates41 sites/82 invocation contexts.
Native sections remain unchanged except explicit41 hook words.

FINAL IPA: outputs/ios-private-test-15-r2-thin/
SAOMD-iOS-Test15-FooterFix-unsigned.ipa,15,554,361 bytes, SHA256
bde8fe0d02b178033d9673d3beef96741d92ba919042f217f204be4895faaa0f.
Use this FINAL revision2, not the earlier unpublished Test15 artifact. Install
over Test14 using the same iloader signing account; never uninstall/reset.
Persistent resource/art manifests unchanged; no game-resource recopy required.

Physical footer validation still pending: open Multi/equipment Scout/Ability/
Blacksmith and inspect footer_refreshes/footer_entries_restored/rejections.
Check catalogue requests after Scout entry; do not claim draw delivery ready.
Check existing_coop_sdk_tracked and sdk_connect_calls when real co-op creation
is attempted. These diagnostics do not prove a successful Photon connection. Scout draw and Shop
drivers, reward/progression and full startup integration remain unfinished.

### Test14: wrong cached flag causes premature Character completion event

Direct USB diagnostic read on28 October confirms physical Test13/build60915:
owned inventory_reads1/rejections0, party_reads0, owned release checks2848,
all function_lock_1..18 false, native scene11/15 true, co-op state1. The read
was accepted; this run is not blocked at roster ownership, capacity or the
Party availability predicate. No successful Photon connection/room exists.

Root cause found in our Test13 combined-read reply: success=true,cached=false.
Original cached utility branch403400..40342c passes true,true. GameApi's
Character consumer4276bc forwards the cached flag through3fe04c to4026a4.
At4026e4 false chooses immediate dispatcher4027a8; true selects original
Cocos delayed-action construction4026e8..40283c. A synchronous read must keep
that cached flag so its UI event is scheduled as in the original implementation.
Test13 could dispatch before the requesting UI installs its listener, leaving
its connecting overlay and other buttons blocked. Fix ONLY cached=true.

Regression emulation executes the ORIGINAL cached utility, Character consumer
and dispatcher branch: original cached and Test14 choose scheduled-Cocos;
Test13's false flag chooses immediate dispatch. Payload remains the original
native character registry; every GameApi byte unchanged. Actual Cocos action
execution/UI not emulated, so the phone must verify the proposed timing fix.
Existing signed profile-event observer now counts Character completions and
those carrying the deferred flag. No new hooks, grants, account/formation or
quest-progression writes.

Test14/build60916 compiled source9e8fc14 on macos-15 run40628980763,
job122620627945; all77 test programs passed. Compiled combinedRead20dd4
now stores w8(value1) into the cached argument byte, versus Test13 storingwzr.
Actual reader validates39 graft sites and78 invocation contexts.
Thin IPA15,552,265 bytes; SHA256
d7490b4f0fd80b1703004a929e17b684db36cebe67f7668d6b383ded5c4ca5b9.
Install over existing startup3 using the same iloader account. Do not uninstall
or reset; cached resources remain. Phone UI validation is still pending.

Read-only pre-Test14 phone checkpoint valid=true; selected formation and full
party-member rows match the previously saved Test12 copy. Raw files stay in
outputs/ios-test14-integration/private and are not committed or uploaded.
Next phone test opens Character Party once without editing members. Check
character_completion_events and deferred_character_completion_events alongside
accepted inventory read count. If it opens, return to Town and test one formerly
locked button; Mission and quest progression gates must not be forced.

### Test13 candidate: owned Party read and inventory utility

User confirms Test12 still hangs opening Character Party and buttons remain
locked. No current-party selection request/menu read reached the Test12 hooks.
Original Party refresh is driver slot23 fetchUserParties1d8200 -> original
GameApi callback4277f8 -> fetchUserEquipmentsAndCharactersUtil4032c8. The
selection acknowledgement is later and cannot repair this earlier chain.

The Party read hook verifies owner/context, exact GameApi callback11b89b8 and
captured owned ID/master sets, plus original formation/equipment witnesses.
It returns the SAME normal/extra GameApi vector addresses. Native4277f8 has
explicit pointer-identity checks and skips assignment for those addresses.
Original callback emulation reaches the inventory utility without changing any
GameApi byte or calling vector assignment. Empty extra parties are preserved.

The utility hook returns its documented borrowed native equipment/character
vectors directly to the existing combined callback. It does not invoke the
legacy equipment callback429a0c, which first calls400988 to destroy current
owned equipment even before comparing vector identity. Never return borrowed
equipment to that destructive callback. No native pointer/model is freed,
replaced, copied or selected by this read path; no server grant/save write.
If owned ID/master sets differ or witnesses fail, return explicit failure.
Future newly delivered inventory requires an authenticated allowlist refresh
before these hooks may serve it (not yet wired).

Menu scene availability690dc0 is observed without overriding its result.
Diagnostics distinguish actual same-owner release checks, per-release result,
per-scene result and saved native function locks. These observations are for
remaining footer-lock diagnosis; do not claim all buttons fixed or force state5.
Test13/build60915 compiled from fd0e480 on macos-15 run40626849813,
job122613731402. All77 test programs passed. Actual compiled reader verifies
39 signed hook sites and78 trampoline invocation contexts. Native section
bytes preserved except those explicit hook words.

Thin IPA15,552,402 bytes; SHA256
68f72d6caf835a07108f93305fd649e98574a87c1ee54283cb7d47a8d08a7707.
Install OVER existing startup3 using the same iloader signing identity, never
uninstall/reset or recopy resources. Phone validation remains pending.
The next check opens Character Party without editing members, returns Town
if possible, then taps Scout once and exports diagnostics while the failure
is visible. Party read counters, inventory rejection count, owner-release
checks, scene results and function locks determine the next action.
This is not full feature restoration: draw/shop dispatch, Mission progression
and receipt UI, startup tutorial and live co-op still require integration.

### Physical Test12 export received28 October2026

Build60914/revisionowned-menu-capacity-v5 is installed. Registered retained
profile accepted, party_capacity100 physically observed,41,905 resource cache
ready/missing0/bad_hash0. Profile failures0. There are10 checkpoint writes
and2 rejected captures with no exception reason; do not claim all saving is
verified or invalidate the last complete checkpoint based on capture failures.

Feature checks4510 prove release hook execution. Party requests0 and menu
reads0 mean the intended Party/menu handlers have not been exercised in this
export. Native co-op state1 refutes the proposed phantom state5 explanation
for this capture: do not force/reset NetworkLogic state or bypass footer gates.
Native clients0 at export, but64 observed frames imply a tracked client existed
before retirement; no native connect success, room creation/join or packets.
Further UI-dispatch/lifecycle tracing is required, not another missing-asset
or missing-owner diagnosis. User asked whether buttons remain locked versus
Party hangs; awaiting current Test12 screen description.

Diagnostics source now derives candidate from installed CFBundleVersion and
renames the false-positive account_or_formation_changed_by_bridge field to
native_account_ownership_bound. Formation mutation is not tracked by that
flag. This metadata fix is source-only for the next functional build; do not
ask for a label-only reinstall. No player data or database mutations performed.

### Test12 candidate: missing capacity and unacknowledged current-party selection

Physical Test11 loads the registered owned profile and the user reports no
crash. It is not feature-complete: menu reads and SDK connects remain zero.
Read-only checkpoints show party_capacity0, unchanged selected formation,
wallet and roster; backend has no story clears for this isolated iPhone.

Original supplied iOS DummyDriver::fetchUser1d6550 sets protected capacity100
at1d6604..1d660c. The owned importer omitted it. Repair only missing/zero
capacity through the original decoder and validated profile/resume path.
Preserve positive capacity, all members, selected ID, wallet and progression.
This is a verified offline compatibility baseline, NOT a recovered online
rank/capacity formula.

Original updateCurrentPartyId1dcb20 is an empty return. A signed hook now
acknowledges ONLY the already-selected same-owner formation using original
GameApi callback11b8bb8. Other selections return failure rather than hang or
silently change the formation. Full formation-edit transaction persistence
remains pending. Counters distinguish requests from accepted acknowledgements.

Original releasePresence4fd7ac hardcodes offline mask2f5e. Verified-owner
replacement removes only permanent exclusions6 (equipment Scout) and8
(co-op), retaining original function locks and all other release decisions.
Mission1 is not forced open and no story completion is synthesized. Footer
native co-op state is observed without creating/changing its singleton.
Do not force state5 or globally switch the native offline predicate: that
would select the unsupported original real driver and lose the owned binding.

Native draw and Shop dispatch remain absent, quest/reward hooks incomplete,
Mission unlock/receipt UI recovery and two-device co-op require further work.
A successful Apple build is not physical feature validation. Test12 compiled
source ca6c44b on macos-15 run40489167946, job122138461241: 77 test executables
passed, including124 new policy assertions and113 escaped-proof checks.
Original decoder emulation repairs capacity100 while preserving formation2
and every other numeric field; no physical save was written. Actual compiled
graft reader validates36 sites and72 invocation contexts.

Test12/build60914 IPA is15,549,371 bytes, SHA256
eaeca5f27fdd6e8de154ff8d2f9068602418dbe1c6d4cdd02ce3c7d248ba520a.
Same startup3 bundle: install over existing with the same iloader signing
account; never uninstall/reset or recopy the3.33GB persistent resources.
The package is a physical candidate, not proof every feature is restored.

### Test11: delayed Photon proof reads temporary installer closure

Physical Test10/build60912 crash at17:00:02 SGT is SIGSEGV/EXC_BAD_ACCESS0x98
in ownedNetworkContext+36 (bridge0x18c7c4), called by Photon Runtime::ready and
its native network constructor. The runtime argument is0x30. Original compiled
escaping block0x18ce60 loads a captured reference, then dereferences it before
calling ownedNetworkContext: a copied Objective-C block nested inside the
reference-capturing temporary C++ installer retains its stack reference.
This is a distinct callback-lifetime defect, not another missing-resource or
missing-account diagnosis. The supplied export precedes profile loading, so
its all-zero request counters do not describe the later crash.

Read-only phone checkpoint inspection after this run confirms valid=true,
one owned starter, unchanged selected formation/preference and wallet0. Thus
Test10's quarantined checkpoint recovery progressed; do not reset it again.
Private crash/account files remain local. See sanitized escaped-proof report.

Source ac53dd4b5814b5bfad07982d797e70efb524a9f8 constructs an explicitly
copied runtime-value proof before entering the C++ installer, and captures
runtime/proof by value. Both menu and Photon installations receive that stable
proof. New ASAN/use-after-return regression invokes the retained proof AFTER
the creator/installer return, churns stack storage, copies it again and checks
retirement. Diagnostic label now Test11/revisionretained-owner-proof-v4;
IPA build60913, same startup3 namespace and persistent resource manifests.
Mac run40478209787/job122101605553 succeeded:75 suites,113 delayed-proof
assertions with ASAN use-after-return enabled. Actual compiled block loads both
validator/context directly from its retained storage (ldp; br), with no expired
installer-reference load. Compiled graft reader passes34 hooks/68 contexts.
IPA15,547,820 bytes, SHA256
2ff41308535d4c9d9f32972e82cfa80673876f9ea73809a6709717485b36b85e.
Install overTest10 with same signing account; NEVER uninstall/reset.
Physical fix unverified;
all previously documented Scout draw/Shop/reward/co-op gaps remain.

### Test10 integration: actual quarantined checkpoint blocks all profile/menu activation

Connected-phone Test9 diagnostics prove the thin cache works:41,905 files,
241 hash checks,1,932 resolutions, zero missing/bad hashes. All profile attempts
instead reject org.saomd.profile-resume/code20, with no native user, no owned
binding and zero Photon attempts. Read-only bridge checkpoint inspection proves
valid=false, matching enrollment/owner and unchanged selected formation. Old
capture rejection invalidated the last complete snapshot; do not delete it or
create a replacement player. No credentials/private phone records were uploaded.

Source dfaf679beb80e36baf611f229f3183f6997296bf revalidates a quarantined
candidate's existing digest/owner/enrollment, authenticated cloud merge, original
parser and complete native readback. Normal reads still refuse quarantine;
wrong owner/enrollment, corruption, changed formation revision and conflicting
wallet remain rejected. Failed live captures preserve the previous complete
checkpoint. No direct device save/formation repair was performed.

Six additional signed driver sites are recovered through named iOS RealDriver
closures: Scout catalogue, Mission list, Gift page, individual/all Mission claims
and Gift claims. Menu hooks activate only after verified native ownership,
independently of SDK success. Read callbacks freeze owner/native-user context;
claims retain the existing intent/readback/ACK/no-replay guard. Scout refresh
preserves original function locks rather than replacing them with an empty set.
Original progression is retained; no quest clear or reward is synthesized.

Recovered546 original Scout top images plus the existing default were verified
against local archive hashes and copied into NEW persistent ios-scout-art-1:
547 files/131,595,058 bytes. Signed manifest is packaged separately; runtime
checks per-file size/hash/canonical path before display. Static art copying did
not touch accounts, formations, native saves or backend data.

Initial macOS run40475217445 passed74 suites, including33 checkpoint recovery
assertions, then failed only final link (missing C linkage declaration for the
new Objective-C Scout art helper). The declaration is repaired in dfaf679;
replacement run40475925591/job122094004224 succeeded with74 suites and33
checkpoint checks. Actual compiled graft reader verifies34 hooks/68 contexts.
Bridge13be575083727d875a65600933266b96fb233e24f5cd8ac193b7bc85b77cc1da.
Test10 Thin IPA15,547,593 bytes; SHA256
dea421647c83520365ee63ef6530a4a6e9d80a059f4de2fd5359820a8ebe2532.
App build60912, unchanged startup3 bundle. The compiled diagnostic candidate
label remains Test9; identify this candidate by app_build60912,34 graft sites
and account_menus diagnostics. Correct the cosmetic label in next source batch.
Three remote artwork hash samples match; all547 source hashes verified.
Install over existing app with same signing account; NEVER uninstall/reset.
Physical runtime verification remains pending; do not deliver the failed build.

Remaining: actual phone startup/Quest/menus and claims must be tested. Standard
Scout draw service is still not driver-hooked; Shop has no native runtime hook.
Complete quest/reward save integration and live two-device co-op remain pending.
Gift paging currently reads the first page on reopen; subsequent cursors and
UI-only already-applied claim recovery still need implementation. No claim of
complete online restoration or original progression verification is warranted.

### Test9 Thin: actual small installer and Link Start crash repair

Current user policy: **Keep original progression; restore every feature.**
Do not globally unlock quests, reset an account or substitute party formations.

Three local Test8 QAGL crash reports identify SIGABRT/doesNotRecognizeSelector
in StartupRuntime checkpoint, bridge offset 0x186028. The identity field is an
NSString, but the timer called unsignedLongLongValue (an NSNumber selector).
This also explains the earlier stage96 caught checkpoint failure. Test9 uses
the validated decimal-string identity decoder and contains both Objective-C and
C++ checkpoint exceptions. The earlier wallet-notification explanation alone
was not the established cause.

The deliverable is a genuine 15,516,923-byte IPA, not a patch rebuilding a GB IPA:
outputs/ios-private-test-9-thin/SAOMD-iOS-Test9-Thin-unsigned.ipa.
SHA256 15d19143d989357c965fc84c3e2e90b527a9f49bccd5d68cb30017acdc368689.
Version60911, unchanged startup3 bundle. A one-time read-only-source copy has
completed into the existing phone's NEW Application Support/SAOMDResources
folder:41,905 files/3,329,810,499 bytes,45 remote hash samples, all remote sizes
checked. No native account/save/formation files were read or changed by copying.
The signed native FileUtils listener resolves only pinned manifest resources,
checks hashes on first use, rejects traversal/symlinks and retains empty en/
bundle directory metadata. Manifest c901e381b815b93f37b60a19f26a8ef5798c23bcd5676a33b3679d8571b8b4ea.
Install OVER Test8 using the same iloader signing account; NEVER uninstall or
reset: the resource cache and existing save must remain in the app container.

Compiled source7bba1a1c05bd4e2d83b481ac8ced7ff2c0d3e8db, packager a4f6d9d;
macos-15 run40471726659/job122080176782 succeeded with74 suites, including19
asset checks and32 owned-acceptance/string-ID checks. The actual compiled bridge
and graft reader pass28 hooks/56 invocation contexts. Archive integrity passed;
original native sections remain unchanged except28 hook words. See sanitized
build and packaging JSON reports alongside this document.

PHYSICAL BOOT IS STILL PENDING. No claim that all online features work:
startup/profile and Photon runtime routes are installed, but Scout list/draw,
Mission/Gift/claim adapters currently have no live menu caller; Shop is not yet
hooked, and complete progression/reward receipts remain unfinished. Co-op needs
a real two-device test. Preserve original progression while wiring these.
Next: user installs the 15.5MB IPA over current, presses Link Start once and
exports diagnostics. Inspect profile acceptance, external_resources ready/hits/
bad_hash, Town and Quest/restart before calling startup fixed. Keep all accounts
and selected formations unchanged; Android remains untouched.

### Test7 stage96 / Test8 checkpoint commit candidate and small update

Physical export4B898919 proves Test7/build60909/revisionprofile-rejection-trace-v1
started cold resume with nativeUID1/empty API and failed at stage96, after the
original parser's full model readback/adoption and registration marker repair,
before native profile acceptance or Photon installation. One retained-profile
request was pending at export. This is a checkpoint-finalization failure, not
evidence of a missing registered UID. The specific inner failure was swallowed
by the prior catch-all live-snapshot helper; do not assert a proven SDK cause.

Test8 commits the complete, pointer-free observed snapshot already compared to
the original parser readback, then restores the wallet through the original
setter. The setter emits a synchronous UI event; avoid recapturing every
protected native model inside that notification. Retained refresh also commits
before emitting wallet/profile notifications. A shared pure checkpoint builder
checks owner/identity, stable mapped roster, native levels, selected formation,
wallet and JSON validity. Disk write plus readback equality are required.
Continuous live checkpoints use that same builder. No ownership proof is
bypassed, account created, formation substituted or new reward delivered.

New rejection codes961..967 locate DTO/owner/mapping/formation/roster/JSON
validation;968 is atomic checkpoint write,969 is persisted readback mismatch,
970 is the original wallet notification. Native acceptance codes stay separate.
This is a fix candidate; on-phone startup, Quest and live co-op remain unverified.

Compiled source65cb0e90646ab977c90436e74c228fcc0339de7e, macos-15
run40463721663/job122054055955:73 passing suites,17 checkpoint assertions.
Actual bridge reader validates27 hooks/54 contexts. Bridge SHA256
64a39d350c10cc09ef8e69b587be45e526e65fe3986bc55642555c7eea49fb0a.
Test8 uses the same startup3 bundle, version60910 and revision
verified-checkpoint-commit-v2.

At the user's request, deliver the LOCAL small update ZIP in
outputs/ios-test8-update/SAOMD-Test8-Small-Update.zip (3,330,058 bytes).
It contains only Info.plist/native bridge replacements plus a stdlib Python
helper and local launcher. Exact base is unsigned Test7 SHA256
b470167572649d4929ee405425c431c94c988d47cbd22f579ceb2eca18602a91.
Six tests cover changed files, resource reuse, wrong-base refusal, no overwrite,
corruption and path traversal. Real apply rebuilt and verified45,987 ZIP entries,
preserving all45,983 original resources and original grafted executable. Rebuilt
IPA SHA256750093aae09d386b563d271b1ffc86ae5cea2cab36777d830a125123f38c3555,
2,785,602,120 bytes. Small-update transfer is NOT incremental device installation:
iloader still signs/transfers/installs the complete rebuilt app. Never imply
that this removes the user's approximately20-minute installation. Keep unsigned
base files; do not uninstall/reset the existing app. All assets/binaries remain
local or in the existing compiled bridge release; no player save was uploaded.

### Test6 physical report F48E29D8: profile rejection remains

The installed app reports60908/Test6, seven profile errors, last domain
org.saomd.startup.profile/code1, zero successful profile replies and zero SDK
attempts. Read-only database verification proves native UID100000396 maps to an
existing player with one inventory row. Read-only phone inspection proves the
same account/enrollment checkpoint remains valid, matching that UID, one owned
character and selected formation1. The original register_user marker is now1;
checkpoint preferences also contain1. No database/device save/formation write
was performed during this investigation. This is not evidence of a missing UID
or a player-cap failure. Do not reset/register another account.

The last-error-only export can obscure the first post-adoption failure behind
later refresh failures. Source now retains eight profile error records, request
UID/native-presence/empty-profile state, exact retained-refresh steps101..118,
and exact native acceptance rejection codes (1 scope/flags,10 native roster read;
21 enrollment,22 ledger phase,23 owner,24 registered owner,25 registered code,
26 multiplayer identity,31 native user owner,32 name,33 rank,34 rank experience,
35 complete formation witness,36 formation owner,4 mapped roster).
These diagnostics preserve the existing guards and perform no account or
formation changes. They do not constitute a verified loading/co-op fix.
An outstanding file-path check distinguishes the earlier Test6 package from
the final ios-private-test-6-r2 package; both used60908 and candidate Test6.

Final Test7 source `3fff21bdb4f5ff340ed1d712ab08ba470c59f4a2` compiled on macos-15
in run40456974761/job122032465270:72 passing suites,27 native acceptance checks.
The compiled reader finds all27 normalized hooks and delivers54 contexts.
Bridge SHA256 `0426f5c3406ad97992160a2cd7a3f2be2fcd8e5e4b1faade29576dea9b9af3f0`.
Display Test7/version60909, same startup3 bundle, diagnostics revision
profile-rejection-trace-v1. This batch diagnoses the rejection; it does not
change acceptance rules or establish a loading/co-op fix. Do not represent the
existing account as missing, recreate it or bypass ownership checks.

Packaged local `outputs/ios-private-test-7/SAOMD-iOS-Private-Test-7-unsigned.ipa`:
2,788,153,868 bytes, SHA256
`b470167572649d4929ee405425c431c94c988d47cbd22f579ceb2eca18602a91`.
ZIP integrity and45,983 original resource CRC/size checks passed. Only this
Test7 package was prepared for delivery. Install over the current startup3 app
with the same signing account, try Link Start once, then export diagnostics.
Do not uninstall or clear native saves. The next trace must precede any claim
that the profile rejection, Quest navigation or live co-op is fixed.


### Test5 final activation failure / Test6 profile-network separation candidate

Final Test6 source is `5ebe9f4b5840e4cd67d2456cc9c4837fe1ee18d8`, compiled
successfully on macos-15 in run40451197335/job122014069433:72 passing suites,
including28 profile/network/marker checks and18 current native-owner acceptance
checks. The earlier run40449111899 compiled the preceding source and is
superseded for delivery. Final bridge SHA256 is
`f759868e47814e229b05466fdedf55ce38bea97e14e4de3cf66cc7105a182647`.
Its actual compiled reader recognizes all27 normalized graft hooks and delivers
54 invocation contexts. Native parser emulation additionally preserves formation2,
metadata/skills/gear/titles and zero items with poisoned native allocations;
the original registration-marker repair preserves unrelated preferences.
Physical Test6 startup, Quest navigation and live co-op remain unverified.
No new account or formation edit was performed; private phone backups stay local.

Deliverable: local `outputs/ios-private-test-6-r2/SAOMD-iOS-Private-Test-6-unsigned.ipa`,
2,788,152,846 bytes, SHA256
`f78d64a8a4f01b83921f4c94c5bb31c8ef18895f2becfc8207d991e9f9ad9a94`.
ZIP integrity and45,983 original resource CRC/size pairs passed. Same startup3
bundle, display Test6, version60908. Install over Test5 using the same signing
account; do not uninstall/reset. Check Town, Quest navigation and reopening,
then collect diagnostics before calling profile recovery or co-op verified.

Export86E2B354 confirms Test5/build60907 passed the earlier ID-width/readback
check and reached stage90, with9 failures and3 Town observer calls. Read-only
House Arrest inspection additionally proves a valid owned-profile resume
checkpoint, adopted-account snapshot and saved numeric UID existed; selected
formation remains1. The last failure is after saved native ownership, in the
multiplayer activation callback. Its exact SDK/hook subfailure was not recorded
by Test5; do not claim it was fixed or that live co-op worked.

Test6 separates critical profile acceptance from SDK activation. It retains the
verified native-owned binding even if SDK installation fails, so later Quest
profile refreshes can acknowledge actual owned data instead of raising P100101
because of a separate multiplayer failure. SDK activation retries on the main
queue outside the profile-event listener and once through the timer, with a
three-attempt bound. Every retry retains owner/enrollment/UID/driver/roster
checks; partial hooks roll back. Diagnostics include proof booleans, install
stage, exact hook offset/result, SDK pin checks and separate failure counters.
Final profile retention now revalidates the actual adopted UID, roster, name/rank,
formation and account/enrollment record instead of a pre-adoption scene generation
or driver pointer. SDK routing retains its separate current-driver proof. This
prevents an already committed valid profile from being rejected by a later scene
change without accepting foreign/mismatched model data.
An empty or foreign native API no longer invalidates the saved checkpoint during
scene shutdown; nonempty unsupported owned state still remains protected.

The original callbacks write register_user=1 as a registration marker, not an
account UID. This batch repairs only the earlier bridge-written SAME owned UID
back to1 after authenticated native ownership proof, preserving other settings
and all formations. Actual GameApi UID and the owned checkpoint keep the wire
identity. Foreign/malformed marker values remain rejected. The source-level
registration contract and original setter/readback are tested, not guessed.

Test6 uses the same startup3 bundle, version60908. Compilation and physical
verification are pending; startup/Quest availability and multiplayer status must
be assessed separately. No account/party/database reset or new registration is
part of this repair. Private device backups remain outside Git and uploads.

### Test4 physical rejection and ID-width repair / packaged Test5 (27 October)

Export9846ADE1 confirms Test4 code loaded: all27 grafts/startup hooks installed,
no new registration, but5 profile failures, last resume stage70, no handoff or
Photon activation. The old fixed diagnostic candidate label still said startup3;
Test5 reports its actual candidate and app build60907 while retaining that bundle.

The failing resume readback copied8 bytes from auto wire, whose API helper returns
uint32_t. Its unrelated upper stack bytes could therefore become part of the fake
GameApi64-bit owner and fail the native ownership checks before handoff. Fix:
explicit uint64_t conversion and a shared borrowed readback builder taking the
identity by value. A new sanitizer regression includes nonzero adjacent bytes,
proves the old copy would disagree and checks zero extension, all section pointers,
wallet and input immutability. Further stage71..78 diagnostics distinguish the
remaining checks without weakening them. No existing account/formation/grant is
reset, and no consumed initial import is replayed.

Original parser checks additionally exercise poisoned native allocations to avoid
assuming fresh malloc memory is zero. Source64134b4 compiled in macOS15
run40386703277/job121796771831: all70 suites passed, including20 view-width
assertions. The actual bridge passed27 normalized hooks and54 entry/return
contexts. The Test5 ZIP is valid and all45,983 original resource CRCs/sizes are
preserved. See ios-build-40386703277-validation.json and
ios-private-test-5-packaging.json. Physical Test5 verification is pending.
The new helper validates the parser's private objects;
it never replaces or deletes currently loaded roster objects.

Test5 uses version60907/display Test5 with the SAME startup3 identifier and
iloader team suffix. Install as an update with the same Apple ID; do not delete
Test4 or create another account. Unsigned IPA SHA256:
`85cfa8753cfb4226d31432d69187918ffcea34838a1f8d1b3b71db6b2cd0395c`
(2,788,147,324 bytes). No account, formation or database change was made in this
repair. First verify Town, Quest navigation and cold restart; full gameplay and
live co-op are still separate physical verification steps.

### Shared profile refresh and owned roster resume candidate / Private Test 4 (27 October)

The physical Test3 export confirmed the first owned import, but cold restart and
Quest navigation then produced P100101. Test3's consumed-import guard correctly
refused to replay the initial party. The later refresh path still called the
unlocked offline delegate. Both paths now have separate owned-profile handling:

* In-memory refresh retains all live models after same-owner roster validation,
  refreshes Photon authorization and emits the original profile success event.
* Empty-memory restart restores an account/enrollment-bound local roster
  checkpoint through original parser5a5d14. It includes every normal formation,
  selected ID, character progress/metadata, checked skill cells, equipment and
  assignments, titles, items including zero objects, UserInfo and wallet.
* Native settings come from AppDefault's actual encrypted-settings map, not
  NSUserDefaults. Only the verified legacy register_user alias is rebound;
  selected formation, tutorial settings and other original preferences remain.
* Test3 migration requires its delivered original-import proof, same owner,
  enrollment/wire binding, untouched starter backend state, selected formation1
  and the old0/1 cached login alias. It does not register or grant another player.
  After migration, a missing/corrupt checkpoint cannot use that legacy alias.
* Checkpoints are local, atomic, integrity-checked and protected; saved cloud
  baseline and native changes merge only when nonconflicting. Unsupported
  extra-party layouts and missing draw materialization are refused, not reset.

Wallet/name/rank refresh uses the same three-way merge before updating native
values, preserving unrelated UserInfo and the selected formation. Diagnostics
report the failed resume stage without exporting credential or profile values.

Original-code emulation verifies formation2/multiple formations, guild64 tags,
equipment assignment/favorite, titles, zero-item constructor recovery, all10
base cells, distinct active/passive skill levels and event-only model retention.
See tools/verify_ios_profile_resume.py. Source b32a9e3 compiled successfully on
macOS15 in run40382203610/job121781102688: all69 suites passed, including25 resume,
15 retained-profile and18 native-JSON assertions. The actual compiled Gum reader
passed all27 normalized hooks and54 entry/return contexts. The original minimal
UserInfo defaults also pass the checkpoint's nonnegative-field preservation check.
Physical resume verification is pending. This is a roster resume contract;
it is not a claim that all quest/mission/Scout receipts or co-op are verified.
Private Test4 updates the SAME startup3 bundle; existing apps/accounts must not
be deleted. No actual phone saves, credentials or IPA are uploaded to builds.

Unsigned local IPA SHA256:
`aa9b501aab74bf14e1802fb6f649778e2a947cb95c2f7ca752f1fb63d1ef3cb0`
(2,788,146,990 bytes). All45,983 resource file CRCs/sizes and the full output ZIP
were verified. Version60906/display Test4 retains the startup3 bundle and normal
iloader team suffix. See ios-private-test-4-packaging.json and
[current build](https://github.com/beatercafe/saomd-ios-build/actions/runs/40382203610).
The superseded macos-latest run40380313692 was canceled after11 minutes queued;
its source was not packaged. The supported macos-15 runner completed normally.

Read-only app-specific USB backup and database checks confirm the current iPhone
owner still has its existing pristine11001/level1/copy1 starter, revision1 and
zero diamonds. All5 registered accounts remain present (plus1 legacy unregistered
row); no account, wallet or formation was edited. Current iPhone selected1 and
legacy alias match the bounded Test3 migration; Android formation2 is untouched.
The private local backup includes original encrypted settings, release_direction
and existing bridge records. Its contents are not committed or uploaded.

### Native startup save detection repair / Private Test 3 (26 October)

Physical Test2 accepted iloader's signed identifier and all27 grafts, but stopped
with existing-or-unknown-save. Read-only House Arrest inspection of that test
app found iOS dyld/URL/GPU caches, SmartBeat/Adjust initialization files and five
SDK-only preference keys. The old predicate counted every cache/support entry
and every preference as game data. No bridge registration or native save write
occurred in that blocked run.

Further read-only inspection found encrypted native files under Application
Support/memories/json/app_data/user_default and release_direction, written
AFTER the blocked startup. They are actual native save state, not merely asset
cache, and must not be ignored or cleared. The old test app remains untouched.

SAOStartupSaveInspection now classifies exact observed SDK/system names and
expected file/directory types, counts unknown entries per area, and preserves
strict refusal of encrypted app_data, legacy UserDefault.xml, game/unknown
preference keys, unknown files, unreadable paths and symbolic links. It never
exports preference values or edits a save. Diagnostic save_inspection contains
only counts/flags. Facts use explicit CFBoolean boxing as required by admission.
Existing enrollment, owner, credential and formation checks remain unchanged.

Private Test3 uses a fresh org.saomd.revival.private.startup3 namespace (normal
iloader team suffix accepted), preserving Test2's native save and all older apps.
Source7f6670d compiled in macOS run40314249649/job121542744093: all67 suites passed,
including66 startup save-inspection and71 private bootstrap assertions. The
actual downloaded ARM64 Gum reader passed all27 hooks and54 entry/return
contexts under emulation. See ios-build-40314249649-validation.json.

Unsigned local IPA SHA256:
e24c273f147dcf1c224b514e72f6bee2174e48a9f4c0e3ebb7fff007eca184b6.
All45983 preserved file/resource CRCs/sizes and full ZIP integrity passed.
See ios-private-test-3-packaging.json. Physical Test3 startup/profile activation
is PENDING, not established by host tests. Full cold resume, original download/
tutorial scene completion, live co-op and feature parity limitations remain.


### iloader signed-identifier repair and Private Test 2 (26 October)

The phone export from Private Test1 contained all27 grafts, but startup was
blocked with wrong-namespace. Upstream nab138/isideload source at065e852b,
isideload/src/sideload/sideloader.rs:111, appends .<teamID> to the original
bundle ID before signing. The exact-only private policy rejected this result.

Sourcee824bd1 accepts only the two explicit private pilot IDs, optionally
followed by one ten-character uppercase alphanumeric team suffix. Other apps,
diagnostic bundles, malformed suffixes, extra components and missing grafts
remain refused. Diagnostics now include the actual installed bundle identifier
and label a blocked private candidate separately from the old diagnostic probe.

Private Test2 uses org.saomd.revival.private.signfix1 (display name SAOMD Online
Test2) so offline saves created by the blocked first pilot are not converted,
deleted or mistaken for fresh enrollment. Its Keychain service uses the matching
canonical pilot namespace. Existing native-save/formation and owner admission
checks are unchanged. Existing apps and accounts were not accessed by this build.

macOS run40307567339, job121520360776, passed all66 suites and the device ARM64
link, including67 private bootstrap assertions. Downloaded bridge SHA256 was
locally verified. The actual compiled Gum reader passed all27 hooks and54
entry/return contexts under emulation. See ios-build-40307567339-validation.json.
The unsigned local IPA passed full ZIP integrity and preserved45983 original
resource/file records. See ios-private-test-2-packaging.json. No game binaries
or player data were uploaded; the build mirror received source and synthetic
tests only. Physical startup/co-op validation is still pending; full cold resume
and other previously documented feature gaps remain unfinished.

### Automatic private startup and co-op hook activation (26 October)

Source34984da passed all66 host suites and the ARM64 bridge link in macOS
run40299552821, job121493783039. Evidence:
`ios-build-40299552821-validation.json`. New checks include40 private admission,
save drift, same-owner continuity, zero constructor HTTP and profile-driven
registration assertions, and14 loaded-image fingerprint/bounds assertions.
The source-only build and synthetic transports accessed no production player.

The bridge constructor now calls PrivateOnlineBootstrap BEFORE original startup.
The dedicated bundleorg.saomd.revival.private automatically selects the private
policy without a manual switch. Existing diagnostic/other bundles stay disabled.
An explicit Info override can disable the private pilot; PrivateOnlineInfo.plist
is an optional configuration fragment, not a manual requirement. Activation
requires the full27-site Darwin20 graft set, a main-thread constructor and six
unchanged original ARM64 entry fingerprints within validated Mach-O TEXT bounds.
Packaging must still SHA-check the complete original image; these runtime word
checks do not replace that packaging check or a physical-device hook test.

Before any game startup, the coordinator reads only its separate Keychain
service and local enrollment metadata, inspects preferences/legacy/cache/save
presence, and either observes a genuinely empty namespace or validates the
same enrollment, credential fingerprint and bound owner. An OBSERVED intent
cannot authorize a save/formation that appeared before registration. Invalid,
orphaned or unknown data is left untouched. Startup installation is transactional;
bootstrap itself sends no registration HTTP and never replaces a native save.

If offline startup skips its original registration driver, the ACTUAL native
profile request now captures its callback, finishes the same fresh enrollment,
saves the original registration receipt, then requests the owned profile. It
does not create another account on a retry. Already registered native driver
flows use the same saved owner. Initial UID0 is accepted only with an empty
native API; a populated profile cannot use that exception. The pristine native
materializer and pre-scene proof then automatically install all21 Photon hooks.
Thus automatic constructor-to-startup-to-owned-profile-to-Photon wiring is now
present in production source, rather than an uncalled factory.

Diagnostics include admission reason, actual startup/Photon hook state, native
client/frame/message counters and the evidence for a verified backend profile.
The dedicated private build refreshes its local diagnostic file every5 seconds;
the existing diagnostic app does not start this private timer or backend path.
backend_connected means a verified owned-profile response was loaded; native
Photon connection success counters are separate and do not prove a full battle.

Private Test 1 has now been packaged locally at the user's request, using
build_ios_private_test.py, the verified compiled bridge from run40299552821,
all27 Darwin20 sites and bundle org.saomd.revival.private. Packaging evidence:
ios-private-test-1-packaging.json. The unsigned IPA is2,788,104,158 bytes,
SHA256 c9f8a6d8c5dee0dcd656654606883ff5c0e90b96e817aeb2d2ac6419c8eb90a8.
ZIP integrity and all preserved resource CRCs/sizes passed. The actual compiled
reader accepted all27 normalized hooks and delivered54 entry/return contexts
under emulation. No physical-device, live battle or cold-resume claim is made.
The IPA remains local and requires signing by the user's iloader setup. It was
not installed by the agent. Existing apps/accounts/formations were not accessed.
The old build_ios_hook_probe.py remains a two-observer diagnostic packager.

Complete cold resume after later account/party changes remains unfinished:
IMPORTING/DELIVERED first-import markers still cannot be replayed as party1.
The original resource/downloading/tutorial completion coordinator is also not
connected by this narrower hook bootstrap. Live two-device co-op remains
unverified. Do not confuse the new automatic hook entry with a completed full
startup restoration, restart recovery or an installed/playable feature IPA.

### First pristine owned profile materializer (26 October)

Source2715f7e passed all64 host suites and the ARM64 link in macOS run40294936516,
job121478589630. Evidence: `ios-build-40294936516-validation.json`. This adds32
pristine-starter/journal assertions and increases import carrier checks to45.

The profile driver now routes an empty native API with its initial alias0/1 to
FreshOwnedProfileService. The original callback is cloned BEFORE HTTP; its wire
UID is bound only after the authenticated identity arrives. The service requires
the independently observed fresh ledger, matching original registration, same
owner/enrollment/driver/request, no existing native model sections, and absent
or default1 OfflinePartyId. A populated save or selected formation2 cannot enter
this branch. The old alias cannot fall through to DummyDriver after ownership
has been bound in this namespace.

The builder accepts only the exact pristine registration starter contract:
master11001, one copy, level1, rarity1, rank1/exp0/diamonds0, favourite11001,
one backend slot and revision1. It refuses any Scout, level, currency, party or
revision change. It constructs one native characterID1 and fresh formationID1;
other native UserInfo/character values come from original constructors, not
guessed historical server account defaults. This is NOT an existing-save import.
No other account's party is selected or modified by this code.

The original5a5d14 parser and426350 consumer executed on that11001 payload in
the CPU fixture, including the signed integer tags emitted by NativeJSON. The
owned numeric UID, native character, first formation and pre-scene event were
verified, followed by original refresh/destruction checks. Evidence:
`ios-fresh-owned-starter-native-validation.json`. No native renderer, phone,
backend account or physical save was exercised by this fixture.

The local first-import journal saves PREPARED before parsing and IMPORTING
before changing the native UID or transferring objects. The success-event scope
confirms the adopted roster/formation, saves the stable ownership binding,
sets the pristine wallet to its confirmed zero using the original setter, and
activates Photon before the original scene can construct its SDK. Failed native
payloads are disposed; a scene that throws after transfer cannot cause replay.

IMPORTANT: IMPORTING/DELIVERED is a consumed first-import intent, NOT a complete
save snapshot. Cold startup refuses to replay it as an initial party. This
deliberately prevents the old formation1 reset, but full same-owner resume after
later changes is still unfinished. Automatic before-startup enrollment/resource
coordinator activation is also unfinished; bridge.m remains diagnostic observers
only. No online-enabled IPA was packaged/installed and live co-op remains
unverified. Do not claim this successful build makes co-op run on the phone.

### Live co-op activation ordering and native room teardown (26 October)

The production startup service now arms a synchronous owned-profile activation
scope around the original GameApi consumer. A fourth startup listener at3fe04c
accepts only successful events from426544 for that same GameApi/thread. This
point is after native roster/UserInfo adoption but BEFORE original scene event
dispatch, which can synchronously create/connect the Town SDK. Late activation
after the consumer returned missed that constructor. Original-code execution
now confirms the adopted owner, formation2, character ownership, event caller
and bool argument at this point. The readiness block captures the validated
wire UID rather than the previous offline alias. Failed installation restores
the previous activation proof; it never changes a formation to make proof pass.

Source063532c passed macOS run40291093898 with18 activation ordering, expired
scene, wrong API/caller, nested notification, thread isolation and reentrancy
assertions. Signed preparation covers27 sites:21 Photon,4 startup,2 observers.
`ios-profile-activation-hook-preparation.json` and
`ios-profile-activation-graft-reader-validation.json` check every graft and54
enter/leave contexts. The reader proof uses the previously downloaded pinned
Gum binary; it is not a physical phone test of the new bridge.

Source0804aef passed macOS run40291695474. Native SDK destruction now retires
only its bound party/session/generation, so result-to-Town transitions do not
depend on a final frame running. Local retirement precedes directory HTTP and
never submits cleanup using a replacement owner's credential. A verified
owned-profile refresh may extend native character authorization outside co-op,
without deleting or renumbering existing characters or touching formations.

Source24ddbfb passed macOS run40292147378. The actual SDK connect attempt is
associated with the directory action separately from successful room admission.
Failed connects can therefore be retired on original SDK destruction. If that
destruction occurs synchronously inside the original create/join success
callback, it is remembered until the directory action settles, then drained
once. SDK address reuse, old generations and stale callbacks cannot retire a
newer action. No joined/Ready state, actors, phase9 or positive slot is invented.

Source919451e adds incoming roster checks BEFORE the original consumer can
replace owned models. An offline unlocked list, changed native IDs, removed
members, changed owners or reset levels is rejected. Current selected formation
and all normal parties are compared against incoming owned references. Rejected
transient objects are released through original destructors only if none are
already owned by the live API. The ownership carrier marks transfer BEFORE
invocation so a throwing scene cannot cause double deletion. MacOS run40292801719
passed all63 host suites and the ARM64 link for this source, including25
pre-scene activation/preservation,23 early-destructor,47 controller,24 ownership
and22 payload-ownership assertions. Evidence:
`ios-build-40292801719-validation.json`. The production bridge changed, but has
not been downloaded locally, packaged or installed.

This wires the co-op activation and teardown paths for a VERIFIED native owned
profile. It does NOT create that first owned profile. The fresh account's full
native import/resume and automatic startup/resource coordinator are still not
integrated, and the bridge constructor remains diagnostic observers only.
Neither an online-enabled IPA nor a live two-device co-op session exists yet.
Existing accounts, saves and selected formations were not accessed or edited.

### Guarded first-profile import and original result-cache proof (26 October)

The user could not locate an original online iOS IPA or network capture. Continue
from the local unchanged build609 IPA and Android evidence; do not request that
same missing reference again or invent an original server response.

Source29bb0d5 passed macOS run40289237008, including37 new full-profile carrier,
numeric binding, durable-intent ordering and existing-profile preservation
assertions. The original5a5d14 parser and426350 consumer also executed in the
CPU harness: a synthetic empty API starts with UID1, binds its owned numeric UID
only immediately before the original consumer, and retains formation2 across
two imports. This is isolated validation, not a live account migration.

Source16b17e7 adds a second liveness check after preflight (before a parser that
writes preferences), and rejected-payload disposal. Original helpers400d04,
400988 and400c9c operate on private scratch GameApi fields. Virtual title and
character destructors and UserInfo41fee0 release only rejected pointees; the
original parser still owns and frees its borrowed vector buffers. Function-lock
entries are uint32 values, not model pointers. Full prevalidation rejects
aliased objects before any destructor. Portable sanitizer assertions and the
original CPU rejected-payload run passed, preserving the actual synthetic API
and selected formation2. Evidence: `ios-owned-profile-import-validation.json`.

MacOS run40289828582 passed all61 host suites (including39 import assertions
and the rejected-payload test) and the ARM64 link for source16b17e7. Evidence:
`ios-build-40289828582-validation.json`. The production dylib digest is unchanged
from the previous Find Party build because these new primitives are still only
instantiated by tests, not production services. Do not present the new successful
build as a newly activated runtime or installable feature IPA.

The ordinary QuestResult constructor1e0d58, consumer424d9c and cleanup400a04
now have an executable original-code proof. Success caches the result under
key0, a same-pointer retry retains one entry, a null failure emits failure while
retaining the previous cache, and cleanup destroys the result and tree node.
The synthetic profile/formation2 remains unchanged. Evidence:
`ios-quest-result-cache-validation.json`. This does not execute a full battle,
the Dummy result producer, Give Up, original reward rolls, or a live reconnect.

The import/disposal primitives are not yet called by StartupProfileService.
Still required: complete fresh owned payload construction, a durable complete
same-owner resume checkpoint, and original startup/resource/tutorial coordinator
activation. The diagnostic constructor remains two observers only; no feature
IPA has been packaged or installed, and no real account/formation was accessed.


### Find Party dispatch and native search-cache lifetime (26 October)

Source `73de52bc95139e198760f732b175ac61ec6b618d` passed all host suites and the
ARM64 iPhone link in macOS run40285676694. Evidence:
`ios-build-40285676694-validation.json`. The build includes27 new search route,
borrowed-vector lifetime, empty-list and stale-response assertions, alongside
37 original controller/generation and15 owned-startup binding assertions.

The guarded runtime now dispatches DummyDriver54 at1dcb68 only for original
GameApi return40c048 and callback11b9cc8. It reads an authenticated directory
search with the original quest filter and applies a selected event filter using
the SHA-pinned original event-to-quest mapping. Friend/guild/PVP routes are not
misrepresented as unrestricted searches; unsupported routes fail the current
native callback. Late responses are retired by a separate search generation.

Original parser5b71b0 constructs actual Party objects, and GameApi42dee8 copies
its borrowed pointer vector into API+280. The original parser then frees only
its temporary vector buffer. A later empty response runs the game's original
cache cleanup and destroys the old Party objects. The new CPU regression runs
that whole parser/consumer/empty-refresh sequence on the unchanged original IPA,
verifies both party numbers/owners, and leaves synthetic formation2 unchanged.
Evidence: `ios-coop-search-native-validation.json`. The original request builder
40be70 is also verified to send an empty body and the normal search URI, with
return40c048. Evidence: `ios-coop-controller-request-validation.json`.

The directory's member count does not supply guest slot identities, so search
models contain only the known host; joining still requires original Photon
admission. Search does not authorize drops, clear quests or mutate formations.
Signed preparation now covers26 sites (21 Photon runtime,3 startup runtime and
2 diagnostic observers), with52 enter/leave contexts checked by the pinned Gum
reader. Evidence: `ios-find-party-hook-preparation.json` and
`ios-find-party-reader-validation.json`.

Correction to the earlier result-blocker wording: no direct BL references to
GameApi fetchQuestResultParty3ffb1c were found in this offline image. Its route
is quest/result-party, its callback is425038 and its DummyDriver entry1dd668 is
empty, but that alone does NOT establish that the main co-op result flow needs
this method. Indirect use is not ruled out. Follow the actual main quest/result
cache and UI event path; do not invent a raw metadata response for a potentially
dormant helper. The working Android evidence also distinguishes ordinary cached
QuestResult from raw party-result metadata.

The first owned-profile import/numeric bootstrap, same-account resume and live
startup coordinator are still unintegrated. Diagnostic bridge construction is
unchanged, and no new IPA was packaged or installed. An original online iOS IPA
or saved login/result capture path was requested as an additional verification
reference; only the offline v8 IPA was found locally. Existing accounts and
formations were not accessed or changed.


### Original create/join dispatch, native session cleanup and owned activation (26 October)

Final source `c54e3fd479ccd4677f83969b783cde60213c05a8` passed all host suites
and ARM64 iPhone linking in macOS run40282061002, job121437331492. This includes
37 original controller/generation checks,32 identity/directory contract checks,
15 durable owned-startup binding checks, and the existing battle/profile/route
suites. A separate portable sanitizer run passed16 native SDK-address reuse and
stale cleanup checks. Evidence: `ios-build-40282061002-validation.json`.
The final frame dispatcher runs full ownership scans only at lobby binding,
actual end cleanup or a due heartbeat, rather than every inactive network frame.
No existing save/backend/account was read or changed, and no install was made.

The explicit Photon runtime now installs20 signed sites, including original
DummyDriver create1dcb58 and join1dcb6c. Create is scoped to GameApi's actual
return40ac74 and callback11b9998. Join-by-ID and join-by-room-key require their
distinct original returns40c264/40c464 and callbacks11b9d58/11b9e68. Every action
checks the same registered owner, native UID, DRIVER, API and request generation.
The exact original fields are read; missing, malformed and unsupported-condition
quests receive native failure instead of falling into the offline no-op.

Create preserves the three slot locks, comment, assets version and event field.
The directory's master difficulty comes from the original pinned quest-level
master, separately from the native one-based level. All4935 allowed entries in
this original snapshot have one native level;4202021 level1 has difficulty2.
Join requests contain no quest/level, so the validated selected room supplies
those fields; they must also match that catalog before the original parser runs.
Each original action gets a fresh directory session and failure compensation
retains its exact room/session. No Photon admission is inferred from a reservation.

A room lease is heartbeated only while the observed original Party SDK is joined.
After the original native lobby has bound its SDK pointer and connection
generation, cleanup accepts only that same connection, matching room, SDK state1,
original game state9, empty actors and a removed API Party. It retires controller
bookkeeping before HTTP close/leave; old HTTP responses cannot clear a new room.
Tests cover the same room number and the same SDK address reused by another
connection generation. This does not fabricate native result success or force
native cleanup phases. Actual result/Give Up callback restoration remains below.

Signed preparation now covers25 sites, and the previously compiled pinned Gum
reader verifies50 enter/leave paths. Original sections are preserved except those
25 branch words. Prepared image SHA256:
`eeb4b2b0f45c5692e527d31f1f08cd62f5829ea864374273b67f9764b2944cbd`.
Evidence: `ios-create-join-hook-preparation.json`,
`ios-create-join-reader-validation.json`. No IPA was packaged or installed.

StartupProfileService can now promote an ALREADY hydrated native owned profile
to a durable startup binding after its original consumer returns. It requires
an exact authenticated inventory, native character IDs/levels/owners, the same
formation witness, and matching numeric native/wire UID. The separate binding
journal preserves canonical native ID mappings across restarts; it stores no
formation to restore and refuses foreign/corrupt data. StartupRuntime then invokes
the Photon runtime factory with that proof. Native alias1, offline unlocked extras
and user-info overlays do not activate it. The diagnostic constructor is unchanged.

The new startup tests exposed NSString wire IDs being read with NSNumber-only
unsigned selectors. A shared validated decimal-string decoder now supplies the
wire ID throughout startup, create/join, packet routes and room property paths.
Mapping rows still use their documented numeric character IDs. Failed intermediate
builds are retained as evidence; only successful runs below establish compilation.

Remaining full-profile gap: initial fresh owned-character hydration/numeric UID
bootstrap is not yet connected to the startup scene, and the original downloading/
tutorial coordinator is not auto-installed by the diagnostic constructor. Existing
native accounts/UIDs are not rewritten to get past that gap. Original build609
DummyDriver fetchQuestResultParty1dd668 is a literal return; its RealDriver5bdb74
continuation forwards raw result metadata to GameApi425038. It must not be fixed
by inventing an empty successful reward/result response. Normal native quest result,
Give Up and first-profile resume still need their complete original data paths
before a full feature IPA is offered.


### Full-profile layout and controller failure cleanup (26 October, current batch)

Canonical source `c7ec07c8579957be6d99e00a33fb3e3f8ecd42d2` passed all host
suites and the ARM64 iPhone bridge link in macOS run40275789002, job121418134281.
The retained library is10,855,672 bytes; GitHub reports SHA256
`e0b341e57f49dde053741352ca8a0b6152e28e99b5d8b839055744531110642e`.
It was not downloaded, packaged or installed. Source-only mirror commit
`bddf21cbb869cd4cec87602c828c79b5062c7874` built archive SHA256
`6855f911e8aec5de2be8914942cf4307371c2975470ad557cad69d6d9aae771f`.
Evidence: `ios-build-40275789002-validation.json`.

The original GameApi request builders are now CPU-traced as well: create40aa08
calls DRIVER50 at return40ac74 with quest_key, one-based level, three lock flags,
comment, master_event_id and assets_version. It supplies no room number. Join
by ID40c150 and by room key40c350 both call DRIVER55 but capture distinct
GameApi callbacks11b9d58/11b9e68 at returns40c264/40c464. They send only the
selected ID/key plus assets_version, not quest or difficulty. This is why the
existing explicit join adapter's required quest/difficulty arguments need a
validated directory-derived selection path before actual hook activation;
do not guess those fields from the room number or current event selection.
Evidence: `ios-coop-controller-request-validation.json`.

The original full-profile parser5a5d14 and GameApi consumer426350 now execute
in an isolated CPU proof, including a second refresh of the same synthetic user.
UserAllData is176 bytes: character vector+50, equipment+68, items+80 and feature
locks+98. The production borrowed view now represents the full carrier. The
consumer keeps its existing UserInfo, frees the incoming replacement UserInfo,
replaces the old character objects and retains selected formation2. The original
online party decoder leaves its+8 owner field zero even after consumption.
Read-only formation validation now accepts this original layout while requiring
matching API/UserInfo/character ownership and every party/assist reference to be
owned. Explicit foreign nonzero owners remain rejected; no fields are written.
Evidence: `ios-owned-profile-import-validation.json`.

Create/join delivery now uses native ResponseValue success0, rather than HTTP200.
Rejected/null/no-callback parser results and join transport/identity failures
complete the original current controller with failure exactly once. Stale
requests remain retired. Original join-by-ID and join-by-key failure consumers
were CPU-tested: both emit failure without altering any synthetic GameApi byte.
Evidence: `ios-coop-create-response-value-validation.json` and
`ios-coop-join-response-value-validation.json`.

When a validated publication/reservation cannot reach its native consumer,
compensation closes/leaves only that request's exact room and session, provided
the registered account is unchanged. A host must match the authenticated wire
identity. Accepted native ownership is latched before invoking the scene, so a
subsequent scene exception cannot close an already accepted room or free its
Party again. This is failed-request cleanup; normal result/leave dispatch and
lifecycle heartbeat are still separate integration work.

Remaining activation blockers are explicit: StartupProfileService still uses
the original local profile with a name/rank overlay, not this owned-only CPU
fixture. There is no automatic numeric UID bootstrap, durable startup mapping,
coordinator activation or installed create/search/join controller hook yet.
The diagnostic bridge constructor is unchanged. No current account, formation,
app installation, backend deployment or phone was accessed by this batch.
No new IPA or physical live co-op verification is claimed.

### Peer, Ready/Depart and original packet/return dispatch (26 October)

The explicit Photon runtime factory now installs18 signed sites. New live
dispatchers replace DummyDriver fetchUserProfiles1d92cc, original Ready38b17c
and the status3 update-Party request1dcb5c. Peer requests are parsed from the
original URI, checked against host-assigned slots and the actual actor vector,
then resolved through original UID/actor10e560, SDK room/player79b328 and
player-property79fa38 getters. The table UID, protocol and all master IDs must
match. The original profile parser receives the actual progress/backup flags
and the preserved local selected-party value; original GameApi owns the parsed
peer objects. Unrelated Town requests keep their original dispatcher.

Ready refreshes the selected team before the original boolean rd property is
sent. Original ARM64 execution verifies Ready and Cancel Ready retain the UID
and team fields. Depart requires an already-requested native status3, the
original host role, exact room/model/quest/level, distinct admitted actors and
their received ready flags. It forwards the original update parser's response
once per connection. A new actual connect callback clears the latch. The
generated catalog includes4935 event quests with no original entry conditions,
read from four SHA-pinned IPA masters; it does not enable key/condition quests,
change admission rules or grant rewards. Native difficulty is a one-based level
index; it is not interchangeable with the master difficulty byte.

The native outgoing72-byte-table array wrapper and incoming MessageView
constructor/destructor are now dispatched. Native UID must still equal wire UID;
no alias1 account is activated. Private translated buffers, if ever needed,
survive until the original message destructor returns. Uninstall refuses live
borrowed buffers. The original frame is observed rather than ticked twice.
Only a previously connected client observed in SDK-disconnected/native-ended
state with empty native actor list and removed Party may rearm bridge connection
bookkeeping. It never fabricates SDK joins, forces native phases, removes
actors/Party, edits an account/formation or claims a quest completed.

A narrowly scoped offline read at original NetworkLogic call10c908 allows an
already registered/proven private client to reach the original SDK connect body;
all other offline reads retain their original behavior. CPU execution verifies
the branch and original peer lookups. Local portable tests pass24 peer request,
22 Depart-admission and14 return-preservation assertions. Signed preparation now
covers23 sites (18 Photon runtime,3 startup runtime,2 diagnostic observers), with
46 enter/leave paths checked by the previously compiled pinned Gum reader.
Evidence: `ios-photon-peer-lookup-validation.json`,
`ios-peer-ready-native-validation.json`, `ios-coop-free-catalog-validation.json`,
`ios-coop-runtime-hook-preparation.json` and
`ios-coop-runtime-graft-reader-validation.json`.

Final batch [40270429685](https://github.com/beatercafe/saomd-ios-build/actions/runs/40270429685)
passed all host suites and ARM64 linking for canonical
`5ee7d6eafba666529a1219a7777d5ca8f3ffa74c`:27 peer request,22 peer callback,
26 Depart (including all three players and an unready third guest),5 original
acknowledgement and14 return checks. The10,854,376-byte library is retained on
the build host with GitHub-reported SHA256
`3861773b415097a9b5a6cc2bcd3e0d27954c36509456f1acfcf68b1b4f0b1b64`.
No local download/hash verification, feature activation, IPA packaging or phone
update occurred. Evidence: `ios-build-40270429685-validation.json`.

The earlier corrected batch passed macOS host tests/ARM64 linking in
[run40269016832](https://github.com/beatercafe/saomd-ios-build/actions/runs/40269016832)
for sourcef17c8ae, including18 peer callback,22 Depart,5 acknowledgement and14
return checks. The10,854,224-byte library has GitHub-reported SHA256
`07ee9859c7c08af82ae2eb868ba7902174da2997de38c7d5d521d56ed0e54b9f`.
No library was downloaded/hash-verified locally or packaged. Its later
scope/ResponseValue correction is included in final run40270429685 above.

The shared peer dispatcher now requires EVERY requested UID in the current
room; a mixed Town/party request remains on the original Town path (27 local
request checks). Original queue-send10d538 execution confirms the SDK this+8
adjustment, Hashtable array type104/dimension1,72-byte stride, sender and other
fields and full original cleanup. Original frame checks also cover ended
phase9 for both client kinds without adding a second tick. Evidence:
`ios-photon-send-array-validation.json` and
`ios-coop-ended-frame-validation.json`. RTTI identifies the parser's final
argument as game ResponseValue, not an HTTP status; the new peer carrier passes
that fourth argument explicitly and Depart uses success0, matching the working
Android original-parser acknowledgement. The original status callback accepts
it and still rejects changed/missing Party without editing game objects.

This is not physical co-op verification. The diagnostic constructor still does not activate these
factories. Fresh owned-profile/numeric-ID bootstrap and create/search/join
controller activation, backend directory lifecycle, result/reward delivery and
end-to-end repeat-quest gameplay remain required before a feature IPA. No new
IPA, account, deployment or formation edit was performed.

Activation dependencies must not be bypassed to make diagnostics appear online:
the startup profile action still reports a partial user-info overlay, not owned
character/numeric-ID hydration. Original full-profile parser5a5d14 (RealDriver
fetchUserAll, callback GameApi426350) is a separate import path to finish. The
original leave-Party GameApi continuation42dcc8 is literally ret; merely sending
it success does not clear a native Party. Original PartyNetwork cleanup38b4e8
reaches402528. The new return checkpoint waits for that actual native cleanup;
it does not implement backend directory closure or result delivery. Legacy
adapter ResponseValue200 constants also need auditing before global activation;
the new co-op acknowledgement uses game enum0 rather than an HTTP status.

### Cross-platform co-op team publication (26 October)

`PhotonRuntime` now publishes the currently selected leader and two backups
before the original Party SDK connect call, using Android's ten scalar-long
`saomd_coop_profile_v1` / c1,m1,l1 through c3,m3,l3 properties. It reads the
selected formation and owned roster without selecting or editing a formation.
Empty slots stay zero triples. Invalid ownership, missing leaders, duplicates,
out-of-range data or a failed SDK merge prevent this private connection.
Town clients retain their existing profile path. An unchanged native/wire UID
still publishes the team; publication does not depend on alias rewriting.

The new portable suite passes93 assertions. Original ARM64 CPU execution also
verifies the SDK local-player/property getters and MutablePlayer setter79a8e0:
all ten fields merge, the existing UID remains, and cached properties survive
destruction of the temporary source. Allocation/free checks pass. Evidence:
`ios-peer-team-native-validation.json`. This is not a physical-phone or live
Photon test. The publisher is wired into the guarded runtime factory; the
diagnostic bridge still does not automatically activate that factory.

`CoopPeerProfilePayload` now builds the original incoming map with explicit
preservation of the local selected-party preference. Original ARM64 parser5b329c
execution with the actual IPA masters verifies leader1/backup80/backup90 levels,
peer ownership and slots2/3. Omitting current_party_id writes preference0;
including local selection2 writes2 without changing local UserInfo or GameApi.
The original request flag+30 controls profile+a8 and must survive dispatch for
backups to render. Evidence: `ios-coop-peer-profile-validation.json`. The incoming
actor/room reader and peer-profile DRIVER hook are still not enabled; this
payload helper alone does not implement a live avatar callback.

Build [40265063343](https://github.com/beatercafe/saomd-ios-build/actions/runs/40265063343)
passed the93 peer-team assertions and all existing suites and linked ARM64 for
publisher source29f553d. Its library is10,774,032 bytes, GitHub-reported SHA256
`104e82f19ab9201eda49ced27381c596598685be537dba80986454a2264f3b4e`;
it has not been downloaded or packaged.

The updated payload helper and pre-connect rejection/retry correction passed
[run40265806985](https://github.com/beatercafe/saomd-ios-build/actions/runs/40265806985)
for sourcee8291ad:93 peer-team,20 original-payload and58 route checks, all
existing host suites and ARM64 linking passed. The10,774,032-byte library has
GitHub-reported SHA256
`3c90e150ec3a3821a708b111799112ece8a2833d40606f1ad63f643c3d9f1afe`.
It is retained on the build host and has not been downloaded/hash-verified or
packaged. Evidence: `ios-build-40265806985-validation.json`.

Original Depart/update-Party parser5b6110 and GameApi consumer42daec now have
a separate CPU regression. A `{code:0}` response emits the native success event
only when the existing Party still has the originally requested status3;
changed or missing Party produces failure. Neither parser nor callback edits
the Party status or GameApi bytes. This identifies the original acknowledgement
boundary; it does not establish SDK readiness, authorize a key cost, start a
quest or enable a live hook. Evidence: `ios-coop-depart-ack-validation.json`.

Ready/Depart, battle/return and the previously documented native startup
ownership/bootstrap integration remain unfinished. No feature IPA is ready.
The team publication is currently a connection-time snapshot; formation changes
inside a lobby also require a verified refresh before Ready/Depart is enabled.

### Signed runtime dispatch and preserved startup profile (26 October)

New source factories now install actual Gum replacements/listeners instead of
only exposing detached service adapters. They are **not auto-activated** by the
diagnostic bridge constructor. `StartupRuntime` requires a previously verified
fresh-namespace ledger (or its same-owner restart), then replaces the original
DummyDriver registration1d6490, full-profile1d6780 and first-name1d7274 actions.
It captures original callbacks before HTTP, uses request generations, and
refuses teardown while callbacks are pending. The name callback is acknowledged
only after database save/readback; its native failure branch writes a name too,
so it is deliberately never used for a failed name save.

`StartupProfileService` reads the authenticated owned profile before invoking
the original cache-loading delegate through its captured original trampoline.
Its borrowed UserAllData& payload is forwarded by reference; only confirmed
name/rank/rank-point fields are overlaid through original decoder4bdf58. It
checks selected formation and every incoming formation/member/assist against
an existing formation witness, and rejects in-flight native profile drift.
Original-native CPU execution confirms formation2, gold, comment, protected
capacities, owner and a64-bit guild ID remain unchanged. The original profile
failure callback also leaves all GameApi fields unchanged. Success is explicitly
reported as a **partial user-info overlay** with ownership/UID binding false,
never as a completed native account import.

`PhotonRuntime` installs ten actual signed hook sites: the parent constructor
scope, SDK constructor/connect/region, connect/disconnect listeners, actual
destructor, incoming party properties, outgoing room properties and the narrowly
scoped actor-ID lookup. It retains per-client SDK arguments until real
destruction, blocks failed preflights, and rolls back a partial hook installation
before committing it. It requires native UID == authenticated wire UID, an exact
owned-character profile/mapping/level match, and a readable preserved formation.
It does not enable the old offline unlocked roster or accept alias1 while
battle packet alias hooks remain unconnected. Its constructor proof callback
must additionally establish the final native driver/profile binding.

Local preparation now covers15 sites (the13 runtime sites plus the two existing
observers). `prepare_ios_photon_hooks.py` preserves all original sections except
the15 selected branch words; normalization uses Darwin20-byte records. The
actual previously compiled pinned iOS Gum reader finds every normalized record,
and30 enter/leave trampoline executions deliver the correct context. A larger
wrong-stride Windows table can accidentally find a record yet write its context
into the wrong ABI field; the regression now detects that case too. This tests
the pinned Gum reader/trampolines, not runtime networking on a phone.

[Run40262939494](https://github.com/beatercafe/saomd-ios-build/actions/runs/40262939494)
passed for canonical `dec7c703cd868f23c873d5c958fc921a9af1949c`. All host suites
and ARM64 linking passed, including18 profile reference/lifetime/error checks
and17 native ownership activation checks. The build host retains the
10,755,992-byte library with GitHub-reported digest
`745ab2a8661194f907f56ce69acdddee1366e58c2159b11aa329ed6fa71e67a1`.
It has not been downloaded/hash-verified locally or packaged. Evidence is in
`ios-build-40262939494-validation.json`, `ios-runtime-hook-preparation.json`,
`ios-runtime-graft-reader-validation.json` and
`ios-startup-profile-overlay-validation.json`.

**Still required for the requested feature IPA:** complete owned-character and
numeric-ID bootstrap; startup resource/tutorial coordinator activation; co-op
create/search/join driver activation and peer avatar hydration; Ready/Depart,
battle synchronization, results/rewards and return/reconnect hooks. The current
bridge constructor still attaches only its original two diagnostic observers.
No feature IPA was generated, no phone was updated, and no existing account,
formation or backend deployment was changed. Successful compilation does not
mean live co-op has been completed.

### Co-op host record and pending join actions (26 October)

`CoopPartyService` now connects an explicit original create action to owned
multiplayer identity, authenticated directory publication, the unchanged
build609 create-Party parser5b5af4 and ownership consumer42d53c. It captures the
original callback before HTTP and rejects owner, API, formation, room or quest
drift. The reconstructed open-host record follows the existing working Android
adapter; its status1 also matches the original iOS Party constructor. It does
not assign a guest slot, report a Photon join or bypass Ready/Depart rules.
Rejected objects use original clear402528 against a private holder. No selected
formation or member is written by this service. Failed/stale requests cannot
replay a transferred native callback.

Original-machine-code evidence `ios-coop-host-party-validation.json` executes
the Party constructor/decoder, actual quest masters, original ownership callback
and deletion path. It then executes host admission38a97c up to the slot publisher
boundary: missing/closed Party records block admission; an open host proposes
self slot1 and guest slots2/3. SDK role/actor/property tables and post-admission
UI are explicit modeled boundaries; this is not a live lobby or battle test.

The original join parser and both ID/key consumers also accept pending slot0
without changing unrelated GameApi bytes (`ios-coop-pending-slot-validation.json`).
`CoopJoinService` uses that pending acknowledgement after an authenticated room
reservation, so it need not pretend a directory reservation already assigned a
Photon slot. Positive slots remain host-authoritative. New join guards reject
an in-flight change of Party pointer or formation. The actor-ID return adapter
is restricted to NetworkLogic lookup10d8c8 called from38a9b0 in original Party
admission; it maps only owned wire ID to local alias and rejects collisions.
Its14 portable checks pass. No shared ID getter/global offline flag is patched.

The first Apple source build11c7ae0 passed the host callback tests but found an
Objective-C++ pointer declaration compile error; it was corrected before the
next build. [Run40257332321](https://github.com/beatercafe/saomd-ios-build/actions/runs/40257332321)
then passed for canonical `d91d7abba05b18555d4543da31e74a2e728fe7bd`: all host
suites ran, including14 Party ownership checks,19 join checks and14 actor-ID
checks; ARM64 linking succeeded. The release retains a10,701,608-byte library
with GitHub-reported SHA256
`78f7f591f2548003dbee587a51472078b3e06a6122db89905c459cd60f2faaaf`.
The binary has not been downloaded/hash-verified locally or packaged. Evidence:
`ios-build-40257332321-validation.json`.

These services still require activation by the scoped driver and
Photon hook dispatcher, fresh native startup/profile hydration, remote avatars,
Ready/Depart/battle/return integration and physical-phone verification. No IPA,
backend deployment, existing account/formation change or real draw occurred.

The owner installed Probe2 and supplied the successful physical-phone report
retained in `ios-probe2-user-validation.json`: startup_attach=0, town_attach=0,
startup_calls=1 and town_calls=1. The installed app still reports
backend_connected=false. Both signed observation hooks are confirmed on the
phone; online gameplay is not enabled or verified by that result.

The owner requested a substantial Android-feature port before another large IPA
installation. No further IPA has been packaged or requested for this batch.
Internal native build releases are libraries/test evidence, not phone updates.

### Successful macOS/ARM64 build on the alternate account (26 October)

Latest enrollment build: [Run40254795979](https://github.com/beatercafe/saomd-ios-build/actions/runs/40254795979)
passed for canonical `a09a617b29d253ba6b20ef686fe77ef739664a62`.
Its additional fresh-registration suite passed157 assertions: no unobserved
enrollment, credential saved before HTTP, lost creation response recovered with
the same credential, Keychain write failures retried, and foreign/replaced vaults
preserved. All preceding host suites and ARM64 linking also passed. HTTP and
vaults in these tests are synthetic; this did not register a real player.

The follow-up original-machine-code check in
`ios-registration-callback-validation.json` executes callback42732c, its original
clone and destructor. Success writes `register_user=1`, flushes, then emits
`GameApiEvent::registerUserEventName`; failure emits its error without any flag
write. By-value long-string ownership and profile/formation preservation pass.
UserDefaults and event listeners are modeled boundaries; the original success/
failure branch, clone, move and destruction execute unmodified. This exposed a
missing service error delivery: registration now settles the original failure
callback for a live scene, retires stale replies, and suppresses reentrant or
throwing callback replays.

The follow-up [Run40255426874](https://github.com/beatercafe/saomd-ios-build/actions/runs/40255426874)
passed for canonical `267e87a3895dd7924f32a607acbe9c323584d6cc`, including all157
fresh-enrollment checks and25 native callback checks (failure, stale-scene,
duplicate and reentrant/throwing cases). ARM64 linking succeeded and published
a10,668,312-byte library. Evidence: `ios-build-40255426874-validation.json`.
The release is retained on the build host; this library has not yet been
downloaded/hash-verified locally or packaged into an IPA. Feature hook activation
and fresh native starter-profile hydration remain outstanding.

The owner authenticated `beatercafe` and authorized compilation through that
account. A private build-only host, `beatercafe/saomd-ios-build`, now compiles
exported committed iOS sources. Canonical changes remain in this SAOMD branch;
no original IPA, game executable/assets, player save or credential was uploaded.
See `IOS_BUILD_HOST.md` for reproducible export and dispatch instructions.

[Run40218529176](https://github.com/beatercafe/saomd-ios-build/actions/runs/40218529176)
completed successfully for canonical source `7eab87f`. All host tests ran and the
ARM64 iPhone library linked. The downloaded library matches its SHA256 manifest:
`8114de1f0205e934070fb75ad321c86f2f92346cce1a53d3b27dc59892d0a3ec`,
10,665,224 bytes. Test evidence and library are retained in that build host's
private release. This supersedes earlier pending-Apple-compilation notes below.

The newly added Scout action/restart suite passed49 checks, native claim journal
suite26, catalogue27 and Scout receipt/mapping suite34. The prior startup,
progress/save, callback, co-op transport/session and Photon suites also passed.
Build fixes separated Darwin pointer/count `auto` declarations and gave the
Objective-C request helpers C linkage for their Objective-C++ callers. A new
cross-language link test guards the exact latter issue. Windows ZIP export now
forces LF shell line endings; default `git archive` had applied autocrlf.

The new compiler's native Value snapshot passes8 original-game lookup cases,
the original quest parser (with the correct world_id fixture, no compatibility
rename), and all5 original Mission/Gift material/title consumers. The claim test
fixture previously renamed level to an already-present amount key, creating an
invalid duplicate-key map whose result depended on host iteration order. It now
updates the existing amount field and explicitly rejects duplicate fixture keys.
This correction changes synthetic validation only, not the device library.
Evidence: `ios-build-40218529176-validation.json` and companion CPU reports.

No replacement IPA was packaged. The compiled bridge still installs observation
listeners only; live startup/account/Scout/co-op dispatcher activation, Receive
UI recovery and physical-phone tests remain. No current account or formation was
changed. Successful compilation is not a claim of finished online restoration.

### Explicit Scout action and outbound party slot integration (26 October)

The native Scout action service now connects capture, authenticated catalogue and
owned-profile reads, resource preflight, durable request preparation and the
existing submit/recovery/native-delivery coordinator. It derives the banner and
single/eleven option from the actual captured GameApi functor, validates current
owner/API/UserInfo/formation, and checks native roster and wallet before request
preparation. Catalogue conversion selects that banner's digest, price and pool;
a disabled or limited draw cannot be submitted through this entry.

New character IDs are proposed from the saved transaction's original mapping,
not the current roster. Existing IDs and ownership remain unchanged. Missing IDs
are allocated deterministically after sorting new masters; repeated HTTP row
order produces the same mapping.32 local Windows UBSan assertions pass. The
native-application journal still persists the mapping before delivery. Foundation
catalogue/mapping tests and an end-to-end synthetic prepare/request/delivery
restart suite are added to the macOS build but have not run yet. The native driver
hook and new-account/profile setup must still call this action service; the
installed Scout button remains unchanged.

The party-property service also accepts the original host slot-publication path:
SDK Room::setCustomProperties at79ad3c, only caller3869b8, with current registered
client generation and exact current SDK room. A private table converts this
account's local ID to its online ID; native slots and peer IDs remain unchanged.
Original CPU execution now reaches that SDK boundary through386878, verifies
both self and foreign-peer publications, resumes the original cleanup and frees
all owned buffers. Evidence: ios-photon-slot-publish-validation.json.68 existing
portable property checks also pass. No socket or real account is used.

These new Objective-C++ services await Apple compilation. No live co-op or phone
Scout success is claimed. The owner has requested trying another GitHub account
for compilation; authentication/build-host availability is being checked before
any build dispatch. Canonical source updates stay in this SAOMD repository.

### Revised account scope and next phone test (26 October)

The owner now authorizes a brand-new, separate iPhone online account instead of
importing the existing iPhone offline save. Existing-save import is no longer a
prerequisite for this candidate. This does not authorize linking, resetting or
editing any Android account, inventory or party formation. Reuse the same newly
enrolled iPhone identity on restart; do not register another account per launch.
No fresh account has been registered as part of this scope change.

The next phone candidate must allow Scout testing: show the registered owner's
actual balance and catalogue, deliver a draw through the original native
consumer, and recover that same transaction after restart without a second
charge or grant. The installed Probe2 cannot perform this test: its bridge still
attaches only two observation listeners and enables no online driver dispatcher.

Working Android behavior is the protocol and lifecycle reference for co-op,
not evidence that the iOS implementation is complete. Native host admission,
peer-character hydration, outbound room properties and Ready/Depart/battle/return
dispatch remain unwired on iOS. Existing-save import must not delay those tasks.
Apple compilation/tests of the latest services remain pending because the last
hosted jobs were denied startup by the Actions budget. No new IPA or successful
phone Scout/co-op test is implied by the source-level checks below.

### Material/title claim delivery and restart intent

The original CPU regression now passes five consumers: normal/daily single
Mission Claim, normal/daily Claim All and Gift Box. Every case decodes and
applies wallet14 to19, material1001 quantity50 and title native777/master101,
while preserving synthetic owner77 and formation2. Title101 resolves through
original MasterData against pinned `data/title.bin` SHA
516a7ee75949aef540d1b2932ce195463b6f6ed9b15fd67548895cce3889e223.
Original title records remain owned by GameApi after the claim receipt is
released. Their actual deleting destructor and the original item-buffer cleanup
are exercised during synthetic-owner teardown; all owned allocations are freed.
Only synthetic captured map fields are adapted; no executable is patched.
Evidence: `ios-claim-resource-consumer-validation.json`. Popup scene listeners,
HTTP, a phone account and live resource delivery are not executed in this proof.

- `NativeTitles` observes the title pointer vector at GameApi+1a8. Native ID
  (+10) and master ID (+38) use protected getter900c; received_time(+60),
  slot_id(+64) and the party-reference vector(+68) are preserved. No title
  setter, selected-title/formation change or fake unlock occurs.14 local Windows
  UBSan assertions pass for the read-only title and Mission-status readers.
- The combined claim witness includes wallet/materials, all title metadata,
  normal Mission statuses(+390), daily statuses(+3a8), Gift count(+624), native
  owner and the full formation digest. This distinguishes zero-currency claims
  and partial native application from a completed claim.
- The expected witness follows the actual consumers: a single Mission marks its
  captured selected ID; Claim All marks returned IDs. Gift count is reduced by
  requested IDs minus failed IDs. Receipt validation now requires the complete
  received/failed Gift partition, and the request is checked against the IDs in
  the captured native functor before HTTP. This prevents decrementing the wrong
  Gift count or marking a different Mission after a mismatched callback.
- `SAOClaimNativeJournal` source persists an immutable, hashed, private per-owner/
  request intent before native reward application, then rereads it. Exact before
  state permits one application; exact expected state permits confirmation;
  partial/foreign/changed-formation states block. Old intents are not replaced by
  a new receipt or current snapshot after restart. Corrupt/symlinked files and
  path-escape keys are rejected. New Foundation restart/corruption tests are
  added but **not run** because the hosted Actions budget remains unavailable.
- ClaimService uses that intent and checks the original title master exists
  before applying the receipt. ACK requires the entire expected witness, rather
  than only wallet/material amounts. Recovered claims never replay the resource
  consumer just to show a popup. They require a separately verified UI-only
  continuation; that continuation remains unimplemented and claims stay inactive.
- Updated Foundation/native-service sources still await Apple compilation and
  tests. No phone install, real account/DB operation, reward grant, save reset or
  formation change occurred. Remaining live co-op/account/startup work is unchanged.

### Party room identity and native claim consumers (26 October)

`PhotonRoomProperties` adds the missing self-ID path in PartyNetwork room
properties, distinct from gameplay packet sender translation. The original
SDK fields `u1`..`u6` are string-keyed scalar64-bit IDs. Original property
callback38545c compares them to the current native GameApi ID and writes the
matched own slot at network+380. Source analysis and original CPU execution
show the unadapted fixture staying at slot0; adapting only self wire123456789
to local1 makes the unchanged callback select slot2. Peer987654321 and the
SDK-owned source table remain unchanged. Original SDK string-key creation,
copy/insertion/lookup and cleanup all execute; CoreFoundation text conversion,
allocation/libc, synthetic guest role and event boundaries are modeled.
Evidence: `ios-photon-room-property-validation.json`.

- A private table owns the incoming/outgoing alias, never the SDK's room cache.
  Vacancies remain zero. Duplicate/conflicting self IDs, malformed scalar fields,
  ambiguous allocated-ID aliases, native local0 and failed readback are blocked.
  Host-assigned `u1`..`u6` fields are observed; no slot is invented from an HTTP
  party number or member count.68 Windows C++ assertions pass with UBSan.
- `PhotonRoomPropertyService` is included in the ARM64 build sources and guarded
  by registered owner, private-client generation, actual PartyNetwork vtable,
  original room-state5 and a current-request block. It currently targets the
  original38545c callback only. Its copy must survive until that callback returns.
  The hooks remain inactive: outbound property call sites, initial room admission,
  peer roster hydration and Ready/Depart/battle/return dispatch remain unfinished.
- `verify_ios_claim_consumers.py` executes original single Mission Claim,
  Mission Claim All and Gift Box parsers through their actual GameApi consumers,
  including409d80 wallet application. Each fixture moves wallet14 to19, preserves
  formation2/owner77, and posts the original success event. Mission statuses become
  received, retained Mission reward cleanup succeeds, and the temporary Gift
  receipt is freed by its parser. Every owned allocation is released. This does
  not run a popup scene, live server transaction, item/title grant or daily claim.
  Evidence: `ios-claim-consumer-validation.json`.
- Claim dispatch now requires a current scene/request block and rechecks backend
  owner, GameApi/user pointers, native UID and selected formation before applying
  a response. ACK additionally requires native wallet and claimed material amounts
  to match the authoritative receipt. Title receipts remain pending because
  title readback/restart reconciliation is not proven. No claim hook is activated.
- New room/Claim Objective-C++ services have not passed a device build: the last
  hosted attempt was blocked by the Actions budget, as documented below. No IPA
  is packaged/requested and no real account, save, party, currency or formation is
  changed. Live Photon socket/quest synchronization remains unverified.

### Original quest cache preservation (device build pending)

The unchanged ARM64 RealDriver parser59a82c now executes against a synthetic
quest response in `ios-quest-progress-cpu-validation.json`. It decodes a cleared
quest with objectives1/3 earned and2 unearned, and an independently playable
uncleared quest with no trophies. Original master lookup runs against pinned
`quest.bin` SHA c308f44c2e126305e6ad7017be00ab0f0888a63a6a0f90fbb405503ce2349e6b.
Only unused response logging and the three-integer string formatter are modeled
in addition to the shared host allocation/libc/file bindings. Capture stops
before the original success callback: this is parser validation, not live save
or reward delivery. The older host fixture's `id` key is upgraded to the actual
`world_id` spelling inside synthetic memory using the original string hash;
executable bytes are unchanged. Corrected fixture source is committed too.

- `NativeQuestProgress` observes GameApi's +250 map of string-keyed quest-level
  pointer vectors. It preserves difficulty, clear rank, play/clear/daily counts,
  all stored objective booleans and bonus-campaign counters/timestamps. Empty
  objective maps are not filled with guessed trophies. Ordering, duplicate
  identities, cycles, parent links, counts and boolean values are checked.
- Local Zig0.14.1 Windows GNU C++17 checks pass25 quest-reader assertions with
  undefined-behavior sanitizer and15 tutorial-reader assertions. These are host
  tests; they do not establish iPhone ABI or physical-device compatibility.
- Archive integration source now uses body schema5 with an owner-bound hashed
  quest witness. It explicitly marks `complete_progress_export:false` because
  native caches may contain only fetched quests. All sources are compared again
  after preservation. No completion/mission reward is inferred from playability.
  New Foundation serialization/archive tests are added but **not run yet**.
- Run [40208666692](https://github.com/TwinSky234/SAOMD_Online/actions/runs/40208666692)
  started neither job. GitHub's annotation says: "The job was not started because
  an Actions budget is preventing further use." Consequently the new native
  quest/Objective-C archive sources have not passed ARM64 compilation. Further
  source commits skip unavailable CI; rerun the workflow once budget is restored.
- Existing save service and online services remain inactive in `bridge.m`.
  No actual account, native formation, inventory, currency or progress was edited;
  no real iPhone backup/import, reward grant, IPA packaging or install occurred.

### Original tutorial progress preservation

Source `e5c29c7` passed both hosted jobs in
[40207672480](https://github.com/TwinSky234/SAOMD_Online/actions/runs/40207672480):
15 native tutorial-tree checks,45 archive checks and17 owned-data serialization
checks, alongside the prior suites and ARM64 device-library compilation.

- Original TutorialManager getter554060 reads image+139d758. A CPU fixture
  executes that getter against an existing synthetic manager and confirms no
  allocation/init. The new runtime reader observes that pointer directly.
- Original decoder5565d0 stores type/version/step/clear_state in16-byte records
  behind its manager+28 tree. The reader preserves incomplete records and empty
  trees; absent manager is unavailable, never automatically complete.
- Tree count/order/parent/key/record/boolean checks reject inconsistent caches.
  Record type/version/step retain the full original uint32 range. No tutorial
  decoder, clearer, setter or fresh-player ledger is invoked by preservation.
- Local archive body schema4 adds an owner-bound, hashed tutorial-cache witness;
  it remains `complete_progress_export:false`. Source changes block replacing
  the enrollment's existing archive. No real phone archive was created, no
  account enrolled, no live native state written, and no IPA requested.
- Quest parser59a82c is now distinguished from tutorial storage: world `areas`
  decode into20-byte records, `chapters` into8-byte records, `quest_levels` into
 96-byte UserQuestLevel records. Clear-count is at+c; play-count at+8; key at0;
  level at4; playable at5; clear-rank at+19. Three independently named fields
  `clear_bonus_mission1/2/3` populate its nested tree. This is source analysis,
  not yet a verified runnable quest snapshot or permission to grant rewards.

### Character, skill, material and wallet archive integration (latest)

Source `8ca7107` passed both hosted jobs in
[40205537538](https://github.com/TwinSky234/SAOMD_Online/actions/runs/40205537538).
The suites pass90 native character-save checks,11 owned-save serialization
checks,40 archive checks and20 original roster/item checks, alongside all prior
tests. Original ARM64 fixtures separately verify character decoding, checked
getters, skill-master resolution and the Scout consumer's actual wallet write.
No phone installation, real account HTTP/import or native save mutation occurred.

- `NativeCharacterSave` captures original native IDs/owner, master and level,
  experience, limit breaks, ability release, illustration/colour selection,
  restricted-item use, evolution ID, both condition masks, ten ability values,
  active levels and passive status words. Existing slot, evolution-group,
  selectable-colour, dungeon-use and quest-sortie metadata is included too.
  The reader does not invoke a decoder or setter on the current character.
- Protected values use the actual distinct native getters: signed0xcc74,
  unsigned0x900c, restricted-item boolean0x9494 and passive status0x36148. The
  original full decoder23216c and checked getters execute against real IPA
  master files in `ios-character-save-native-regression.json`. Readback leaves
  the synthetic original character bytes unchanged; buffers around it survive.
- Original helpers0x230f74 and0x231608 resolve active/passive master IDs in native
  order, including slot-skill replacements. Both return temporary24-byte Darwin
  vectors of uint32 IDs through hidden argumentx8. The CPU proof executes those
  helpers and frees the returned original allocations. For the fixture's35001
  master, the returned active IDs are312011/322011/341011 and passive IDs are
  2101015/32305/50000302. No historical pool/skill association is guessed.
  The original `disable_acceleration_skill` byte at+0x2d0 is preserved as well.
- Character witness schema2 retains both native status/level arrays AND their
  master-ID arrays. It remains marked `complete_character_export:false` while
  full account enrollment/progression import is unfinished; the arrays are not
  blindly sent as an original server response or used to rehydrate the owner.
- `NativeOwnedSaveData` also captures actual material amounts and diamonds.
  Preservation explicitly retains zero-quantity item objects instead of
  silently omitting their IDs. Existing Scout balance comparisons retain their
  old zero-elision behavior. Original consumer434230 is now explicitly checked
  to write the82-diamond fixture result at GameApi+0x620 in new-character,
  duplicate-character and replacement-item cases. Its constructor/full character
  hydration remain modeled in that particular consumer fixture; separate
  character-hydration fixtures execute the actual decoder.
- Local archive body schema3 now includes the character and item/wallet witnesses.
  Validation requires one native owner across them, the profile and formation;
  an exact match between character IDs and the gear-assignment roster; unique
  native/master IDs; bounded typed metadata; and matching content digests.
  Missing characters, duplicate masters, another owner, changed experience or
  balances block instead of overwriting the enrollment's earlier before-state.
  All sources are re-read after preservation. The service remains inactive in
  `bridge.m`; no backup of the owner's actual iPhone save has been created yet.

Remaining before the requested IPA: original quest-clear/objective and tutorial
progress snapshot/import semantics, authenticated new-account-only enrollment
and binding for the separate iPhone save, original startup/release dispatch,
native peer/slot admission and live co-op quest/return synchronization. The
installed Probe2 remains observation-only and offline. Do not treat these local
archive tests as live online feature validation or request a partial new install.

### Original equipment metadata and native profile preservation

Source `074ad1a` passed both hosted jobs in
[40203379185](https://github.com/TwinSky234/SAOMD_Online/actions/runs/40203379185).
The suites pass31 existing-save archive checks,19 equipment checks and33 native
user-info checks, alongside all prior tests. Original ARM64 CPU fixtures also
execute equipment hydration/stat calculation and UserInfo construction/decoding.
No phone install, real account HTTP, backup of the owner's actual phone data,
registration/import or formation/equipment mutation occurred.

- Equipment snapshots now include the original persistent fields: `id` at+8,
  `level` at+0xc, `master_equipment_id` at+0x10 and `favorite` at+0x1a8. The
  metadata fields are plain; only derived stat fields starting+0x18 are protected.
  Equipment witness schema2 includes a complete registry of those four fields
  as well as the original native ID/object slot assignments. Archives require
  the record IDs to match their owned registry and reject missing or duplicate
  records. The export remains marked incomplete for whole-account enrollment.
- Original decoder0x6d9db0, stats constructor0x6f8700 and stat calculation0x6f8704
  execute with the IPA's actual `equipment.bin` and equipment rarity/level table.
  Original master1100011 has zero stats; the proof preserves those zeros rather
  than inventing positive stats. Master1100021 produces nonzero original stats.
  A later partial level/favorite response retains ID/master and its cached
  original master pointer. Evidence: `ios-equipment-hydration-native-regression.json`.
- `NativeUserInfo` reads owner, name/comment, rank/experience counters, gold,
  party/equipment capacities, selected formation, title IDs, follow limits,
  guild ID and dungeon points. Six protected counters use original getter0xcc74.
  Owner/guild IDs serialize as decimal strings to preserve all64 bits. Long
  Darwin strings are bounded, and serialization rejects invalid UTF-8.
- Original UserInfo decoder0x4bdf58 was executed after constructor0x2ad7c in a
  synthetic CPU fixture. All14 numeric field offsets and both string offsets
  match readback. The decoder ALSO calls the UserDefault setter for
  `OfflinePartyId`; this side effect is recorded with simulated preferences I/O.
  The new read-only runtime reader never calls that decoder or any setter.
  Evidence: `ios-user-info-native-regression.json`.
- Local archive body schema2 includes that user-info witness and rechecks it
  after writing alongside preferences, legacy bytes, equipment and formations.
  Its `current_party_id` MUST equal the selected formation witness. Changed gold,
  a mismatched selected party, corrupt metadata or a missing equipment record
  blocks enrollment instead of replacing the archived before-state. The archive
  is still compiled/inactive, not a claim that the installed Probe2 has backed up
  or connected its save.

Remaining import data includes full character metadata/progression, material
balances and wallet, plus an authenticated new-account-only import/binding path.
Current partial snapshots explicitly retain `complete_account_export:false`.
Original startup/release bootstrap and live peer/quest dispatch activation remain
unfinished. Do not use the fresh-registration route for the owner's existing
iPhone save, link it to Android, or request another partial diagnostic IPA install.

### Existing iPhone save preservation and equipment

Source `048d3fb` passed both hosted jobs in
[40202253232](https://github.com/TwinSky234/SAOMD_Online/actions/runs/40202253232).
The expanded suites pass26 existing-save archive checks and15 native equipment
checks, alongside all previous suites. No new IPA was packaged or installed;
the preservation service is compiled but inactive. No actual phone backup,
backend registration/import, account HTTP or formation/equipment change occurred.

- Original getter0xbba954 executes `standardUserDefaults`, `objectForKey:` and
  `intValue`; CPU fixtures return the stored formation2/7 and use the supplied
  fallback only if the preference is absent. Original legacy path setup0xbbb474
  requests directory13 (Caches), appending `/UserDefault.xml`. These are verified
  sources, rather than an assumed Documents save path. Evidence:
  `ios-existing-save-preferences-native-regression.json`.
- `SAOExistingSaveArchive` preserves ONLY the app's own persistent preference
  domain, optional legacy XML, native selected/all formation witness and native
  equipment-assignment witness in a private local binary plist. It never calls
  setters, synchronizes defaults, sends HTTP, restores preferences or registers
  a player. Data is deep-copied, bounded, hashed and read back. A retry must match
  the original enrollment/domain/owner/data; drift and corruption block rather
  than replace that enrollment's archive. Before/after source checks include
  equipment, preferences, legacy bytes and formations. Tests use temporary
  synthetic data only, including an opaque byte value and owner UINT64_MAX.
- `ExistingSaveService` supplies the current bundle domain and original native
  witnesses on the main thread. It reads only the exact legacy filename and
  keeps its archive under Application Support. Trusted system directory roots
  are canonicalized for iOS `/var` aliases; links at the source/archive paths
  are rejected. Archive files are private, with iOS file protection enabled.
- `NativeEquipment` reads GameApi's equipment registry at+0x188, native item ID
  at UserEquipment+8, and each owned character's three equipment IDs at+0x300
  plus corresponding pointers at+0x318. IDs must resolve to the same original
  registry objects; missing, duplicate or foreign-character records block.
  Empty slots and unequipped owned items survive. `NativeEquipmentData` returns
  a canonical digest without replacing native gear or selecting another party.
- Original ARM64 setter0x230dec and lookup0x406910 execute in synthetic memory
  for all three slots, clearing and replacement. Only the singleton and
  downstream stat recomputation are modeled. Other slots and registry/account
  bytes stay unchanged. Evidence: `ios-equipment-assignment-native-regression.json`.
  The real service never invokes that setter.

This is still NOT a complete account import. Archives explicitly report
`complete_account_export:false`; gear witnesses report
`complete_equipment_export:false`. Equipment master/level/upgrade fields and
other native-only character/wallet/progression data still need a complete
snapshot and authenticated new-account-only import contract. Do not pass this
archive to fresh registration, treat a successful backup as online enrollment,
or weaken the existing Android roster-merge guard. The original installed
Probe2 remains offline; live startup/co-op activation is still required.

### Startup completion, incoming messages and existing iPhone formations

The owner explicitly chose to **keep the current iPhone save as its own separate
account**, not link an Android account. Its existing formations, selection,
roster/equipment, inventory, wallet and progress must survive enrollment. This
is NOT permission to register an empty replacement player, merge the iPhone into
an Android player, reset its tutorial or select formation1. Existing-save import
is not implemented yet. The current fresh-only startup ledger correctly refuses
to promote a save with existing game/formation data into fresh enrollment.

Source `b31bf66` passed both hosted jobs in
[40200465717](https://github.com/TwinSky234/SAOMD_Online/actions/runs/40200465717).
New/expanded suites pass17 startup completion checks,63 packet identity checks,
21 incoming message lifetime checks,13 native formation checks and7 formation
serialization checks. All prior suites pass. Original ARM64 execution separately
verifies the native completion callbacks, SDK table copying and message views.
No phone installation, real account HTTP, enrollment, wallet/formation mutation
or live Photon connection was performed.

- `StartupCompletionGate` captures the original bound callback before the dialog
  factory's stack argument expires. It waits for BOTH the original native finish
  signal and verified recovered UI files, in either order, then calls the
  original consumer once. Cancellation, stale scene generations and reentrancy
  suppress late callbacks. It does not create a download event or mark the
  startup release/tutorial complete based on the13-file subset.
- `StartupCompletionService` pins the original dialog factory callers, bound
  callback type/method and StartScene phase18/20. Original metadata callback
  0x32d36c advances18→19; original asset callback0x32d338 advances20→21. CPU
  tests execute original dispatcher0x32ff24 and both native consumers, observing
  only the expected scene byte and overlay flag changes. Original event names
  distinguish `finishManifestMasterDownloadEventName` from
  `finishDownloadEventName`. Global offline predicate0x665198 stays untouched.
  Evidence: `ios-startup-completion-native-regression.json`.
- Incoming aliases now map only this authenticated client's private wire UID
  back to its original local UID. A foreign actor cannot obtain the local alias
  merely by placing the account's wire UID in its packet. Local/private-ID
  namespace collisions block instead of identifying another player as self.
  Foreign packets pass without a deep copy; required own-packet aliases use an
  independent original-SDK Hashtable copy, leaving the SDK's payload unchanged.
- Original NetworkLogic event method0x10d930 constructs a24-byte borrowed
  MessageView at0x10d9c8 (return0x10d9cc), using the table and an independently
  resolved actor UID. Its destructor runs at0x10d9f8 (return0x10d9fc). The table
  must survive that entire interval, beyond the constructor's return. New
  `PhotonMessageScopes`/`PhotonMessageService` retain it by view address AND
  generation, supporting nested messages and rejecting stale address reuse.
  Registry release refuses while messages still borrow buffers. Original CPU
  tests confirm64-bit local IDs, unchanged source/unrelated fields, independent
  copies, borrowed-view destruction and all original buffer cleanup. Evidence:
  `ios-photon-incoming-native-regression.json`.
- `readNativeFormations` reads the normal UserParty vector at GameApi+0xf8 and
  actual selected formation from UserInfo+0x90 (`OfflinePartyId`). It preserves
  all three main and assist slots, including empty nonselected formations, and
  validates native ownership/roster references. A missing selected formation
  fails instead of substituting formation1. The fields are pinned by the
  original fetchUserParties callback and UserParty setters; no setter is called.
- `NativeFormationData` exposes a read-only canonical witness/digest including
  the64-bit local owner, selected ID and all normal party slots. Native Scout
  witnesses now compare their supplied digest with this live read; delivery
  checks it before and after the original reward consumer. A saved constant can
  no longer stand in for the current party selection. This is a formation
  witness, not a complete account export: equipment and other save fields still
  need the separate-account import path.

Still required before the requested install: complete existing-iPhone save
import/binding, original release metadata/bootstrap and feature-dispatch
activation, native peer profile/room-slot authority, and live quest/return
synchronization. These services compile but `bridge.m` still installs only the
two observation hooks. The original native callbacks/SDK fixtures are not an
end-to-end online test. Probe2 remains unchanged and no new IPA is ready yet.

### Original startup filenames and co-op join consumers

Source `d8dcec3` passed both hosted jobs in
[40197542999](https://github.com/TwinSky234/SAOMD_Online/actions/runs/40197542999).
The ARM64 library now compiles the original filename-call adapter and original
co-op join consumer adapter. The host suites pass121 co-op transport checks,
15 join delivery checks,25 filename-map checks and52 startup resource checks,
alongside all previous suites. No IPA was built or installed, no real account
HTTP was sent, and no account, inventory, wallet or formation was changed.

- `SAOStartupFileMap` accepts only the13 pinned startup UI assets from a fresh
  enrollment's completed resource preparation. It maps exact logical filenames
  (with an optional original `en/` search prefix) to verified bundle/cache files.
  It rejects unrelated files, traversal, extra mappings, owner drift and changed
  file bytes. It performs no account or native-save writes.
- `StartupFileService` supplies a per-invocation owned Darwin string to original
  FileUtils `fullPathForFilename` at0xa05e24. It checks the existing FileUtils
  singleton and original vtable slot7, and does not modify global search roots
  or filename caches. CPU execution of the original absolute-path branch proves
  its result copies the replacement string before its call returns.
- Recovered blobs also get verified copies under the private cache's
  `original-ui-v1/<logical path>`. Preserving actual directories and filenames
  is necessary for plist/CSB sibling textures; handing the original loader a
  SHA-only filename would lose those relative paths. Original helper0xa063d4
  resolves `name_input_s.png` beside `name_input_s.plist` in the CPU fixture.
  Named copies can be rebuilt from verified blobs without another download.
  Evidence: `ios-startup-file-native-regression.json`.
- Co-op identity/directory transport rejects responses after credential/owner
  changes or client retirement and delivers each transport completion once.
  It checks ownership again on the main delivery thread, beyond the HTTP queue.
  Tests inject12 identity/directory scenarios without any live network or vault
  writes, including duplicate completion, closure and owner/credential changes.
- The original join parser0x5b7c7c reads `room_name`, **`slot_no`**, `quest_key`
  and the one-byte `quest_level`. A slot is not a party number. `CoopJoinDelivery`
  captures the original callback before HTTP, validates all fields against an
  independently supplied admission, and borrows the original parser's stack
  string only during its synchronous callback. Missing fields and substitutions
  such as party43463 for slot2 are rejected before entering the native parser.
- `CoopJoinService` connects that parser to the original by-ID/by-room-key
  GameApi callbacks. It requires the same owned account, native API/UID, current
  request generation predicate and unchanged pre-join room context. CPU tests
  execute both native consumers and confirm only room/slot/quest/difficulty
  fields change in a synthetic GameApi. The fixture models an absent quest
  lookup and UI dispatch; it does NOT test the later quest-asset fetch branch,
  room admission, sockets or battle synchronization. Evidence:
  `ios-coop-join-native-regression.json`.

Remaining activation work: original release metadata and startup scene completion,
installing the native driver/file/scene dispatchers together, incoming Photon
identity/actor/profile integration, actual room-slot authority and repeated live
quest synchronization. The directory currently returns a reservation and member
count, but no assigned `slot_no`; neither may be converted into native admission.
No hook currently calls the new adapters: `bridge.m` retains the two observation
hooks. Installed Probe2 still has no backend connection. Full startup/live co-op
are not finished or device-verified, and no new installation is requested.

### Fresh username, original tutorial records and scoped packet identities

Source `4f1b7ea` passed both hosted jobs in
[40190986064](https://github.com/TwinSky234/SAOMD_Online/actions/runs/40190986064).
This adds107 fresh-name transport checks,14 tutorial record checks,37 packet
identity checks and extends Photon routing to56 checks. The20 isolated Node
profile-name/formation/ownership tests also pass. All previous native suites
pass. No phone IPA, account, wallet, inventory or formation was changed.

- Added an authenticated compare-and-set `/v1/profile/name` operation in source.
  It locks the authenticated player row and changes ONLY `display_name` when
  the expected old name matches; the same saved name confirms a lost response,
  while a conflicting rename rejects replay. No account ID is accepted in the
  body and no formation, inventory, starter, equipment or currency is written.
  The endpoint is NOT deployed or verified against a live database. Existing
  Android/backend deployment was deliberately left unchanged. UTF-8 limits are
  documented reconstruction transport limits, not verified historical rules.
- `saveFreshStartupName` requires this fresh enrollment's saved registration,
  freezes name/expected-name in the private startup ledger before POST, then
  reads the authenticated owned profile again. Every other field must match the
  before profile. Owner drift, unrelated formation changes, malformed responses
  and duplicate transport completions suppress acknowledgement. Tests cover
  restart after an applied name with its HTTP acknowledgement lost. A new native
  name entry adapter captures the original callback BEFORE HTTP and releases it
  on the main thread. It preserves the old native name/comment until server
  confirmation, then invokes the original success consumer and checks readback.
- Fixed the original tutorial snapshot shape: fetchTutorialAll consumes full
  MAP records, not scalar completed IDs. `SAOOriginalTutorialRows` supplies the
  saved type/version/step/clear-state records, including active guides, and
  verifies their cleared set matches the ledger's completed IDs. ID-only legacy
  state fails closed instead of inventing versions or resetting guides.
  `verify_ios_tutorial_records.py` executes original decoder0x5565d0 and native
  tree storage/cleanup using those maps. Types3/7 retain their saved versions,
  steps and clear states after repeated loading. Only allocation/free are
  modeled in that fixture; no singleton/preferences, account or save is used.
- Native CPU execution verifies original Photon Hashtable construction,
  scalar Object construction, UID lookup, insertion, deep copying and cleanup.
  A tempting iOS template setter is the ARRAY overload and is rejected by the
  original scalar getter; it is not reused from Android. The adapter instead
  constructs original scalar byte/64-bit Objects (dimension0, size pointer1).
  Tests preserve an unrelated field, verify64-bit boundaries and independent
  packet copies, and account for every original allocation/free. Evidence:
  `ios-photon-packet-native-regression.json`.
- `sao_translate_photon_owned_sender` now connects that adapter to each bound
  private client. It requires the current generation, authenticated wire ID,
  same native GameApi/local UID, connected client and actual room state5.
  Only the owned outgoing sender field2 is translated. Missing/array/wrongly
  typed senders block; foreign senders pass unchanged. An absent field cannot
  become a fabricated UID0. Temporary SDK objects are per invocation and the
  original native account UID/character ownership is never changed.

Still incomplete: original startup/download manifest, file resolver and scene
completion wiring; installed native driver hooks; incoming identity/actor/profile
integration, room admission and quest synchronization/repeated-session handling.
The packet work is NOT a successful live Photon connection or playable co-op
test. Activation gates stay off until those pieces are connected; Probe2 stays
unchanged and another installation has not been requested.

### Original character hydration and download-screen progress batch

Source `9b277ae` passed both hosted jobs in
[40187954475](https://github.com/TwinSky234/SAOMD_Online/actions/runs/40187954475).
The ARM64 library now links the Download screen/resource adapter. Suites pass
15 character metadata checks,39 download-screen lifetime/progress checks and50
Photon route/lifetime checks, together with all previous suites. These hosted
tests use synthetic data and no live account or socket.

- `verify_ios_character_hydration.py` executes the original constructor and
  FULL0x23216c hydrator against original IPA master files. Master lookup,
  comparators, protected values and stat calculations execute unchanged.
  Level1 and level80 stats are verified for master35001. Host models supply
  allocation, RNG, read-only file IO and libc/libm primitives. This is native
  CPU execution, not a physical-phone/gameplay test or exhaustive character pool.
- The fixture reproduces an actual duplicate regression: absent evolution
  groups, slot skills, selectable colours, dungeon status and sortie records
  are cleared by the original full hydrator. `CharacterHydrationState` captures
  these existing native-only fields and supplies an owning overlay in original
  result maps. Repeated full native hydration preserves all five collections,
  native ID, owner and level, including level80. `ScoutDrawService` uses that
  same overlay and verifies metadata readback for old roster objects. Evidence:
  `ios-character-hydration-native-regression.json`. No existing game was read
  or modified by this fixture; its owner/IDs are synthetic.
- `DownloadScreenService` joins verified fresh-owner resource transfers to
  original UI methods0x93c94/0x939e8. It checks the current original manager's
  callback vtable, bound member, layer and UI, rather than retaining a callable
  with a dangling raw scene pointer. Enter/exit generations block delayed
  callbacks after closure/re-entry; changed registrations and backwards/invalid
  progress are rejected. The original visibility flag is respected. Zero
  missing files produce no fabricated100% event. Native enter/exit hooks still
  need installation together with startup dispatch.
- `verify_ios_download_progress.py` executes original DownloadLayer callback
  0x86538 and observes the actual UI sink arguments: event-code filtering,
  completed/total integers, float percentage and visibility. Synthetic events
  exist only in this CPU fixture; the device adapter does not invent an
  `EventAssetsManagerEx` or an original download-complete event. Only13 startup
  dependencies are pinned: full-release completion remains explicitly false.
- The Photon common destructor0x790a34 and both wrapper boundaries are now
  pinned. A per-client Destroying phase blocks reconnect/region routing and
  nested listener state changes during native cleanup; its original SDK argument
  objects remain alive until the matching destructor returns. Old generations
  cannot retire a replacement client at the same address.
- `verify_ios_photon_frame.py` executes original frame0x10d0f0, state/queue
  handling and SDK dispatch wrapper0x790f94. Six synthetic cases confirm virtual
  tick/peer dispatch order and the peer's correct this-pointer adjustment with
  empty outgoing queues. It does not connect or claim live multiplayer.

Still required: native Scout driver dispatch, stable new-ID reservation/current
formation fingerprint and UI recovery; full release/file resolver and startup
completion/verified username save; Photon wire identity, installed lifecycle
hooks, room/player/avatar/battle and repeated-session network integration.
The online activation gates remain off. No new IPA/install is requested and no
account, formation, member, equipment or existing player data has been changed.

### Native application recovery, startup retrieval and scoped Photon clients

Source `9c795d9` passed both hosted jobs in
[40185640873](https://github.com/TwinSky234/SAOMD_Online/actions/runs/40185640873).
The ARM64 library links the new native-application journal/coordinator, captured
Scout service, startup resource retriever and Photon client routing exports.
The suites pass60 native-application recovery checks,19 roster/item reader
checks,47 startup resource checks and42 Photon argument/lifetime checks, in
addition to the previous backend/claim/startup/Scout/co-op suites. HTTP tests
remain synthetic. There was no native account, formation or emulator access.

- `SAOScoutNativeJournal` saves an atomic INTENT before the original reward
  consumer can run. Its before/expected witnesses include native owner, stable
  roster IDs/master IDs/levels, item balances, wallet and formation fingerprint.
  The expected replacement-item totals are computed from the validated receipt,
  including repeated master results. A restart with the exact before-state may
  apply; exact after-state confirms without replay; partial/foreign/stale states
  block callback replay. It never "repairs" a formation. Confirmed APPLIED state
  cannot fall back to replaying an old before-state. Own metadata uses private
  file permissions and contains only explicitly allowed fields, no bearer token.
- `ScoutNativeCoordinator` now joins the authenticated backend receipt, native
  intent, original result application, native readback and existing backend
  hydration/ack methods. Tests simulate native state applied but callback ack
  lost; restart confirms without a second reward consumer call. HYDRATED backend
  recovery normalizes to the same saved RECEIPT intent. A partial native state
  deliberately remains pending; automatic absolute-state reconciliation is not
  implemented. Exact matching also blocks concurrent wallet/item/formation edits.
- `ScoutDrawService` can capture/clone the native callback at DRIVER ENTRY,
  before asynchronous HTTP. Its handle owns the callback through receipt recovery
  and releases on the main thread. It now exposes real native item/wallet/roster
  witnesses and a coordinator entry. Caller-provided formation fingerprints must
  come from a verified current native formation reader; that reader and the
  stable new-ID reservation/driver-dispatch path are still unfinished. A recovered
  result reports `ui_resume_required`; replaying rewards for animation is blocked.
- Original CPU execution now covers the UserCharacter constructor0x2b0a4, all
  ten initialized protected core stat slots and protected master/level setter
  roundtrips. Only allocation/RNG are modeled in that fixture. This validates
  object initialization and bounds. That earlier fixture does not cover final
  master-derived stats; the newer full-hydrator fixture above now does.
  Evidence: `ios-character-constructor-native-regression.json`.
  The separate original consumer fixture now also verifies the replacement-item
  increment path (10 + 50 = 60); its domain hydrator remains modeled.
- `SAOStartupResources` pins13 exact original startup dependencies, checks the
  native bundle first, reuses hash-verified cache and anonymously retrieves only
  missing/corrupted cache objects. Wrong native bundle files remain untouched.
  Transfers are bounded, size/SHA-256 verified, atomically cached and report
  completed transfer counts/bytes. Redirects, cookies and credential storage are
  disabled. The service requires a fresh ACCOUNT_BOUND ledger and a current-owner
  predicate; completed/existing accounts are rejected. Constructor makes no HTTP.
  It returns resolved logical paths and explicitly marks the release incomplete.
  Native file-path registration and original completion callbacks still need
  integration; the progress adapter is described above. A verified subset is not
  a full asset release.
- Anonymous read-only verification of the three missing Name Entry resources
  succeeded against existing public Storage: HTTP200, exact lengths2223/400/4863
  and matching original hashes. No files, buckets, schema, users or policies were
  changed. Evidence: `ios-name-entry-storage-verification.json`. Original private
  cache/resource bytes remain local; Git contains metadata only. Storage access
  follows the [official public asset URL contract](https://supabase.com/docs/guides/storage/serving/downloads).
- `PhotonClientRoutes` and native service exports now tie private app/version,
  clean auth, user ID, name server and Asia region arguments to each original
  client and its verified caller sites. Town and Party retain separate routes;
  queued connect acceptance does not imply a successful listener callback. Actual
  returns are observed, not fabricated. Generation tokens reject stale callbacks
  when client addresses are reused, and SDK argument objects live until the
  original client destructor returns. Unknown clients/callers pass through.
  Native driver and wire-identity proof gates are required before binding.
  Those gates remain FALSE in the observation bridge. No sockets, live rooms,
  avatar/battle packets or repeated-session network behavior were tested.

Remaining before an online IPA: broader character/resource verification;
stable new-ID reservation, native formation fingerprint and Scout
driver/UI continuation; original filename/download/startup scene callbacks and
verified username save; Photon native packet identity/dispatch, destructor hooks,
room/player/avatar/battle and return-session integration. Probe2 is unchanged,
backend_connected=false, with only its two previously verified observation hooks.

### Scoped Scout consumer and username acknowledgement batch

Source `2fdeadd` passed both hosted jobs in
[40183214360](https://github.com/TwinSky234/SAOMD_Online/actions/runs/40183214360).
This adds15 read-only roster assertions and6 saved-name callback lifetime/failure
suppression assertions to the previous passing suites, and links the adapters
into the ARM64 library. All account/HTTP tests remain synthetic; no IPA was made.

- The ORIGINAL Scout GameApi callback0x434230 already finds or constructs the
  drawn UserCharacter, appends it to its roster, seeds its native ID and owner,
  sets its master, and calls ValueMap hydration0x23216c. A full-roster fetch is
  unnecessary for this delivery path. `verify_ios_scout_consumer.py` now runs
  the original consumer for a new and an existing character. It verifies vector
  growth/free, preserved companion bytes, existing target pointer reuse and
  bounded GameApi writes. Constructor/master setter/full hydration are explicitly
  MODELED in this fixture; it does not prove final stats, equipment or gameplay.
- `ScoutRoster.hpp` reads the actual GameApi roster and protected master/level
  getters, checks unique IDs/masters/objects and native owner consistency, and
  verifies existing objects retain address, identity and level. The original
  getters themselves execute in `verify_ios_roster_getters.py`, including their
  checksum/XOR decoding and tamper-abort path; synthetic storage is unchanged.
- `ScoutDrawService` now checks the captured API is the singleton, validates the
  actual before-roster, invokes the original result consumer and verifies its
  after-roster against the expected stable-ID map. The supplied after-map alone
  no longer counts as native delivery proof. These reads do not write a party.
  The journal-to-consumer coordinator and interrupted native application remain
  unfinished. In particular, duplicate-only results require an independent
  native item-delivery witness: stable character IDs/levels cannot establish
  whether replacement items were already applied. The adapter is still inactive.
- Original DummyDriver updateUserInfo slot27 is just RET0x1d8850. Its GameApi
  acknowledgement is vtable0x11b8ab8/invoke0x427d48. Original CPU execution shows
  it writes the captured name BEFORE reporting status, even when status=false.
  `NameDelivery` therefore never invokes that callback to signal failure.
  `NameService` requires a fresh ACCOUNT_BOUND ledger, saved registration,
  authenticated profile owner/name matching the captured requested name, the
  same GameApi singleton and unchanged comment before acknowledging success;
  it then reads back the native name. No existing account is enrolled or edited.
  This is an inactive success adapter, not a username-saving endpoint. The
  backend still needs a verified name-save contract and the startup coordinator.

Evidence is retained in `ios-scout-consumer-native-regression.json`,
`ios-roster-getters-native-regression.json` and
`ios-name-callback-native-regression.json`. No original game binary/resources,
bearer token or account data were uploaded with these reports.

### Durable Scout recovery and registration callback batch

Source `2e6701f` passed both hosted jobs in
[40181634179](https://github.com/TwinSky234/SAOMD_Online/actions/runs/40181634179).
The dylib compiles/links for ARM64. Tests now pass101 backend,73 Scout recovery,
41 startup persistence and14 callback lifetime assertions, alongside all prior
Mission/Gift/Scout/Value/JSON/co-op suites. Tests use synthetic credentials/HTTP
and temporary files, never a real player, draw, account slot or native save.

- `SAOScoutJournal` and typed backend Scout methods now persist REQUESTED,
  RECEIPT, HYDRATED and DELIVERED stages. The original selection, owner, roster
  mapping, formation digest and `scout_` key are saved atomically before a draw
  request. Recovery reuses that key; a saved receipt triggers only a fresh
  authenticated owned-profile read, and a delivered operation never draws again.
- Recovery covers loss of the response after the synthetic server committed,
  mismatched/failing profile refresh, restart at the saved-receipt stage,
  changed native IDs/formation digest, stale acknowledgement, another owner,
  and corrupted metadata. The lost-response test makes two POST attempts with
  one server-side charge; later receipt recovery makes no further draw POST.
  Journals contain no bearer credential and reject unknown transaction fields.
  Native result acknowledgement requires reconciled ownership and formation
  readback; it does not write or restore a formation itself.
- Fixed a concrete enrollment mismatch: the actual bootstrap contract returns
  HTTP201 when a player is created. The iOS transport previously rejected201.
  It now accepts201 only on the exact registration POST and retains the verified
  boolean `created` field. Calling registration for an existing saved owner
  performs no HTTP and returns created=false without editing its identity.
- Added the exact original registration callback adapter: the message is an
  empty `std::string` passed BY VALUE. The original GameApi moves from it.
  Fresh-only ledger registration acknowledgement is saved before the callback;
  restart/retry cannot replace its bound owner/player code or enroll an existing
  native account. These adapters are still not installed into driver dispatch.
- `verify_ios_photon_callbacks.py` executes the original connect-return success
  and disconnect handlers, plus the error state prefix up to its UI/broker
  dependency. It observes the original Cocos state event and checks the only
  object write is NetworkLogic's state byte0x298. No native account/formation
  object is installed or accessed. The error-prefix case explicitly does not
  claim the complete error callback returned. Evidence:
  `ios-photon-callback-native-regression.json`. The route map now pins14 functions.

The main remaining native Scout work is full hydration verification and
connecting the durable transaction to the actual result consumer. Inspection of
the original full-roster fetch found an equipment/character combined callback;
feeding a Scout delta to that path would be unsafe for existing equipment and
party state. Original UserCharacter allocation0x830, constructor0x2b0a4 and
ValueMap decoder0x23216c are used by the narrow consumer path above; their full
hydration/ownership behavior has NOT been validated or activated.

Startup still needs the complete username/download/scene dispatch integration.
Photon route arguments and native state callbacks are verified in offline CPU
fixtures, but live native scheduling, identity/packet translation, room roster,
avatar/battle flow and repeated-session cleanup remain unconnected. The installed
Probe2 still has only its two observation hooks. This is not a completed online
IPA; no installation was requested and no account/formation was changed.

### Scout delivery, startup progress and Photon argument batch

Source `43eee13` passed both hosted jobs in
[40179240387](https://github.com/TwinSky234/SAOMD_Online/actions/runs/40179240387).
The ARM64 dylib links all new adapters. The new suites pass31 Scout receipt/
delivery assertions,36 fresh-only startup persistence assertions and17 Photon
route/object-lifetime assertions; all earlier suites also pass. HTTP remains
synthetic. No account, balance, inventory, formation or emulator was changed.

- `ScoutDrawData` converts an authenticated, journal-bound receipt and before/
  after owned profiles into the original iOS result fields. It requires verified
  native roster readbacks; it never assigns or compacts native IDs. A changed
  formation revision, party, existing character level, backend-owned ID or local
  ID rejects delivery. New characters, duplicates and eleven-result copy counts
  are tested. Delivery uses the refreshed wallet, not a replayed receipt balance.
- `ScoutDrawDelivery` forwards the exact `LotteryResult&,bool,ResponseValue,
  const string&` signature. The result remains opaque and borrowed during the
  callback; Android's different result layout is not allocated or retained.
  `ScoutDrawService` also checks the selected character banner is already in
  the original GameApi catalogue before invoking its consumer.
- `verify_ios_claim_parser.py` now runs the original draw decoder0x5c453c on
  current-SDK synthetic allocations. It verifies master35001, native ID96,
  level1, wallet82, one callback, copied per-character data, and result-vector
  destruction after the callback. Existing claim/catalogue/tutorial fixtures
  still pass. Evidence: `ios-scout-draw-native-regression.json`.
  Test allocations are relocated to avoid hosted-Mac ASLR collisions with the
  original executable. The decoder itself is not replaced.
- Startup metadata now persists the original `tutorial_type`,
  `tutorial_version`, `step` and `clear_state` records atomically. Original
  GameApi disassembly distinguishes version from step; they are not conflated.
  A completed guide cannot be reverted by a delayed start. Restart, invalid
  version, malformed progress and cross-owner rejection are tested. The
  fetch-progress adapter restores these records; start/clear adapters save
  before acknowledging the original callback. Unidentified step callers are
  still rejected. Existing-account enrollment bypass remains intact.
- `PhotonRoute` prepares the private app/namespace, name server, Asia region
  and registered numeric identity using original SDK JString/auth constructors.
  The authentication object is created fresh; historical auth parameters and
  tokens are never forwarded. `verify_ios_photon_auth.py` executes original
  constructors, user-ID setter, connection-auth copy and destructors, checking
  deep copies, input destruction, object bounds and complete buffer cleanup.
  Evidence: `ios-photon-auth-native-regression.json`.
- `photon-routes609.json` pins12 original SDK/network function boundaries and
  four original call sites, including both connect branches. It records the
  historical custom-auth route rather than assuming an app-ID edit is enough.
  API concepts were cross-checked with the
  [official Photon authentication documentation](https://doc.photonengine.com/realtime/v5/connection-and-authentication/authentication/custom-authentication);
  native layouts/offsets come from the pinned build609 executable and CPU tests.

**Still inactive/incomplete:** charged Scout transport/journal and native owned-
character hydration/readback must be joined to result delivery and verified in
the actual consumer. Username submission, resource-download callbacks and the
complete startup scene chain remain unconnected. Photon argument preparation is
not an SDK connection: graft dispatch, original scheduling/callback handling,
room roster/avatars, Ready/Depart, battle and repeat-session teardown still need
integration. No live Photon connection has been attempted or reported as passed.
No IPA or installation request was made for this batch.

Implemented but not activated in the game's driver dispatch:

- Keychain account transport, explicit-only registration, fixed HTTPS origin,
  response ownership checks, bounded HTTP and main-thread completions.
- Persistent claim journals for Mission/Gift, free Shop and tutorial Scout.
  Retries retain request identity; a separate wallet read avoids stale totals.
  Journals contain no bearer credentials and require native acknowledgement.
- Main-story clear transport matching the existing registered backend contract,
  including `story_` receipt keys and restart recovery after a lost response.
  Replies must contain the saved quest and consistent Mission unlock flag;
  this transport does not create trophy witnesses or grant rewards itself.
- Exact claim request schemas reject extra fields, unsupported products, invalid
  numeric types, duplicate IDs and unsupported mission operations.
- Original Mission-list callback adapter, pinned72B Mission records, original
  master setter and asynchronous callable ownership.
- Original Gift-list callback adapter, pinned64B UserReward records and transfer
  into the original GameApi owned vector. Count-only mode updates the badge
  without allocating/transferring records or replacing the existing list.
- Shared bounded JSON-to-native ValueMap conversion, with original ARM64 string
  hashing, map lookup, tag/accessor and missing-key behavior checked against
  synthetic allocations compiled with the current Darwin SDK. All allocations
  remain borrowed during original decoder calls; no Android libc++ layout is used.
- Mission normal/daily single and Claim All plus Gift claim service adapters.
  They invoke the original iOS RealDriver reward parsers and exact GameApi
  callback fingerprints, then acknowledge the persistent request only after
  native consumption. These adapters remain INACTIVE in driver dispatch.
- Reward-only payloads cannot include profile/party snapshots. Wallet and claimed
  item quantities are refreshed before delivery; an old receipt cannot overwrite
  a newer wallet/material balance. Item refresh uses bounded authenticated pages.
  Title records carry slot_id0 as required by the original decoder.
- Read-only mapping of199 driver slots (183 unambiguous names) and589 named
  callback tables. `ios/native/bindings609.json` remains disabled: static mapping
  is not runtime validation of every feature.

Latest native build [40142083974](https://github.com/TwinSky234/SAOMD_Online/actions/runs/40142083974), source `4142be2`, passed both hosted jobs and ARM64
compilation. Tests passed81 backend,41 quest/claim contract,10 callback lifetime,
11 Gift ownership,107 recursive Value ownership,15 bounded JSON conversion,
9 claim-carrier delivery and12 claim/formation isolation assertions, plus the
Mission layout/ownership suite. ASan/UBSan cover the native lifetime tests.
All HTTP is synthetic; no existing account or database player was touched.

`tools/verify_ios_value_snapshot.py` executes original build609 hashing/equality,
Value accessors and JsonHelper reads on current SDK objects. It covers short and
long keys/strings, numbers, bools, vectors, maps and absent keys. Only libc memcmp
is modeled. Evidence: `ios-value-native-regression.json`.

`tools/verify_ios_claim_parser.py` executes the original single-Mission parser
0x5cb484, all-Mission parser0x5cc3b4 and Gift parser0x5b549c against the compiled
synthetic receipt maps. Each emits one successful callback with the expected
wallet and Mission ID. It also verifies the Gift output is destroyed AFTER its
callback, whereas Mission output ownership transfers to GameApi. No borrowed
snapshot allocation is freed. Models include allocation/free, string construction,
request logging and the singleton/master pointer. The real GameApi claim
consumer and Receive popup are NOT exercised by this fixture. Evidence:
`ios-claim-parser-regression.json`.

`tools/verify_ios_gift_callback.py` executes the original list callback, vector
copy and cleanup: list success frees old records/strings, failure retains them,
and count-only success preserves the list. Its modeled allocation/memcpy/event
boundaries are documented in the tool. Evidence: `ios-gift-native-regression.json`.
All three are CPU fixtures, not physical-device/network validation.

Still outstanding before a full-feature phone candidate: account startup and
native609 compatibility gating, owned profile/inventory/formation synchronization,
Scout delivery, activation/consumer validation of Mission/Gift claims and Receive popup, quest trophy
witnesses and reward delivery, original startup/download/tutorial flow, Shop and
Notice UI, and Town/co-op networking/quest lifecycle. Shared backend reads or
static callback mappings do not make these gameplay integrations complete.
Unverified historical key-payer/drop-roll rules remain unresolved on Android too;
the iOS port must not claim invented rules are original behavior.

## Scout, startup and multiplayer integration batch

Latest compiled source: `f0e0de8`, hosted run
[40176624232](https://github.com/TwinSky234/SAOMD_Online/actions/runs/40176624232).
Both jobs passed. In addition to the previous suites, the run passes92 backend,
18 Scout,22 startup-ledger,19 co-op contract and30 co-op session assertions.
All HTTP and player identities in those tests are synthetic. No real players,
account slots, currency, selected formation or inventory were changed.

Implemented, still behind the inactive driver/account activation gate:

- Scout catalog converts authenticated backend entries into original iOS
  `lottery_list` maps, validates pool/weight/price metadata and accepts only
  verified local image paths. The original list decoder0x5c2c40 receives a
  lifetime-owned callback, and original wallet setter0x407734 publishes the
  current balance. This path NEVER submits or charges a draw.
- Fresh-only startup enrollment records are atomic and owner/fingerprint-bound.
  Existing credentials, native files or a saved formation bypass enrollment.
  Reopening restores completed original tutorial IDs; an empty refresh cannot
  erase the saved set. Unknown/unverified master IDs and a different owner are
  rejected. Corrupt metadata is never silently replaced with a fresh account.
- Original fetchTutorialAll decoder0x5a9268 receives that saved tutorial snapshot
  through its actual56B response shape and exact GameApi callback fingerprint.
  Completion is recorded only by the separate original-completion path; no
  guide/quest is automatically marked complete by constructing the ledger.
- Multiplayer identity and directory transport use the existing registered
  owner. Numeric mapping allocation is not player registration. Requests and
  replies have strict action/session/room checks; directory reservations are
  explicitly NOT Photon connection or battle readiness.
- Co-op session state tracks original native room/roster/loading/quest/leave
  observations. Each new party has a new generation; stale previous-party
  callbacks are rejected. End/leave clears ready/roster/session metadata and a
  timed-out return requires an observed native peer reset. This bookkeeping
  does not manufacture SDK events, edit characters or change party formation.

`ios-scout-tutorial-parser-regression.json` records original ARM64 decoder
execution on current SDK synthetic allocations: the Scout list emits the correct
client ID/type/price, tutorial state emits IDs3/7, and prior claim checks still
pass. Modeled boundaries include libc/string allocation and request logging;
this is not a real menu, tutorial battle, Scout acquisition or Photon test.

Resource recovery: `ios-startup-resource-audit.json` checks all13 declared
original startup UI dependencies against the owner's IPA. Ten font/download UI
resources are byte-identical. Exactly three Name Entry files were missing and
have been recovered from hash-pinned local original resources (7,486 bytes).
The untouched input executable fingerprint is verified before staging. The local
overlay is at `outputs/ios-startup-resource-overlay-v1` relative to the task root;
only its audit metadata is committed, not game assets. The tool writes a separate
new directory and rejects path traversal/differing native resources. No IPA was
modified or packaged. Actual Name Entry callbacks/download progress remain to
be integrated and exercised before claiming the startup flow works.

`ios/native/network-bindings609.json` maps original NetworkLogic/TownNetwork/
PartyNetwork and Photon client/peer RTTI vtables with method byte fingerprints.
Method semantics remain unverified and every binding remains disabled. This
mapping must not be treated as a connected multiplayer implementation.

Still required before the requested broad IPA: Scout confirm/draw journaling,
native owned-character hydration and result readback; original username/save and
downloader callbacks; bootstrap/resource activation on a proven fresh owner;
and the original Photon SDK connection, avatar/slot, Ready/Depart, battle and
return callbacks wired to the new session guards. The existing phone build is
still Probe2 with backend_connected=false. No reinstall is requested.

## Probe2 correction: Windows/iOS graft ABI mismatch

The owner installed probe1 through iloader and reports the game opens/plays.
Its diagnostic JSON reported startup_attach=-4, town_attach=-4 and zero callback
counts. Thus loading/signing works; native hook execution was NOT successful.

Root cause verified from emitted bytes and the compiled ARM64 reader: the
Windows Gum devkit writes 24-byte GumGraftedHook records with user_data at16;
the iOS devkit searches packed 20-byte records and writes user_data at12.
Both native searches fail for the original table, explaining policy violation.
The initial branch-target validation missed this cross-platform layout issue.

`tools/normalize_ios_graft.py` converts only pinned ABI1 explicit-hook tables,
compacts records and rewrites all three per-hook literal references to the
new flag/context locations. It rejects active tables, imports, unexpected
templates and mismatched offsets instead of guessing.

`tools/verify_ios_graft_reader.py` executes the actual compiled iOS lookup routine
under Unicorn (only its external libc bsearch is modeled). Both lookups fail
before conversion and succeed after it; the correct context pointer is written.
Four additional native trampoline executions verify entry and exit context
delivery for both hooks. These are CPU fixtures, not physical-device proof.
Probe2 adds runtime table ABI/count/offset diagnostics. All account/formation
preservation constraints remain in force; the probe stays offline.

Replacement bridge build: hosted run40130279648, source `e28a0c4`, both jobs
successful. New dylib SHA256:
`8239ac94684e5c6fd1766a60e67e7bed1188ec0deb10233588b3f0e5ab3039f7`.
The same native reader/trampoline fixtures passed against this new compiled
dylib; six additional fail-closed checks rejected unsupported/active/duplicate
normalization inputs. Normalization changes only21 bytes in the grafted areas.

Final probe2 executable SHA256:
`a2b0faf0f657ba41896e1360d7ac15331dd726f16e71c6bbd559f53559c99b9d`.
Final IPA SHA256:
`719c5e0fd99d8c62f681c559fb17389e07610189f8c1332174547efb2382f407`.
File `SAOMD-iOS-hook-probe-2-unsigned.ipa`, 2,787,673,157 bytes, is retained in
the owner's Downloads with its JSON manifest. All ZIP entry checksums passed;
45,983 original entries retain their CRC/size and the Downloads copy hash matches.
The owner installed this update and supplied attach results0 and positive
startup/Town call counts, retained in the physical-phone report above.

Both diagnostic candidates are based on the owner's unchanged `SAO MD v8.ipa`.
Probe1 was installed and played on the physical phone, but its hook attachments
failed as described above. Probe2 hooks are now phone-validated. Neither is the
full online restoration. Target: stock iPhone 17 Pro Max, reported iOS27,
iloader on Windows.

## Completed and checked

- SAOMD workflow and sources pushed to `codex/personal-backend` in this repo.
- Hosted run [40126124966](https://github.com/TwinSky234/SAOMD_Online/actions/runs/40126124966)
  compiled the Windows grafter and ARM64 iPhone dylib successfully.
- The Windows executable ran locally and grafted the two pinned game locations.
  Both patched branches point inside the new `__FRIDA_TEXT0` segment. No Mac is
  required on the owner's PC to prepare these hook locations.
- Adding the native bridge loader left the original code/data section addresses
  and contents unchanged before the two intentional graft patches.
- The packager copies original resources, checks their CRCs/sizes, isolates the
  app identifier, removes stale signatures and emits a checksum manifest.
- No game binary or original IPA was uploaded to GitHub. Small compiled tools
  are retained as prerelease assets in the private SAOMD repo because Actions
  artifact storage was full. Existing artifacts were not deleted.

Pinned original ARM64 executable:
`30e8c558f98cb9aa59d932324c10f21e8349ecc051e716edbc0d7820f7dd1d3e`.
Prepared executable:
`ef5192299ddd76640bfa9340b2bc847ff91b2212b27b05b47397e7313277d383`.
Hook offsets: StartScene virtual slot98 `0x32a320`, TownScene virtual slot98
`0x140858`, relative to the original Mach-O image base `0x100000000`.

## First phone test

The app is named **SAOMD Hook Test**, identifier `org.saomd.revival.hookprobe`.
iloader must re-sign its unsigned IPA. The native bridge only observes two
callbacks, records attach status and counts first calls; it makes no network
requests and does not write original game save objects.

Look in Files → On My iPhone → SAOMD Hook Test for
`SAOMD-iOS-Diagnostics.json`. Attach result0 means GUM_ATTACH_OK. A positive
startup/town call count is also needed to demonstrate actual callback execution.
Probe1 installation/launch and Probe2 hook execution are user-confirmed.
No CPU fixture or simulator result is presented as physical-device verification.

## Remaining online work

Port callback identities and object layouts for startup/tutorial, account
transport/Keychain, progression/rewards, Scout, Mission/Gift/Notice and Town/co-op.
Shared master files match Android for the seven checked catalogs, but this does
not establish native compatibility or missing historical server behavior.
The diagnostic IPA enables none of those online features yet.

## Preservation and repository boundaries

No Android installation, existing player, account slot, currency, inventory or
party formation has been edited. No iPhone database account was created. The
original IPA is unchanged. The original dirty Android development checkout was
left intact; iOS work uses a separate worktree on the user-requested branch.
EstateVision's workflow was a reference only. No EstateVision source change,
remote push, or Actions build was performed for SAOMD.

### Fresh-player tutorial eligibility after Test35r2

The reset-device trace showed successful fresh registration, retained owned
profile, and18 verified startup UI files, but no Name callback, tutorial start
or clear, or DownloadLayer entry. The account is retained; no further reset is
part of this repair.

Recovered original getter0x4fdad4 calls the offline predicate at0x4fdaec and
returns true for every tutorial immediately when offline. This bypasses actual
`tutorial_clear_state_{type}` preferences even on an empty save. The existing
owned Photon runtime now selects the normal branch only at return0x4fdaf0 for
the authenticated native owner, matching enrollment and original-flow revision1.
It leaves the original exemption mask (types0/10/13/16), saved clears, and all
other offline reads intact. No tutorial flags, username, formation, account or
quest progress are written. Diagnostics add `original_tutorial_clear_reads`.

`verify_ios_tutorial_eligibility.py` executes the actual getter for20 types,
both offline choices and both saved-clear states (80 cases), with synthetic
read-only preferences. All pass; native API and preference fixture bytes remain
unchanged. See `ios-tutorial-eligibility-native-regression.json`. This establishes
the bypass and its original alternative, not an end-to-end phone result. Original
Download scene scheduling and full name/tutorial completion remain unverified.

### Test36 fresh startup feedback: original initialization and beginner Scout

Device feedback and diagnostics confirm guides3/4 started while Name callback
and opening training never ran. Native saved flags1/2 remain false. The offline
StartScene's actual continuation3300bc unconditionally requests Town(label2).
Recovered SceneFactory2e4820 maps label3 to InitializeScene71f128; its original
update721558 creates InputNameLayer72227c at phase12 when its own gate is set,
then advances13. Original state14 also has a separate offline shortcut721b1c.
`verify_ios_intro_route.py` executes those original callback/factory/name-gate
branches with synthetic UI factory observations. No account, formation, flag or
real scene is changed by the test.

Added one signed hook3300bc (63 total). A matching enrolled fresh owner with
unfinished native intro flags is routed from the exact StartScene continuation
and phase22 into original InitializeScene, argument0 (no repeated opening movie).
Completed/foreign/legacy accounts retain the original continuation. The matching
InitializeScene tutorial-data read721b1c alone uses the normal branch. Startup
diagnostics expose route count/hook activation. This is original-scene wiring;
end-to-end initialization callbacks, name/training and release downloading still
require phone testing. No completion flags or scene phases are fabricated.

Eligible unclaimed beginner catalogue now contains only type4/id4005; after a
claim it remains exclusive only while original guide3 is active, so an eligible
replay does not hide normal Scout forever. It preserves progression locks and
avoids the four serial paid/weapon/wallet reads for the free guide. Added tests
cover single-row selection, completed-guide return and malformed locks.

First draw previously hashed all41,905 archive files (3,329,810,499 bytes).
Shared Scout preflight now checks191 files (18,512,143 bytes), starts while the
catalogue loads, and leaves all selected-unit files protected by the existing
manifest/hash-on-use resolver. Tests distinguish corrupt Scout assets from an
unrelated corrupt quest, retaining traversal/symlink/hash checks.

Beginner receipt recovery now presents the saved native result before transport
cleanup acknowledgement; a missing cleanup reply cannot hold its UI for25sec.
Durable receipt, native intent, readback and checkpoint ordering are retained;
cleanup cannot trigger another grant. Extended recovery tests include a cleanup
callback that never replies. IMPORTANT: authoritative reward persistence is
still before native result presentation. The user's requested result-screen
inventory-commit protocol is NOT implemented by these changes; it needs a
separate reservation/finalization contract and original result-screen hook.


### Test37 compiled intro/Scout candidate, build60941

Source6c97840 passed macOS build/test run41446529484 (3m34). The actual
compiled bridge passed126 reader-layout cases and126 enter/leave trampoline
cases for63 hook sites. Packaged thin IPA15,820,849 bytes, SHA256
8506f268362e5554e95479086568761122cdf3571fc63feb61f717c162ff6a9a.
No account-reset metadata; copied IPA CRC, plist60941, private bundle and bridge
SHA verified. Current iPhone owner and all formations remain untouched.

Physical startup/name/battle, beginner-only catalogue and improved draw timing
remain pending user verification. This candidate does NOT implement database
award finalization on result-screen entry; do not describe it as result-only
saving or fully instantaneous Scout. Existing server grants remain durable
before native delivery. See ios-test37-intro-scout-build-validation.json.


### Test37 clean-start reset requested after ordinary Test37

User explicitly requested a fresh reset and confirmed the app closed. Verified
current iPhone identity before clearing only that app save (45 entries,
1,403,464 bytes), retaining all downloaded resource cache directories. Deleted
exactly one server test account and9 related rows; transaction checked28
ownership tables for unchanged other-account data. No new backup requested.
Packaged Test37 Reset60942,15,820,966 bytes, with owner/fingerprint-bound
Keychain cleanup pending installation. SHA2566044ae0b96b44a51a88df67f1e029e16f0d4ca87cf83d72dd0732b2bc973b89b.
This IPA includes all ordinary Test37 code; no need install Test36 Reset first.
Name Entry and full tutorial still need physical verification.


### Test37 feedback: missing intro and blocked World Map

Phone60942 reports beginner-only Scout delivered/checkpointed successfully.
No name reply, no intro redirection, no quest saves/results; guide12 active,
name/battle flags1/2 still false. The fresh owner and formations are preserved.
The screenshot shows an active tutorial input mask on World Map, not proof of
a failed quest-result save.

Recovered original4c0174..4c0188: offline mode calls chapter-button setter163008
with true regardless of saved UserChapter+5. Guide510068..510080 chooses the
last button with +48d true. Therefore forced all-enabled chapters can direct
the guide away from the genuinely unlocked chapter. Added exact4c017c
owned-owner online predicate; every other caller remains unchanged. Actual
ARM64 regression covers four saved-playable/offline combinations.

Moved startup routing from individual functor3300bc to actual BaseScene
transition228ae8, restricted to original StartScene vtable, destinationTown2,
verified same enrollment/owned context and pending original intro. No assumed
phase22 or callable wrapper layout; original transition/factory receives label3.
Added attempt/context/phase diagnostics to distinguish a missed call from a
rejected context. Original intro and chapter touch recovery need phone testing.
No account/reset or fabricated quest completion is performed.


Test38 source2d5db93 passed macOS build/test run41451066180 (3m43).
Actual compiled reader126 cases and trampoline126 cases passed for the changed
63-site set, including228ae8. Packaged build60943,15,821,923 bytes, SHA256
a2cc63b9354b8dd59d1cd947e9f1aacbc69b34a6e4eb5f90c51fc1e75dc82d42.
Copied Downloads file verified for bridge SHA, plist, ZIP CRC, absent reset
metadata. Current owner, completed beginner Scout and formation retained;
physical Name Entry, opening battle and chapter-input checks remain pending.


### Test38 feedback: exact ownership race and Scout-guide persistence

Phone60943 reaches the228ae8 hook: StartScene phase22, matching enrollment,
pending intro true, preferences available, but owned_context false. Later
preflight is fully valid and same-owner checkpoint loads. The earlier direct
route consequently falls through to Town before verification finishes.

Changed that pending-only transition to hold a native cocos Ref lease and retry
on main until the original verified profile context is ready (100ms, bounded
30s, owner/enrollment/scene/phase rechecked). It does not route an unverified
profile or modify the party. Exact native retainb6a9a4/releaseb6a9b4 balance
executed in the regression. Existing completed/nonfresh accounts retain their
normal transition. Diagnostics expose deferral/wait/route outcome.

Delivered beginner transaction exists; local tutorial_clear_state_3 is true
and tutorial_step_3 is1, but ledger guide3 remains started0. Guide4 is already
cleared. Following party guide changed the formation legitimately, so repeating
the delivered draw fails its old formation digest guard. Do not replay or
regrant it. Added a completion reconciliation before original tutorial snapshot/
progress responses and checkpoint capture. It requires the actual original
clear flag/final step, original start/version, same-owner DELIVERED journal,
and matching receipt/backend/native reward mapping observed in live roster.
It records only original guide3 completion, leaves formation and all quest
clears unchanged, and does not infer completion from a server grant alone.
Nine synthetic cases cover missing flag/step, numeric flag, foreign owner,
undelivered receipt, absent reward and repeated completion. Physical startup/
next-guide behavior still needs verification; no phone data was edited.


Test39 sourceb44cc49 passed macOS build/test run41453882878 (4m04),
including50 fresh-owned-profile/guide-completion assertions. Actual bridge
reader126 and trampoline126 cases passed. Packaged60944,15,829,776 bytes,
SHA2564a8112a720e8b643eaf8d9d4941d5197d0060c420a02d175353483c3a7fc8576.
Downloads copy verified for embedded bridge SHA, plist and ZIP CRC. No reset,
phone-write or live database operation in this turn. Original intro and next
guide remain pending on-device verification.


### Test39 regression: pre-profile scene admission cannot await Town ownership

Phone60944 records two intro deferrals, timeout, zero profile requests/replies,
zero Town entries. The native profile request is downstream of the Town/intro
transition, so waiting for ownedNetworkContext at StartScene is a dependency
cycle. Removed that wait and all retained deferred-scene callbacks.

Original initialization is now admitted only before native profile materializes:
matching registered owner+player_code, durable enrollment, original flow1,
ACCOUNT_BOUND and missing original intro flags, and empty native GameApi.
This selects only the original InitializeScene UI; profile hydration, name
saving, Scout and Photon still require their existing authenticated guards.
Native InitializeScene includes profile-data clearing, so populated native
profiles must never enter through this recovery. Five admission cases added.

Kept the completed-Scout guide reconciliation. Added read-only original intro
update721558 observer (64 hook sites) to record the actual native phase without
forcing phase bytes, completion or party changes. Full original intro flow
remains pending physical verification. No reset or account edits.

Test40 sourcefe45744 passed macOS build/tests41601517341 (3m42).
Actual bridge reader128 and trampoline128 cases passed for64 hook sites.
Packaged60945,15,829,645 bytes, SHA256
17989ecac94024f1c189234cbfe48e5ec8f80bd21a53880e57dc6fbd16d209d2.
Downloads copy verified for bridge SHA, plist and ZIP integrity. No reset
metadata, phone save writes or live database edits. Home-screen recovery and
original intro continuation remain pending physical verification.

### Test41 chapter-guide candidate after Test40 feedback

Phone60945 confirms startup routes and profile loading, completed guide3 repair,
no repeated Scout, guides3/4 saved complete and guide12 started at step0. User
reports lit Chapter1 cannot be selected under the darkened guide. No quest
save/result callbacks occurred; this is chapter-guide input, not clear delivery.

Original TutorialQuestChapterSelectLayer50ffe8 selects the last widget whose
+48d playable byte is true; it does not consult projected GameApi progress.
Existing progress updates the cache, while rows can retain captured offline
availability. The chapter presentation listener now reconciles a mismatching
widget through original setter163008 using the same verified progress and
original difficulty. Event/unknown chapters, actual clears, rewards and party
are unchanged. Physical cause/repair remains unverified until the next run.

Read-only original-guide entry/click observers50ffe8/50ffb4 report selected
chapter, child tags/playable flags and clicked tag. No touch/step/guide clear is
fabricated. Original native execution verifies stale [1,1,1] chooses1003,
[1,0,0] chooses1001 and [1,1,0] chooses1002. Observer invocation captures the
borrowed guide on entry, uses it synchronously on return and retains no pointer.
No phone writes, reset or database mutations in this turn.

Test41 sourcedfbe694 passed macOS build/tests41604096770 (3m50),
actual-reader132 and trampoline132 cases for66 sites. Packaged60946,
15,830,086 bytes, SHA256
923556da97f5ca75816b25e6040f66ef1135660bca9eee155a6cd94893ef2e52.
Downloads copy verified for embedded bridge SHA, expected plist, ZIP integrity
and absent reset metadata. Physical chapter-guide input remains pending.
Account/formation and actual quest-clear state were not edited.

### Test42 zero-target recovery from physical Test41 evidence

Phone60946 logged ten original guide clicks with clicked_chapter1001 but
selected_chapter0; chapter availability repair count0. Thus Test41 did not
resolve the input block, and the native availability flags were already current.
The original setup50ffe8 exits before writing +39c when the scroll is hidden.
Its original click50ffb4 accepts only an exact match with that field.

A zero-target guide may now synchronously retry its original setup during a
REAL incoming click, only if the native last playable row/tag is the clicked
main-story chapter and server-verified progression unlocks that difficulty.
No target byte is directly written by the bridge. Original setup computes it,
then the original handler decides whether to accept that same user click.
Wrong/locked/event/foreign/no-row cases cannot initiate this recovery. There
is no deferred pointer, synthetic tap, guide clear or quest completion.

Original ARM64 setup and click filter executed with modeled UI primitives:
hidden setup leaves0 and rejects1001; visible setup selects1001 and accepts
its real click;1002 remains rejected. Keep initial availability reconciliation
but physical evidence, not that prior hypothesis, drives the new repair.
No account/formation/reset/database edits. Physical success remains pending.

Test42 source605b4d1 passed macOS build/tests41606035098 (3m44),
actual-reader132 and trampoline132 cases for66 sites. Packaged60947,
15,829,807 bytes, SHA256
85496d2a156dbb3f209041c2c0e6d9e015c8ced85554965f0fa4093a31f08f0b.
Downloads copy verified: embedded bridge SHA, plist, ZIP CRC, no reset metadata.
Original full target-setup/click-filter emulation passed. Physical success still
pending; account, formations and real quest clears were not edited.

### Test43: remove the Test42 full-setup replay that caused a native crash

Physical60947 crash: EXC_BAD_ACCESS at30, top QAGLac3498 via7286c4,
728a9c,cf3a8,3b9de8 and scene event dispatch; then native510110 and
observeChapterGuide in the bridge. The full50ffe8 setup replay dispatched into
a UI transition from inside the real click listener. Test42's synthetic setup
modeled UI dispatch and did not validate that downstream physical side effect.
Do not call that replay safe or fixed based on the prior model.

Removed the full-setup call entirely. With the same actual click, native last
playable row, matching widget tag/chapter, verified stage unlock and missing
zero target, repair only guide+39c (the exact target word stored at native51007c).
Then the unchanged original50ffb4 handler owns selection/transition. No scene,
event, target setup, synthetic input, tutorial completion or quest clear is
invoked by this repair. Never replace an existing nonzero guide target.

Added C++ negative/byte-witness cases: locked, wrong tag, wrong difficulty,
nonzero target; only the4 target bytes can change and progression sets remain
unchanged. Original ARM64 target getter/store then click filter execution passes,
with no setup-event replay. Account/formation/reset/database untouched. Physical
success and downstream native resource loading still need phone verification.

Further native identification: the failing UI is TutorialGuideUI (vtable10cbd50),
touch_guide binding, tap animation. Its data+4a8 is null at ac3498. The original
SSBP/atlas files exist in the archive manifest; physical binding/preload has not
been verified. This is ShowGuideNavigationEvent, not evidence of a quest scene.
Test43 removes the callback replay that invoked it; it does not claim to have
restored the missing tap animation or all downstream tutorial resources.

Test43 source0fb2900 passed macOS build/tests41617105548 (3m45),
reader132 and trampoline132 cases for66 sites. Packaged60948,
15,830,075 bytes, SHA256
0b9b5be968927e8ca87c63c18d4a5fb4563e2568bf49192e9a97f2f461a12ba8.
Downloads copy verified: bridge SHA, expected plist, ZIP CRC, no reset metadata.
Physical chapter tap and subsequent quest UI still pending. No account,
formation, quest-clear or live database edits.

## Test44: original pre-profile tutorial reads and explicit iPhone reset

Source37a0250 restores preference routing before PhotonRuntime exists. The
InitializeScene continuations7221f0/722234 ask whether tutorial2 is clear;
the offline getter reported true even with a false saved flag and skipped
both tutorial/release and fetchTutorialAll. A StartupRuntime listener at the
already-grafted665198 site removes only that shortcut for return sites4fdaf0
and721b1c, during an admitted original intro with matching owner/enrollment
and a pending original name/battle. It does not retain a scene, run setup
again, synthesize a tap, or write any tutorial/quest/formation flag.

Native emulation verifies80 getter cases and8 original startup continuation
cases, including saved-clear and offline negative cases. Native start/clear
request producers also execute for all19 supported types (38requests). This
does not prove all19 guides' UI, resources, rewards or physical completion.
The160-case synthetic guard test and existing macOS test suite passed in
build41622834069 (3m35). Reader132 and trampoline132 cases pass for66sites.
Tutorial diagnostics now retain the last start/clear type, version/step,
write result and rejection reason; handled failure replies no longer count
as successful tutorial acknowledgements.

Test43 feedback ledger had guides3/4/5/12 cleared,15started; name and opening
battle remained uncleared. No new OS crash report beyond Test42 was found.
Original TutorialEquipmentLotteryLayer uses tutorial15 and requests a type5
Lottery (262d28..262d30,2638c8..2638d4). That is a separate original equipment
guide, not another character beginner draw. Its free type5 catalogue/delivery
still needs verification/integration; do not call every tutorial restored.
Likewise touch_guide SSBP exists but native preload/binding remains unverified.

Packaged Test44/build60949:15,830,628bytes, IPA SHA256
8df0e8de88f96a3b7166ce9f1a2cc9078e84e55efee1dc1d8b6ad7951ccc5bf4;
bridge SHA25616653ed6d75add684cb78717ecdcbd7abdfdccaa7841564784ba2e594d53266d.
The private local IPA has exact-owner/fingerprint reset metadata (not committed
here). User explicitly requested resetting this iPhone test account and then
confirmed the app was closed. Verified its current owner on USB and database,
staged37 app-save files (2,417,210bytes) into the same app's tmp directory,
and removed only that test owner's database rows. The transaction compares
all other owners'28 account-table snapshots and rolls back on differences;
afterward all27 child tables and the player row were verified absent.
Android accounts/formations were unchanged. All three resource caches remain
in place. Keychain owner removal and cached preferences clearing occur at
Test44's first launch; no install or physical fresh-tutorial test yet.
Use the Test44 IPA in Downloads, over the existing app with the same signer;
do not launch an older build against the staged reset.

## Test44 physical rejection: tutorial restoration is NOT complete

The user reports no original name entry/opening battles/equipment Scout.
Fresh USB read confirms build60949, original_intro_routes0,
original_intro_preference_reads0, name_replies0, tutorial_failures1.
The title-route observation occurred before registration: enrollment_matches
and pending_original_intro were false. Native InitializeScene had already
executed phases1/3/5/8/10/14/26/28/29. Test44's new listener never activated.
Do not describe its pre-profile change as physically fixed or release another
IPA merely because build/tests pass.

Source now admits a directly observed original InitializeScene in phases1..10
only when the bootstrap's matching original-flow enrollment is OBSERVED or
CREDENTIAL_WRITTEN, no public owner/owner binding exists, and native profile
is empty. This is UI permission only. Once bound, the normal owner/enrollment
guard applies. Native profile, grants, name and Photon checks are unchanged.
Added10 positive/negative pre-registration guard assertions to the macOS test;
they have not yet been compiled in this investigation. Runtime retains last
failed tutorial mutation separately so later successful starts cannot hide it.

The actual draw consumer434230 successfully executes type5 with original
equipment constructor/stat refresh and pinned IPA masters; it appends one
weapon and preserves existing gear/characters in synthetic memory. The
fixture's catalogue ID/master selection are synthetic, not recovered server
rules.262d20 is the equipment tutorial's REQUEST producer, tail-calling
GameApi40f978(type5); it is not a synchronous catalogue selector. Free type5
catalogue/claim/recovery remains unimplemented. No new IPA or reset this turn.
See ios-original-tutorial-acceptance.json for the explicit incomplete status.

## Combined tutorial repair: source and live API verification, 2026-11-03

Do not treat this as a physically verified tutorial release. Test44/build60949
is still the last installed candidate; no new IPA or account reset was made.

52129f4 integrates the separate tutorial15/type5/id555105 free equipment Scout.
Only the active original guide15 gets this zero-cost row. The ordinary weapon
catalogue/type1/id555101 and character tutorial/type4/id4005 remain distinct.
The previously authorized archived reconstructed weapon pool is used; the
original tutorial equipment pool has not been recovered. No official-pool
claim is made. Native journal/receipt/witness recovery uses the saved result
and original synchronous draw event without a second grant consumer call.

Apple run41629915370 succeeded in3m37s on committed52129f4, including the
pre-registration admission correction and65 FreshOwnedProfile assertions,
free equipment catalogue and journal recovery cases. All11 equipment contract
tests passed, including concurrent retries, ACK then replay, duplicate claim
rejection, zero-wallet free claim while paid draws are disabled, and rollback.
The actual compiled bridge passed132 graft reader/132 trampoline cases at66
sites. These tests do not constitute physical UI or battle completion.

The deployed saomd-weapon-scout version2 retains existing authorization and
verify_jwt settings; no schema/RLS/other-function edits. An isolated temporary
backend account verified live catalogue eligibility, zero-wallet free delivery,
identical retry, acknowledgement, post-ACK replay, and second-claim rejection.
It had exactly one weapon and wallet0. That temporary account and children
were removed with exact identity/name/hash guards; its credential then returned
401. The local test credential file was erased. No user accounts were edited.

15bc88b registers touch_guide with the original LEGACY loaderabfd20. The pinned
SSBP decompresses to17,732bytes, SSPB version2. The modern loaderabf71c uses a
different cell format and must not be substituted. Original native registration,
animation-cache lookup for"tap", player+4a8 binding and duplicate reuse now pass
on the pinned original IPA asset in emulation. File/CCZ IO and Cocos Ref/player
reset services are explicit host boundaries; no GL rendering is verified. The
runtime prepares it during admitted InitializeScene updates and before profile
UI delivery, with diagnostics under external_assets.touch_guide. InitializeScene
phase28 destroys the resource manager; later updates look it up again instead
of trusting a stale cached pointer. No progress/quest/formation flags are set.
Read-only USB access independently confirmed the actual phone's2442-byte SSBP
and8908-byte atlas match their pinned SHA256 values.

CORRECTION to earlier notes: return721b1c is NOT a tutorial-data branch. Its
normal branch selects GenericManager vtable+b0 ->4eaba4 -> ObjC selector
restoreWithSuccessBlock:failedBlock:. Native regression now executes both
phase14 branches: offline proceeds to26 without StoreKit; online invokes
purchase restore and waits at15. e8c844a removes this site from the tutorial
override and its160-case guard test. Only tutorial-clear return4fdaf0 is
admitted. No purchase/restore was initiated on the phone by this investigation.

USB House Arrest/file access works. The DVT screen-control service returns
InvalidServiceError. Accessibility service availability alone does not prove
or provide control of the game's Cocos screens. Name entry acceptance,
opening battle/story completion, chapter-guide touch advancement, actual
free-Scout result presentation and restart at every handoff remain physical
acceptance requirements. Never mark these complete merely from compilation.
The same misidentified721b1c override also existed in PhotonRuntime; b9b2bcb
removes that duplicate. A source-wide search now leaves this address only in
negative regression cases and explanatory comments, not an activation branch.

Final combined Apple run41635225963 succeeded (job125914619529,3m55s) on
b9b2bcbf2c1c135cf5f9586398979b4d900f58c7. Retained bridge12372464bytes,
SHA256c6aeb1bf05d8e3217a117c9dc0fbc5879360717dfc6dd50149ab3da59993a541.
Its downloaded source manifest exactly matches the exported r4 archive.
65 FreshOwnedProfile assertions,160 startup routing guards and the weapon
receipt journal recovery checks passed, along with the existing host suite.
The actual compiled reader/trampoline regression passed132cases each at66sites.
The touch-guide regression now also executes the original EffectCache constructor
rather than substituting it; actual rendering remains outside this test.
No IPA was packaged/installed and the physical walkthrough remains unverified.
See ios-full-tutorial-integration-validation.json and the acceptance checklist.

## Test45 package and user-requested fresh iPhone reset

After the combined source verification, the user explicitly requested an IPA
and resetting the iPhone test account to try name entry. They confirmed the
app was closed. The connected phone's current owner/fingerprint was verified
against the database (not the old Test44-reset identity). Test45/build60950
reuses Test44's verified normalized executable, manifests and unchanged158-entry
thin archive; only Info.plist and the compiled bridge change. It includes an
exact-owner/fingerprint one-time reset marker. No generic reset or account
identifier override. SHA25604c664802e87eb6ee262ef737d7d1f51c42faaedb8f91e12829d213ca306f701,
16,576,185bytes. Local Downloads copy and every ZIP entry were verified.

The inactive phone's37 save files (1,951,965bytes) were moved inside the same
app container's tmp reset directory after a stable inventory check. All three
downloaded resource caches remain in place. The exact verified database player
and its child rows were deleted in a transaction that compared other owners'
28 account-table hashes and asserted no remaining target rows. Independent
checks confirm account/identity/characters/party slots/beginner/equipment claim
rows absent; four other registered players remain. Their data/formation hashes
are unchanged. Keychain identity and cached app preferences clear at Test45's
first launch, using the existing exact-owner reset bootstrap. Keep the app
closed until Test45 is installed with the same iloader signer. No physical
name-entry/opening-battle test has been performed or claimed.


## Test45 physical crash: name layout requested before resource preparation

The connected Test45/build60950 report QAGL-2026-11-03-204101.ips records
SIGSEGV/null dereference at original200598, called through InputNameUI200524
and InputNameLayerd87c8. The original180001 ui_file record resolves to
ui/name_input/name_input_s.csb. The offline IPA contains no name_input assets.
All three recovered CSB/plist/PNG files are physically cached on this phone
and match their pins, but external_resources.startup_ui is not-requested:
its owner-bound map was previously prepared only during profile import,
which the original Init flow has not yet reached. Phase12/13 was reached,
touch_guide registered successfully; this is not the prior touch-guide crash.

StartupRuntime now wraps the original721558 update. At phase12 only, for
an exact independently enrolled/account-bound owner with an empty native
profile, it pauses the original update until the existing verified startup
resource producer has installed its map. That producer verifies/reuses cache
or downloads the exact missing pinned subset. It captures identity/API evidence,
never a scene pointer, and retries failures after five seconds. It does not
write phase bytes, completion flags, inventory, formations or backend data.
Other phases/owners/profiles pass through to the original update unchanged.
The profile-import resource check remains as a separate revalidation barrier.
Diagnostics expose name resource wait/failure/pending state.

Physical name submission and subsequent tutorial stages remain unverified.
This correction addresses the captured layout-null crash; do not claim a
complete tutorial walkthrough from CI or native routing tests. The replacement
IPA must omit Test45's one-time reset marker and preserve the newly registered
phone account and all downloaded caches. No account reset was performed here.

The next pre-profile name handoff was also audited before packaging. The
original427d48 has explicit null checks at427d88 and427d9c and can dispatch
success with null UserInfo. The bridge had unnecessarily rejected that original
case, which would leave a fresh name submission pending. CapturedName now
permits it only for this exact original-flow account-bound owner and a verified
empty native profile, requires an empty comment, saves/verifies the backend name
first, and invokes the unmodified original callback. It creates no provisional
UserInfo/formation. Existing-user name/comment readback checks remain unchanged.
The native regression executes all four success/failure x UserInfo-present/absent
cases, confirming null-data dispatch without modifying API/profile memory.
See ios-name-callback-native-regression.json. This is not a physical UI test.

The layout regression separately reproduces200598 with a null layout and
continues to its first original use with a provided layout. Cocos base/director
and layout production are explicitly modeled boundaries; see
ios-name-layout-native-regression.json (filename uses lowercase ios).


Test46/build60951 packages both fixes from498f493. Apple run41640140746,
job125931294351 passed; the bridge SHA256 is dcb2ae6521309a18674b9ae77a835099709ad285b60f9c59fdae265c1b46ae8c.
101 fresh-profile,58 startup-resource and160 routing checks passed. Actual
compiled graft reader/trampoline validation passed132 cases each at66 sites.
The same158-entry small IPA was checked byte-for-byte: only Info.plist and
bridge changed; executable/manifests/resources are unchanged. Test45's reset
marker was REMOVED. The new phone enrollment/save/cache is preserved, with no
phone writes or database mutations during this repair. IPA16,577,120bytes,
SHA256fbb170d286f661fabe533bc76695a954d55791241e4a9d4e4b9481be4ba99f92.
A verified copy is in the user's Downloads folder. Physical name rendering,
submission and opening-battle walkthrough still require device acceptance.


## Test46 physical name confirmation: deploy missing authenticated endpoint

NameEntry now physically renders. Its Confirm request reached the bridge and
persisted a local intent, but the live saomd-api version36 had never deployed
POST /v1/profile/name or profile_name_contract.mjs. Supabase logs confirm404;
the database display name remained unchanged. The Test46 native bridge was
already calling the intended route; no IPA change/reset was necessary.

Deployed version37 adds ONLY that authenticated name endpoint and its validator
to a fetched version36 baseline. All existing files/other routes are preserved
byte-for-byte, not overwritten with unrelated undeployed local API work.
Existing custom bearer authentication/verify_jwtfalse is unchanged. The route
locks the authenticated player's row and changes display_name only, with a
retry/conflict expected-name guard. No schema, permission, account or party
reset. Three request/Unicode/idempotency/conflict contract tests pass.

The user retried Confirm on the SAME Test46 and reported it advances. A direct
read-only database query confirms the requested name; the phone ledger has
verified_name matching its intent, name_replies1 and pending0. Deployed source
was re-read and exactly matches the planned nine-file input. Do not infer the
remaining full opening tutorial/battles were physically verified from this.
See ios-name-confirm-server-validation.json. Raw identity/name/device logs are
kept in local outputs only, not committed or exported to the build host.
