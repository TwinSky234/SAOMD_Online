# V65 — experimental original online peer-profile parsing

## Confirmed V64 result

The user hosted on 5555 and joined from 5595. In room 12863, both clients reached
SDK state 15/game state 5 with distinct actors and mapped IDs. Host slot 1 stayed
local ID 1; slot 2 became mapped peer 100000001. The guest selected slot 2 and
aliased its own slot back to local ID 1. Both screenshots showed two characters.
The characters supplied for the remote players were wrong; their backup slots
were empty. A user-triggered Ready flag propagated to the host. The agent did
not press Ready or Depart. No battle synchronization was demonstrated.

This establishes the V64 missing-host-model fix and V63 native UID reader in an
actual join. It does not establish repeated-join stability: later logs include
disconnects in room 68315 and previously documented GL-thread recreation faults.

## Original loader research

The offline DummyDriver vtable is at 2203158. Its +160 slot is getOtherUsers at
12c0514. It splits the URI's numeric user IDs and constructs a random single
character at 12c0ad0..12c0b90. This matches the incorrect remote avatars.

RealDriver's vtable is at 2203a48; its corresponding method is 12d9834. The
success callback vtable at 220a020 resolves +30 to **134973c**, the original
online profile parser. Its response uses a top-level `profile` array. Each row
contains `info`, leader `character`, `equipment`, and `sub_character` rows with
`slot_id`, `character` and `equipment`. Character construction/hydration uses
the original b94afc and c70dd4 routines. A synthetic Unicorn trace followed this
parser's key/branch control flow with external methods stubbed; it is schema
research, not execution of real character hydration or a battle test.

## Candidate behavior

`client/experimental/coop_peer_profile_v65.js` publishes bounded public metadata
for the original selected formation's three characters: compact character ID,
catalog master ID and protected native level. It reads the selected formation
through d71a6c/ddac2c and checks every character's local ownership. The metadata
is added to the original connect-time player property table; no token or private
account record is published. The existing mapped `uid` remains unchanged.

For current nonlocal Party actors only, the receiver reads their own SDK player
properties, validates protocol/IDs/levels and catalog existence, and supplies
the original profile parser with those characters. Matching co-op requests
bypass the existing random-profile cache. Unrelated requests retain the
original driver. Native parser output follows the original GameApi callback
ownership/cache path; no local inventory object is cloned or modified. Rejected
metadata takes the original four-argument failure callback shape.

The current SDK room pointer comes from Client+0xd0 while joined. Its exact
original LDR at 1596498 is verified. The first V65 runtime guard correctly
rejected an already-intercepted SDK room-getter entry; it did not activate the
profile experiment. The revised candidate verifies the unaffected body/layout
and avoids reentering that getter. The shared Object::getData is called normally,
not intercepted.

## Current V67 correction (20 October)

V66 room 56852 verified native leader and backup records on both clients. Each
peer's slot-2/3 IDs, masters and levels matched the published selected formation.
No profile-character lookup callback was needed by the party display: its
renderer searches the profile map directly.

The original RealDriver preserves request w6/w5 in success closure +50/+51
(12d9a10..12d9a8c). Parser 134a8f0 copies closure +50 to profile +a8. Original
renderer 101abc4 skips backups when that byte is zero. Our allocated closure
had omitted both flags, leaving them zero even after parsing valid backups.
V67 copies the actual boolean arguments, preserving the original request rather
than forcing backup visibility globally. Names/equipment/assists are unchanged.

`tools/verify_original_backup_gate.py` executes the original ARM64 parser flag
copy and display-map lookup with synthetic records. All five cases passed:
disabled slots 2/3 return null, enabled slots 2/3 return their expected character,
and absent slot 4 returns null. This is not a live rendering/battle test.

V67 is installed on both clients with bases/data preserved. Both reached frame
300 (5555 PID 4533, 5595 PID 4508). Signed split SHA-256:
`b1ffbb35133f079cb948ec81772cf0347e42db24f012e0ac6a506d726879e48d`.
The user confirmed correct remote backup portraits and levels. Room 93095
verified native flag=1 on both clients. Guest Ready propagated to the host;
Depart then remained on the party screen. See QUEST_COOP_DEPARTURE_V69.md. Current diagnostic files are `outputs/SAOMD-v67-live-*.log`
outside Git. No backend/account/reset/reward change is part of V67.

## Live V65 result and V66 diagnostics

V65 room 21724 had host 5555 and guest 5595. Both clients reached SDK state
15/game state 5 with distinct actors and slots 1/2. Both executed the original
online profile parser and displayed the correct remote leader. Published teams
were 143003/163001/13001 at level 90 and 226010/24011/24025 at level 100.
Remote backup portraits remained blank with level-99 placeholders, and remote
names were blank. Published metadata alone therefore does not establish correct
native profile hydration. A Ready flag was observed from user input; departure
and battle synchronization were not tested.

5595 PID 6818 also suffered a recreated-GL-thread null/+8 fault at 23:39:14;
its next process 7416 successfully joined. Startup success does not certify
repeated-join stability.

V66 adds bounded, read-only logging inside existing profile/character lookup
callbacks: native leader and backup records, their slot keys, and requested
character IDs. It adds no native interceptor or battle override. Both clients
are installed with bases/data preserved and passed frame 300: 5555 PID 7725,
5595 PID 8950. A party test is pending. Signed split SHA-256:
`e1e9d2a787e546427f76b64346c41a759ae1b811df8e22d7e242364d28147024`.
43 targeted JS checks pass. Native game/compiled bridge remain unchanged.

The requested next acceptance test is the original Ready/Depart flow: all
admitted party players enter the same quest and exchange battle state, then
complete with consistent results. Preserve original quest/player-count rules;
do not substitute a solo override or award unverified results.

## Earlier V65 installation checkpoint

The revised V65 split is installed on 5555 and 5595 with bases/app data preserved.
Both logged `quest-peer-profile-experiment-enabled` and reached frame 300.
5595 PID 6818; 5555 PID 6353. The subsequent comparison is recorded above.
42 targeted JS checks passed, plus a subsequent passing peer-room scope check.
Build-time opcode pins were independently checked against the packaged ELF.

Signed split SHA-256:
`753e08a5bc66daa4b25c39d1f11cf7a7f05ba16171499ed4503b96ad08a1b7c4`.
The native game and compiled bridge are unchanged from V64. V64 rollback split:
`f06f964ac37816ed059ef45462bdd2f9aff68fdbfad33485b0cd9ce7f54a06a5`.

**This is not a complete player/battle profile.** Names, equipment, assists,
upgrades and combat stat equality have not been reconstructed/verified here.
Connect-time snapshots do not yet track later in-room formation changes.
Native parser integration, correct mutual team display, failure cleanup and
repeated joins still require runtime checks. No Depart/battle/reward validation
is claimed. The user explicitly requested original APK player-count/quest-entry
rules rather than a separate solo override; no such override was added. The
directory's current free-event test restriction has not been lifted.
