# Scheduled iOS content, 1 November 2026 SGT

The requested release contains the original main story, required permanent Extra
Quests and the original new-player sequence. Historical event stories, seasonal
quests, ranking quests, timed exchanges and Scout banners are available only
during their configured Supabase windows. An archived asset is not an event
activation, quest unlock, clear or reward receipt.

The full 41,905-file inventory is an archive for dependency recovery, not the
default download. Shared models, maps, textures, UI and master data must be
assigned to verified packs before removing event-specific cache files. Resource
ownership and dependency boundaries cannot be inferred from filename alone.

## Implemented in this change

- Private `ios_content_packs` and `ios_content_pack_files` tables, with RLS and no
  direct anonymous or authenticated table access. No account tables are changed.
- `saomd-ios-content-plan` selects compatible published revisions, uses database
  time, applies start-inclusive/end-exclusive windows, and rejects missing or
  unverified dependencies and dependency cycles. Permanent core/tutorial/main/
  required Extra packs are separate from dated event/Scout/ranking/exchange packs.
- Shared identical files are deduplicated. Conflicting active hashes are a
  release error. Matching verified cache files do not require a transfer.
- Seven tests cover SGT/UTC boundary equivalence, expiry, missing/cyclic/shared
  dependencies, build compatibility, incremental downloads and path validation.

The live endpoint returned HTTP 200 with zero packs/files and `release_ready:
false`. No content packs have been published. Gateway JWT verification remains
enabled. This is resource-selection infrastructure, not an active native
downloader, event-menu integration or a new IPA.

## Deployment incident and recovery

The initial deployment accidentally reused the existing `saomd-content` name,
replacing the Android content handler with the new planner (version11). This was
an error. The planner was moved to the distinct `saomd-ios-content-plan` endpoint.

The existing public Android `/manifest` and `/asset?path=...` contract was
reimplemented from the checked-in P4.26 client and existing content tables and
deployed as version12. This is a compatibility repair, not a byte-identical
rollback to the unavailable previous handler source. The original client makes
these requests without a player bearer; the public read-only behavior was
restored. All twelve current PNG files (2,131,036 bytes) were downloaded in
memory and verified against the returned sizes, SHA-256 values and PNG headers.
No phone cache, account, formation, wallet, progression or existing content row
was modified by this repair. Only known client download routes are verified.

## Required before a phone update

1. Recover exact base/tutorial/main/Extra and event resource dependencies; publish
   immutable versioned manifests and their verified resource bytes. Configure
   event dates from the chosen Supabase schedule, without fabricating old dates.
2. Connect the original DownloadLayer lifecycle and progress callbacks to the
   selective download queue. Its existing helper has no live runtime caller.
   Show actual file/byte progress and tips; verify/install atomically, resume
   failures, skip cached files and refresh dated manifests on Link Start and
   relevant feature entry. Never fabricate a completed native download event.
3. Restore fresh-account name entry, opening training/story, free beginner Scout,
   Party guide and saved continuation through original callbacks. Name saving
   and tutorial helper code exist, but the complete fresh flow is not connected.
   Returning accounts must retain their saved tutorial/quest state and formation.
4. Filter native event/story/ranking/exchange menus from the same schedule;
   possession of cached expired assets must not make those events available.
5. Connect verified per-run reward grants to result chests and inventory receipts,
   then display only actually granted loot. Preserve idempotency on retries.
   Original random-drop roll semantics and some key rules remain unverified.
6. Finish player-rank receipt/native refresh wiring using the separately
   authorized approximate rank policy. Character EXP sharing is still subject
   to the user's verified-only rule.

No claim is made here that ranking, exchange, random drops, result chests or the
full original startup sequence are restored. No obsolete resources are deleted
until a complete dependency/retention manifest is validated.

## Fresh startup callback integration (2026-11-01)

Source c9e4929 connects four original DummyDriver dispatch sites: tutorial-all
`1d6cf8`, tutorial-progress `1df264`, tutorial-start `1df4a8`, and tutorial-clear
`1df4c8`. The signed hook list and Windows preparation now contain60 sites.
Only enrollments created from an independently empty namespace by this revision
carry `original_flow_revision:1`. Older ledgers are read without migration or
rewrite, and their tutorial calls retain the previous native path.

The original GameApi request producers were executed in the ARM64 fixture
(`ios-tutorial-request-native-regression.json`). Start sends type+version and
captures the same values in its callback; clear sends type+step and must use the
version already saved by that guide's start. The bridge saves before its native
acknowledgement and reloads the saved rows instead of rebuilding progress from
DummyDriver's local flags. Late lower-step writes are rejected. This does not
yet intercept the separate stepTutorial dispatcher or finish the complete
startup state machine.

