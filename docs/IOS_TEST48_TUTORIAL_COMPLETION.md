# Test48: preserve completed original guides

Some original guide exits write the native tutorial clear preference without
calling the network clear callback. A later Town tutorial refresh previously
replaced that completion with the older ledger record and repeated the guide.

Before refreshing or checkpointing a bound profile, reconcile only guides that
were already started in that same owner's original version1 ledger, whose
original native clear preference is actually a Boolean true. The active native
UID must match the validated owned profile binding. Missing flags, unstarted
guides, duplicate records, other owners and incompatible versions cannot clear
a guide. Scout guides3 and15 retain their separate delivered-receipt and exact
native inventory checks from Test47.

Final steps1..16 match the original build609 table at `edf25c`:
`8,7,2,5,1,1,4,1,4,2,1,5,2,2,1,3`. Types17..19 follow the original
`55544c` default step0. The step is a completion record, not a request to run
or advance an unfinished guide. The runtime contains no account-specific
completion override.

The user separately requested all guides be completed for their current
iPhone test account. That is a local, exact-owner correction of the tutorial
ledger and the tutorial clear flags in its existing profile checkpoint. It
does not change account enrollment, name, quest clears, unlock prerequisites,
rewards, wallet, inventory, members or selected formation. No database table,
other account or new-player default is modified. The app must be stopped before
applying the correction to prevent an old in-memory save overwriting it.

Validation includes the Apple host tests in `FreshOwnedProfileTests.mm`, an
original-executable final-step table comparison and foreign-account/idempotency
checks for the separate local correction. Full physical-device guide playback
remains distinct from those automated checks. Test48 carries no account reset
marker and updates only the bridge and app build information in the thin IPA.

## Build verification

Canonical runtime source: `7d10e499fc5d37d7858bdb8dd1c32747689ee70b`.
Apple build [41656156850](https://github.com/hihi9999yty-oss/saomd-ios-build/actions/runs/41656156850)
passed in3m59s. The host profile suite passed148 assertions, including the
new completion reconciliation cases; tutorial-state validation passed14 checks.
The compiled bridge passed132 graft-reader and132 trampoline checks across
the existing66 hook sites. The original16-entry final-step table matched.

Output: `SAOMD-iOS-Test48-TutorialCompletion-unsigned.ipa`, build60953,
16,582,186bytes, SHA256
`a1e4005cb5699ef41f42400ed2da30ee81c3743d91d8eb8019a770f1e583a9d9`.
All158 archive entries were compared against Test47: only Info.plist and the
bridge changed. No reset marker was added. Physical-device guide playback is
not represented by these automated checks.

On 2026-11-04 SGT, after the user confirmed the game fully closed, the separate
local account correction was applied to the identity-checked current iPhone
account. Both files were read back and matched the staged bytes; all19 guides
are complete and the checkpoint digest validates. Quest progress, wallet,
inventory, rewards and the user's selected formation1 were unchanged. No other
account or database record was modified. Reopening the physical app remains the
next UI confirmation; this does not assert that every guide was played through.
