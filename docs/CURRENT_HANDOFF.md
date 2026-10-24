# Current restoration handoff â€” 19 October 2026

**24 October V143 Scout follow-up:** The user verified Scout now displays its actual zero balance. The original wallet setter and scoped authenticated-wallet gate replace the offline 1,000 display; draw permission remains separate. The isolated account's missing Scout rollout row was enabled without a charge/grant. V143 is installed on MuMu user 10 and passed startup. Normal/daily Mission record construction and response callbacks are now verified against the original engine, but lists and reward claims remain unfinished. Account and formation preserved. [Evidence and next integration boundary](SCOUT_WALLET_AND_MISSION_BOUNDARY_V143.md).

**24 October V140 story progression:** The candidate now evaluates 822 objectives across 274 story battle/difficulty rows. Live Quest 2-1 Normal saved three trophies, committed its database clear, opened Story 2-2 and unlocked Mission. Mission lists are still empty; reward delivery and user-reported Scout failure remain active work. One Gadget crash was captured; stability is not certified. MuMu user 10 only; account and formation preserved. [Evidence and limits](QUEST_PROGRESSION_REPAIR_V127.md).

**24 October V125 isolated tutorial update:** V124 did not resolve the live loop. A separate Town profile refresh applies an empty tutorial snapshot and clears local completion state. V125 ignores only that empty snapshot for the authenticated fresh test profile; nonempty responses and existing profiles retain the original consumer. Compiled gate checks and eight Scout tests pass; MuMu user 10 passed the live return-to-Town and restart persistence tests for introduction/Scout/Party guides. Quest progression remains unfinished. The second-Scout Gadget crash remains unresolved. BlueStacks accounts/formations are untouched. [Evidence and limits](FREE_TUTORIAL_SCOUT_V121.md).

**24 October isolated startup update (V116):** MuMu user 10 now reaches original Name Entry, Asuna training and intro story; lab `3/0` metadata and private manifest fallback removed the earlier startup blocker. A fresh-only secondary-party-vector fix allowed the story to reach tutorial Scout. Type-4 Scout now forwards to the original handler; the live follow-up confirmed a blank screen because its offline list response is absent. A draw-route safeguard is staged, with the tutorial response/delivery still unfinished. Name/tutorial persistence and full resource download remain unfinished. BlueStacks accounts and formations were left untouched. [Current evidence and limits](ORIGINAL_STARTUP_TUTORIAL_V116.md).

**24 October asset-host update (V110):** Supabase now hosts 13 exact original startup UI resources (2,252,808 bytes), all verified by full/range downloads. Import access is disabled. A fresh-profile-only native URL adapter passed compiled CPU/thunk checks and is staged, not installed. P100057 still has a missing `3/0` release-metadata row before downloader creation; tutorial resources and end-to-end startup remain incomplete. Accounts and formations were not modified. [Evidence and next steps](ORIGINAL_ASSET_HOSTING_V110.md).

**24 October MuMu update:** SAOMD is installed on MuMu `127.0.0.1:16384` with all seven splits. The isolated new-player test rendered the original Name Entry layer, but asset initialization still reports `P100057`; submission, downloading and tutorial completion remain unverified. MuMu was returned to stable V95/V97 with data preserved; user 0 is selected, game closed, test user 10 retained. The Android guard passed 13 checks. BlueStacks installations and formations are unchanged, with 5595's formation-2 hash reverified. [Current evidence and next steps](MUMU_ORIGINAL_STARTUP_V109.md).

**Original first-login audit (23 October):** Original name-entry factory, download UI and tutorial API surface are mapped. Hash checks verified 17,241 full-manifest payloads; 27,144 are absent, including tutorial/reward masters. Audit tooling and [evidence](ORIGINAL_FIRST_LOGIN_AND_DOWNLOAD_AUDIT.md) are saved separately. No new APK or account changes were made.