First native profile import now waits for the exact13 pinned startup UI files.
The existing FileUtils listener composes the verified startup map with the Scout
art/archive maps, avoiding a conflicting second listener. The map's owner and
enrollment check survives adoption of the first native profile. Resource-owner
checks now run on main, while file verification and network replies stay on the
resource queue; the former implementation called native guards from the worker
and rejected valid fresh imports. All13 hosted objects were downloaded into
memory and matched their pinned sizes/hashes on this date.

This is startup UI preparation, not the original visible download-screen
integration or a complete downloadable release. No native asset-finished event
is synthesized. The full original download lifecycle, selective base/tutorial
resource dependencies, original startup scene advancement, and one-time beginner
Scout delivery remain to be connected and tested with an isolated iOS player.
The current installed Test32, phone saves, accounts, selected formation, wallet,
and inventory were not modified by this work. Rank/EXP/enhancement/Col work has
not started in this batch.

Validation: macOS hosted run
[41299112024](https://github.com/hihi9999yty-oss/saomd-ios-build/actions/runs/41299112024)
compiled the ARM64 bridge and passed the existing suites, including53 startup
ledger assertions and58 startup-resource assertions. The additional ledger cases
cover late steps, restart preservation, old-enrollment byte preservation, and
rejecting an invalid flow revision; the resource cases assert that native owner
guards execute on main. Local verification of the compiled bridge against all60
prepared signed sites passed. These are synthetic/compiled-code checks, not a
physical fresh-player test. No new IPA was installed or offered as a complete
startup restoration.

## Original download layer lifecycle (next integration batch)

Recovered and executed original DownloadLayer::onEnter `8644c` and onExit
`86c20` through its original vtable `10b4f30`. The original DownloadModule
callback copy/swap/destruction runs in the ARM64 fixture; the registered
callback targets `86538` and is empty after exit, including a repeated cycle.
Evidence: `ios-download-lifecycle-native-regression.json`.

The shared asset runtime now observes those two lifecycle sites. Fresh-enrollment
UI transfers bind only to that exact registered layer/callback and call the
original UI visibility/progress setters using actual downloaded bytes and file
counts. Exit invalidates the scene token before native cleanup. Enrollment
which binds after onEnter can adopt the still-registered callback. A completed
transfer is not replayed on a later layer; cached zero-file transfers do not
manufacture100 percent updates. Per-transfer generations also reject progress
from a previous startup attempt. Older accounts do not acquire the fresh-flow
owner marker or drive the new progress path. The signed-hook list now has62
sites. Local DownloadScreenProgress tests pass51 assertions.

This connects progress only when the original DownloadLayer is actually present.
It does not force a DownloadLayer onto another scene, declare the13-file subset
a full release, or synthesize native completion events. Publishing selective
base/tutorial packs, entering the original full download sequence, and beginner
Scout character delivery still remain before a fresh-player IPA test. No phone,
account, formation, wallet or inventory was written by this batch.

macOS validation run
[41302064247](https://github.com/hihi9999yty-oss/saomd-ios-build/actions/runs/41302064247)
passed all build/test steps for source6e45f81. Its compiled ARM64 bridge passed
124 reader-layout cases and124 trampoline cases against the62 prepared sites.
The macOS download-screen report also confirms51 progress/lifetime assertions.
The new bridge is staged locally; no new IPA was installed, no account was
created, and no native beginner Scout claim was attempted. These checks do not
replace a physical isolated-new-player test of the remaining startup sequence.

## Test33 package requested by owner

Packaged the compiled source6e45f81 bridge from run41302064247 into
`SAOMD-iOS-Test33-DownloadCallbacks-unsigned.ipa` (15,780,788 bytes, build60935,
SHA256 `3567273d94a0f39863b157f4bdbdc0af5410bd0fed888638d9a479a7083ec939`).
The package and its receipt are copied to the owner's Downloads folder. ZIP
checks, compiled bridge hash,553-entry Scout art manifest,62 prepared hooks and
the same bundle identifier as Test32 were verified. The IPA reuses the previously
installed resource cache. No phone data or account state was accessed or changed.

Install as an update using the same iloader identity and retain app data. Existing
accounts do not re-enter the new-player tutorial. Test ordinary Town/Quest/Scout
return and Party access first. The complete first-start download sequence and
free beginner Scout remain unfinished; this is not a claim of full restoration.

## Beginner Scout native delivery preparation

Added a distinct conversion for the existing authenticated one-time tutorial
receipt (`reconstructed-free-tutorial-scout`, `approximate-seven-v1`). It accepts
only the archived reconstruction's seven master IDs and a zero-cost receipt,
validates the existing starter's backend/native IDs and level, and requires the
party, favorite and formation revision to remain unchanged. The original result
contains one level-one five-star character and the refreshed real wallet. A
receipt already applied to a two-character before-state cannot be granted again.

A separate native capture entry requires original type4, banner4005 and one
draw. Paid captures retain their type2 contract. Both use the existing full
character hydration and readback preservation path, including starter equipment
and native-only character state. These are receipt-only adapters: no HTTP is
submitted, no guide is auto-cleared, and no live draw route activates them yet.
The durable claim/restart coordinator and original beginner catalogue still
need integration before a physical free-draw test.

Test33 has meanwhile been reported crash-free on the existing account. That
checks existing-account compatibility, not the unfinished fresh startup flow.
A second Apple device cannot use the thin update alone; it needs a matching
first-install resource package/cache until the full downloader is integrated.

## First-install resolver and exact download-tip dependencies

Source848fbdd separates installation of the shared pinned UI resolver from the
completed41,905-file archive-cache receipt. Previously, a fresh device with no
archive receipt could not install the resolver required for its independently
downloaded NameEntry and DownloadLayer files. The existing archive validator
still refuses incomplete/corrupt caches, and Scout's full archive preflight is
unchanged. Diagnostics distinguish `pinned-ui-only` from
`archive-and-pinned-ui`. This does not turn the UI subset into a complete release.

macOS run41307604269 compiled the ARM64 bridge and passed the suites, including
68 Scout receipt assertions and58 startup-resource assertions. The previous
failed build was a duplicate local variable in the new Scout test; it was fixed
without altering account/native delivery behavior. The original type4 consumer
fixture also passed with the companion and wallet preserved; full domain
hydration remains modeled in that fixture. No physical fresh-player claim was
attempted.

An additional read-only audit decodes the original CSB/plist/font references.
It resolves22 atlas-frame references to their actual textures instead of
incorrectly requesting22 loose PNGs. The static Download/NameEntry/tips UI
closure contains17 files totaling2,257,461 compressed bytes, with no unresolved
static references. Four tips resources (4,653 bytes) were absent from the earlier
13-file subset. These original IPA bytes are now published under their hashes
in the existing startup bucket, read back over HTTPS, and included in the native
startup pins. The six synthetic dependency-audit tests cover atlas frames,
missing textures/font pages, ambiguous frames and path traversal. Reports:
`ios-startup-static-dependency-audit.json` and
`ios-startup-tips-host-verification.json`.

These17 files cover static UI dependencies only. Dynamic character tip cards,
selective game/tutorial packs, original scene advancement and the durable
beginner Scout claim coordinator remain unfinished. Existing phone saves,
accounts, formations, wallet and inventory were not accessed or changed.

Final macOS validation for the17-file pins: sourcea6d66e6, run
[41308326741](https://github.com/hihi9999yty-oss/saomd-ios-build/actions/runs/41308326741),
all steps passed. The downloaded ARM64 bridge hash matches its build receipt;
124 original reader-layout and124 trampoline cases passed against the62 prepared
sites. Scout receipt and startup-resource reports again pass68 and58 assertions.
All17 hosted files were downloaded and matched against both the original audit
and native pins (`ios-startup-static-host-verification.json`). No new IPA was
installed or offered as a complete new-player flow.

Also recovered the original Android2.4.0 beginner five-star poster4005. Both its
compressed archive hash and decoded PNG hash match the prior original-manifest
audit. The PNG is staged locally and published/read back from the same startup
host under its decoded content hash. This is original archived Android artwork;
equivalence to a missing original iOS poster is not independently established.
It is not yet activated in the native tutorial catalogue or included among the17
startup UI pins. Recovery evidence is in `ios-tutorial-scout-art-recovery.json`.

## Dedicated beginner Scout transaction recovery

Added `SAOTutorialScoutCoordinator`, with separate tutorial transaction and native
application files. The existing paid-Scout initializers, file names and positive
cost contract are retained. The tutorial initializer uses banner4005/type4's
zero-cost seven-character reconstruction and rejects any other pool or receipt.
It requires the same independently fresh enrollment, original registration and
current native/account owner. Older accounts cannot enter this coordinator.

The request journal saves the original complete starter profile, stable native
mapping, actual native wallet/items/roster witness and formation digest before
the one-time claim request. The authenticated receipt and transport cleanup key
are saved before reading the refreshed owned profile. The native application
intent is built from that original witness, including when startup has already
restored the expected after-state following an interruption. Exact after-state
can be confirmed without another result callback; partial state is rejected.

The coordinator requires a successful complete native checkpoint and a second
readback before recording DELIVERED. Cleanup failure after delivery never posts
another claim or replays the native character consumer. The saved DELIVERED
record also prevents creating another tutorial transaction. Normal live results
and recovered results have different `ui_resume_required` values; a live result
must not be replayed merely to advance the guide. No tutorial-clear or quest-clear
flag is fabricated by this coordinator.

The new code is linked into the bridge but has no active menu/guide call site
yet. It must be connected to the original retained type4 callback, resource
preflight, durable native checkpoint and verified UI-only recovery continuation.
The original tutorial catalogue, scene advancement and selective release plan
also remain unfinished. No actual claim, account creation, phone installation,
wallet change or formation write was performed in this batch.

Validation: macOS run
[41311420599](https://github.com/hihi9999yty-oss/saomd-ios-build/actions/runs/41311420599)
passed for source3b4b100. The beginner suite passes229 assertions across normal
delivery, lost claim/profile replies, callback interruption, checkpoint failure,
cleanup failure, partial native state, duplicate replies, existing-account denial
and invalid cost. These use synthetic transport and temporary files only. The
existing native Scout recovery suite still passes60 assertions. The compiled
bridge hash matches its build receipt and passes124 reader-layout plus124
trampoline cases against all62 prepared sites. Machine-readable evidence:
`ios-tutorial-scout-recovery-validation.json`. The compiled bridge is staged
locally; this is not a physical original-guide or live-claim acceptance test.

## Original beginner Scout screen wiring

Source ff39da8 connects the original retained type4/id4005 draw callback to the
durable tutorial coordinator. The menu receives the startup ledger from its
verified owned-profile activation. Only an independently registered fresh owner
in ACCOUNT_BOUND receives the reconstructed zero-cost tutorial catalogue entry;
existing accounts retain their normal character/weapon catalogue and locks.
The exact original list parser consumes the new entry. No tutorial clear,
quest clear, formation selection or starter-level reset is invented here.

The original first-time result consumer hydrates the character and emits its
normal result event. If a durable DELIVERED claim is retried, recovery checks the
current roster, wallet and formation against the saved after-state, parses a
borrowed original result and emits only drawLotteryEventName synchronously.
It does not invoke the ownership/grant consumer again. The actual ARM64
dispatcher at4026a4 was executed offline with modeled Director/event sink and
string copy; the payload ABI matched and its synthetic heap was unchanged.
This is not proof of physical-device animation or subsequent guide playback.

The pinned startup set now contains18 files, adding the recovered Android240
beginner poster at the iOS formatter's verified logical filename. The same
hash-verified file map is rebuilt from cache when a fresh guide reopens Scout
after restarting. Poster artwork and the seven-character equal-odds pool remain
documented archive-based reconstructions, not a verified official iOS pool.

No live claim, new account, device install, database edit or saved-formation
change was made for this wiring batch. Full selective release downloading and
end-to-end fresh-device scene progression remain separate unfinished work. The
draw preflight still requires the verified existing game resource cache; this
change does not pretend18 UI files are a complete playable release.

Validation: final macOS run41322837559 passed for source ff39da8. It passes78
Scout result/catalogue assertions,229 beginner recovery assertions and60 existing
native recovery assertions. The downloaded bridge matches its build receipt
and passes124 compiled reader plus124 trampoline cases at the62 prepared
sites. Evidence is in `ios-tutorial-scout-screen-validation.json` and
`ios-tutorial-result-event-native-regression.json`. No replacement IPA was
installed during this batch.
# Publishing event and ranking banners

Stage the verified pack revision and its file manifest as a draft. Run
`python tools/publish_ios_event.py PACK_ID REVISION ORIGINAL_IPA` with the
same database connection used for publishing Scout content. Add `--dry-run`
to verify the publish and roll back the writes.

The command resolves the original banner from the event master, verifies the
IPA bytes against the staged manifest, and publishes the artwork and pack
in one transaction. The public Events feed picks up the artwork automatically.
The database rejects new public event and ranking revisions whose original
banner is missing. Supply the original master and matching file for events
with incomplete archived records.
