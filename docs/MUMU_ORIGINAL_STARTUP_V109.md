# MuMu startup integration checkpoint — 24 October 2026

SAOMD is installed on MuMu 12 at `127.0.0.1:16384`, with all seven splits,
including the three asset packs. **Original onboarding is not complete.**
The experimental build rendered the original Name Entry layer, then displayed
the original asset initialization error `P100057:{0}`. Name submission,
download-screen operation and a tutorial playthrough are unverified.

MuMu has been returned to the stable V95 base / V97 ARM split, with application
data preserved. Both installed files were hashed on the device and match the
pinned source files. Android owner user 0 is selected and SAOMD is closed.
The isolated test profile is Android user 10; its data is retained for resuming
the investigation. Do not delete either user's data or copy BlueStacks accounts.

## Account preservation

No APK installation or data write was made to BlueStacks 5555 or 5595.
5595's formation-2 file still has SHA-256
`56835c90767cc23561d8d5276a1212576ae7c729aa09d0728c27567a93aa5cad`.
5555 still has no selected-party override. No existing database profile,
formation, ownership, currency or reward state was edited.

An initially rejected partial-install command was followed by a launch command.
That briefly launched the stable baseline and created MuMu owner user 0's new
account before the observer was installed. This was reported to the user. That
account was preserved; fresh-start testing moved to separate Android user 10.
The latter was initially blocked by the server's three-account registration cap.
The cap was temporarily raised to four, the saved credential registered once,
and the cap was restored to three. Both new MuMu accounts remain intact.
There was no backend code deployment, schema change or guessed reward grant.

## Native handoff and live findings

The persistent enrollment guard passed 13 Android instrumentation checks on
MuMu, including the current adapter in user 10. The probe has a separate package,
no network permission and no game/native libraries. Its test account access
flag is false. The earlier BlueStacks probe disconnect is not diagnosed by this.

Live logs verified existing-account bypass on MuMu owner user 0 and persisted
`CREDENTIAL_WRITTEN` → authenticated `ACCOUNT_BOUND` on user 10. Restarting the
test reuses the credential and bound ledger; `created=false` is accepted only
for an already-bound matching enrollment. The lost-first-acknowledgment case
remains deliberately rejected.

The native gate is compiled into the existing frame bridge. Recompiling the
unmodified bridge first reproduced its exact working SHA-256. Game-engine and
Gadget ELF payloads are unchanged on disk. Three checked ARM64 callsites are
redirected at runtime, using native thunks rather than JavaScript game-thread
callbacks:

| Callsite | Original operation | Candidate behavior |
| --- | --- | --- |
| `0xfc553c` | tutorial-clear offline shortcut | consult authenticated fresh-profile gate |
| `0x10532c4` | manifest-loader offline shortcut | allow original manifest loader for that profile |
| `0xe8e280` | original name factory after reset | reapply private resource search path, call original factory |

The default is the existing offline behavior. Eligibility alone cannot activate
the gate without its resource-root handoff and configured native file functions.
Existing accounts never receive the private search path. No native player ID,
party, formation or quest progress is rewritten. A single delayed diagnostic
reads only the public content-version selector; it does not decide readiness.

The first live attempt faulted in `0x1054df4`: a missing manifest Data buffer was
read after the offline loader shortcut skipped initialization. Restoring the
scoped loader produced the game's controlled missing-file error `P100007:13`.
Supplying reference metadata moved startup to the name constructor. It then
faulted at `0x13bd950` because its UI node was null. Reapplying the resource path
at the original post-reset factory allowed the original Name Entry layer to
render. This does not prove submission or tutorial completion.

The remaining `P100057` originates from the asset-check failure branch at
`0x1053aa0`, not the name-input length validator. The observed client content
selector is `3.0.2`. The recovered reference metadata contains keys `1/40`
through `2/6`, with no `3/0` entry. This compatibility mismatch needs resolution;
it is not proof that every other initialization requirement is satisfied.
Do not fabricate a success callback or copy an arbitrary version row.

## Resource provenance and limits

Thirteen declared name/download UI dependencies are verified against the
supplied 2.4.0 APK's manifests. Raw and losslessly decoded copies were staged
only under user 10's private download directory. Source and decoded hashes are
recorded separately. The Name Entry root is a Cocos `Node`, CSB version
`2.1.0.0`; UI-file ID 180001 maps to its original layout path.

Additional files were retrieved from the pinned public snapshot
[`Kitsunejasutin/SAOMD_assets@c89a3fc`](https://github.com/Kitsunejasutin/SAOMD_assets/tree/c89a3fcf0bc4669e44148665f101b0b96d3448ff):

- `manifest_master.bin`: 2,368 bytes, ten decoded entries. It is outside the
  original APK's ordinary asset manifest and was a previously untracked startup
  dependency. Its original-2.4.0 identity is unverified; the snapshot's version
  manifest says `2.6.228`. Only user 10 received this diagnostic metadata.
- `data/adventure_story_content.bin`: 26,210,368 bytes.
- `data/adventure_quest_story.bin`: 395,528 bytes.

All three public files passed Git-blob identity checks. These are reference
resources, not additional exact 2.4.0 recoveries. The original expected story
tables have different identities and sizes. The startup dispatch identifiers
300100101/300100102 were absent from the checked public story/quest IDs; their
full mapping is still unverified. Empty recovered story placeholders do not
restore intro dialogue.

Exact recovery counts remain 26,042 main recovered / 17,241 bundled /
1,102 missing, and preload 1 recovered / 144 bundled / 17 missing.
Original API name persistence, native downloader routing, release metadata
compatibility, complete tutorial resources and original completion persistence
are still required. None is certified by rendering the name layer.

## Validation and continuation

27 Python regressions, eight JavaScript regressions, 28 Java ledger assertions,
the compiled ARM64 gate/factory boundary checks and 13 Android guard checks pass.
The builders verify pinned input hashes, restricted DEX classes and APK payload
differences. Gate tests include unavailable roots/configuration, revoked or
malformed eligibility and forwarding the original name factory.

Candidate artifacts are local in `outputs/mumu-first-login-v106` (base) and
`outputs/mumu-first-login-v109` (ARM). They are experimental, not installed now
and not ready for existing-account deployment. Resource inputs are in
`outputs/tutorial-reference-v104` and `outputs/original-startup-ui-v101`.
Start the next investigation in user 10 only, using the recorded candidate
hashes and inherited PackageInstaller sessions. Do not clear storage or alter
formations. The current cap still blocks further new registration until a
validated rollout deliberately changes it.

[Machine-readable evidence](../analysis/saomd240/mumu-startup-v109.json)