**Latest (23 October): V95 Java bases/V97 ARM splits are installed on both clients. Native item construction/readback passed per account (2003 ×25 on 5595, ×4 on 5555; five keys at zero), and a V96 completed co-op produced matching results on both clients. Formation 2 remains selected on 5595. Reward fields are still zero; their original decoder offsets are now verified. Only verified original rules are allowed, so new reward/key/progression writes remain disabled. A targeted analytics guard is installed; GLThread/Houdini crashes remain unresolved. See [current evidence and limits](QUEST_RESULT_AND_STABILITY_V97.md).**

## Historical V64 checkpoint

**V64 is installed on 5555 and 5595; co-op avatars are still under test.**
V63 replaced the rejected shared SDK getter hook with two Party-only native
reader redirects. Its connection diagnostic subsequently proved the private
route and a successful room join. The host saw a distinct second actor, but
never assigned slot 2 because its original GameApi Party model was absent.

V64 restores that model through the original parser before advertising the
room. Live readback on 5555/room 12863 confirms model present/status 1.
Both clients passed startup. The later two-client test verified slot 2 assignment; V65 then corrected leader profiles as recorded above.
40 targeted JS checks, 32 native reader cases and four original admission-gate
cases passed, with their documented synthetic/runtime limits.
Read [V64 evidence](QUEST_COOP_HOST_RECORD_V64.md) and
[V63 native-reader evidence](QUEST_COOP_NATIVE_READER_V63.md).

Recreated-GL-thread null/+8 Houdini crashes still occurred in the V63 follow-up;
they are not fixed or explained by the Party model correction. V62 remains
rejected. The V61 rollback remains available. All test updates preserve bases
and app data. No backend deployment, account reset, wallet grant, Scout draw,
Ready/Depart or battle test was performed in this work.

Branch: restore/p44869-original-multiplayer. Main is not merged or deployed.
This handoff supersedes optimistic wording in earlier milestone documents.

## Exact crash evidence

