# Private quest departure experiment - 20 October 2026

**V69 is superseded by the Town recovery candidates. Its departure acknowledgement is disabled while
recovering repeated Town crashes. See TOWN_FORMATION_RECOVERY_V70.md.**

## Verified before departure

The user confirmed V67 now displays the correct remote leader and both backup
portraits/levels. Room 93095 logs show native backupProfilesEnabled=1 on both
clients with the expected IDs/masters/levels. Guest Ready on 5555 propagated
to host 5595 at 11:21:37 (slot 2 ready=1). Names, equipment, assists and combat
stats remain incomplete/unverified.

Depart on the host changed the native Party model status 1 -> 3 at 11:22:06,
but neither client loaded a quest. SDK remained 15, game state 5.

## Missing callback confirmed in V68

Room 46414, host 5595 PID 7813 / guest 5555 PID 8602:

- 11:27:06: both record slot-2 Ready=1.
- 11:27:08.464: de69e4 entered from original Depart caller ca0798 with status 3.
- Its actual driver vtable +198 resolves to 12c4d30, instruction RET.
- The original update response e2fb70 never ran; startPhase stayed zero.

The same offline stub also handles ordinary status-1 party updates. V68 only
observed the larger request/response functions; it did not hook the RET leaf.
It also stops advertising a host that is no longer waiting, without rewriting
the game's status. A normal status transition is no longer reported as a model
ownership conflict.

## V69 bounded local acknowledgement

V69 observes the original request and, after its offline stub returns, supplies
the original parser 1347988 with `{code:0}` and error 0. The parser calls the
original GameApi response e2fb70 using the original closure layout. No scene,
Party status, inventory or quest-entry flag is written by the acknowledgement.

This is a **private development acknowledgement**, not a persisted backend
update. It is limited to the exact verified free quest 4202021/native difficulty
1, caller ca0798, offline driver 12c4d30, current authenticated hosted room,
SDK 15/game 5, original status 3/startPhase 0, matching native model identity and
quest selection, and two/three distinct admitted actors occupying matching slots
with all guests ready. It runs once per bound room. The original game must
have accepted Depart already; no solo override or entry-condition bypass exists.
Other quests and update callers retain their current behavior.

`coopDepartureAckAllowed` tests valid two/three-player parties and rejects stale,
foreign, unsupported, unready and duplicate-identity/actor/slot cases. The native
verification tool executes original parser 1347988 and Party handler c9f210
against synthetic records: the original response argument layout matches, and
only success + status 3 + present payload advances the original start phase to
1. External map decoding/singleton calls are stubbed. This does not prove live
Photon start-message exchange, scene transition or battle synchronization.

## Installed candidate

Both clients retain bases and app data. V69 signed split SHA-256:
`4761bb6ca474fc117603f2176f3bee7edb62be9b7496a7a29aecef8ac8c1506e`.
Signatures v1/v2/v3 and alignment verified. Native game and compiled bridge are
unchanged from V67/V68. Both reopened successfully: host PID 8556 and guest
PID 9337. Host reached frame 300; guest reached frame 60 at the last initial
snapshot. The live test then reached original start phase 3 on both clients
and loading, followed by a guest crash at d24400 (missing quest-level result).
5595 subsequently crashed entering Town at e835e8 (missing formation result).
Shared battle entry was not achieved. Fourteen relevant JS checks and five
native response/phase checks passed (one argument-layout case and four branches).

Continuous logs still use `outputs/SAOMD-v67-live-{5555,5595}.log`; filter by
current PID/time to distinguish candidates. No backend deployment/schema change,
account reset, currency grant or reward integration occurred in V68/V69.

## Remaining acceptance work

Verify both clients exchange the original start messages, finish loading and
enter one quest; resolve any identity/profile/load barrier actually observed.
Then verify movement, enemies, damage, character switching, disconnect handling,
quest completion and consistent results. Full equipment/assist/stat profiles,
persisted run authorization and validated reward delivery remain separate work.
Do not treat the local acknowledgement as proof that those systems exist.