The new V62 hook attaches to shared Photon Object::getData at 0x16ec128.
Its native leaf instructions are MOV x1,x0; LDR x0,[x0,#0x10]; CBZ x0,... .
Both clients report an illegal-instruction exception at 0x16ec130 after the
Town connection gate opens, even though the JavaScript alias callback filters
for Party readers. Filtering callbacks does not make the shared native hook safe
for other callers under BlueStacks/Houdini.

Representative bounded diagnostics (no tokens or private account records):

- 5595, PID 30228, 19:21:52.324: illegal-instruction, pcRva 0x16ec130.
- 5595, PID 6417, 19:22:14.930: same fault after Town connection gate.
- 5555, PID 16535, 19:22:36.374: same fault after Town connection gate.
- 5555, PID 17067, 19:22:54.738: same fault after Town connection gate.

Frames include 0x180997c, 0x180d018, 0x17f4bb0 and 0x17f77e8. Follow-up
exceptions have PCs outside the game. This is strong evidence of a V62 hook /
translation regression, not proof of a new database error. Post-rollback Town
and co-op still require a live runtime check; rollback installation alone is
not a demonstrated cure for every previous crash.

Older GL-thread recreation null/+8 libhoudini crashes remain a separate known
limitation. Growthbeat HTTP worker exceptions are also logged at startup while
some processes continue rendering; do not conflate them with these native faults.

## Confirmed progress before V62

- Original 2.4.0 APK reconstructed and verified: 772,584,084 bytes; SHA-256
  604fd7eef72410fe6d33d891571c19c93d3accb6e43e52645895948b03e743d8.
  It is a reference. The tested derivative remains build555/version 3.0.2.
- User confirmed mutual correct Town avatars and Town Number switching on V42.
  Later diagnostic/lifecycle regressions mean this does not certify every newer
  build as stable.
- Scout opens after the rejected broad Shop hook was rolled back. Native Shop
  and private free-pack claim were tested; one authorized +5 claim updated the
  account from 95 to 100. No further credits or Scout draws are needed for co-op.
- Authenticated quest directory search shows hosted parties. V60 fixed the
  bridge's unconditional host flag: real room 43463 was created by actor 1 and
  joined by actor 2 with error 0. Both screens showed the same number and the
  guest Ready control. Peer avatars were absent. No successful co-op battle,
  readiness synchronization, drops or rewards have been verified.

## V61 diagnosed the missing players

Room 95636, 19:08 on both clients:

- SDK state 15 and game state 5: both native connections were ready.
- Actor 1 and actor 2 both had wire uid 1.
- Authenticated mapped IDs differed: 5555=100000000, 5595=100000001.
- Only party slot 1 was populated; slots 2 and 3 were empty.
- Guest selectedSlot was 95636. The adapter passed Party Number as the original
  join callback's slot preference, rather than a valid/automatic slot choice.

The existing static connection-ID patch is Town-only. Do not rewrite the shared
GameApi account ID or character ownership to solve this. Native account ID 1 is
still needed by local owned objects. Co-op needs explicit wire/local identity
boundaries and valid slot assignment.

V62 attempted outgoing uid/u1..u6 translation, local-actor roster aliasing,
automatic slot preference 0, and incoming slot-read aliasing. The shared getData
hook makes that candidate unusable. Neither distinct co-op wire IDs nor second
slot / correct peer profiles were verified live in V62.

## Installed / local artifacts

Historical rollback checkpoint: both clients used the V61 ARM split; current V64 installation is documented above.
existing V58 bases and account data were retained. Never uninstall or clear data.

Relative to the restoration workspace (parent of work/SAOMD_Online):

- Rollback APK: work/quest-coop-v61/signed/v61-arm64-aligned-debugSigned.apk
  SHA-256 c6c2e6dace39b42961e9754b21e42056ef4be22c0dd283d434151966f06e1f03.
- Rejected V62 APK: work/quest-coop-v62/signed/v62-arm64-aligned-debugSigned.apk
  SHA-256 b9c35491ac1684a346197b4499fad0290aa3bf500a4df2f2e61e24a698b02f9c.
- Compiled V60/V61 bridge: work/native-party-tick/renderer-v60/libsaomd_party_tick.so
  SHA-256 a37c442d480d2d5464ae7fafd0396268ee9284205bf4d2c74caed7304a7c2120.
- Native mapped baseline: work/native-town-id-v34f.so (+ JSON profile).
  SHA-256 482f1e6b243f4b732b76e3bbfdccabfe73f4d8a3b8e6250eb71d818dc09a0a58.
- Raw local capture: outputs/SAOMD-v57-live-5555.log and
  outputs/SAOMD-v61-live-5595.log. Filenames retain earlier versions and contain
  multiple PIDs. Query actual PID/time; do not infer a build from the filename.
  Capture streams can stop after ADB reconnect; read current tagged logcat too.

Use Android SDK platform-tools/adb.exe. Do not switch to BlueStacks HD-Adb.
Large APKs, raw logs, credentials and account snapshots are not uploaded here.

## Validation limits and next work

38 targeted Node checks passed for V62, including mocked interceptor isolation;
those checks did not model Houdini relocation or actual native hooks. The
experimental identity tests remain as fixtures and must not be called runtime
validation. Unicorn confirmed the original host/guest dispatch and automatic
slot scan (second slot, then third slot), with external services stubbed. The
native game and V60 compiled bridge were unchanged in V62.

Next: verify V64 host admission and slot 2 assignment on both clients. The
Party-only native reader replaces the rejected shared getter hook. Keep the
GL-thread recreation fault as a separate unresolved issue.

Then verify distinct raw co-op IDs, local ownership alias, host slot 2 assignment,
correct peer profiles on both screens and repeated joins. Only after that test
Ready/Depart and battle sync. Do not award quest rewards before server-side run
validation and idempotent result handling exist.

Keep working P4.48.69 originals untouched. Do not redeploy the stale repository's
whole saomd-api source: last verified live version is v29. Isolated saomd-coop v2
and saomd-shop v1 were deployed earlier; this checkpoint makes no backend,
database, wallet, inventory, or account-identity changes. Quest directory leases
are metadata, not a substitute for Photon membership or battle validation.

See QUEST_COOP_ROLE_CORRECTION_V60.md, QUEST_COOP_IDENTITY_CORRECTION_V62.md,
QUEST_COOP_DIRECTORY_V58.md and ORIGINAL_ONLINE_RESTORATION_STATUS.md for the
historical details. No full original-online restoration or all-crashes-fixed
claim is made.
