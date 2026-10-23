# V85: repeat Create/Join requests and pre-quest formation selection

V84 did not fix repeat-party entry. In party 07995 both clients reached
results and Town; the ended-session retirement and adapter rearming actually
ran on both. Phase became 0, actors/slots were empty, SDK was disconnected
at 1 and game state was 9. The host's exact ended Party model was cleared.
No subsequent profile-triggered connection request appeared before the user
reported the same Connecting hang. Do not claim that retirement alone fixes it.

5595 also returned with protected selected formation 2 but UserInfo formation
1, both valid records. V84 preserved that discrepancy. The user explicitly
asked not to switch the team to formation 1.

## Candidate scope

V85 preserves the V83/V84 native library, compiled JNI bridge and bases.
Only the boot script in each client's ARM64 split changes.

The new native interceptor is on the original large GameApi Create request
at `de5110`, restricted to the original Quest Board caller `d9bb54` and a
previously captured/retired owner for free quest 4202021. It does not alter
the first create request, which has no completed-session proof. On repeat
Create it validates the same authenticated/native account, age, empty model,
SDK 1/game 9/phase 0 and empty actor vector. It requests a new compiled-frame
connection through the tracked primary adapter. The host mode and room-name
reset are scoped to that explicit new Create; the original string assignment
and original action-2 routine are used. Original number generation creates
the new room number. No synthetic joined/ready event is supplied.

The existing successful Join response path requests reconnection only after
the original native metadata callback has run and the new join intent is
ready. Guest room mode must already be 0. Deferred connection checks the
requested role against the create/join decision before calling the existing
compiled `requestRole` interface. It does not reconnect a second room from
Town on a timer.

Directory bindings now retain the identity of the join-intent object used
at start. Retirement discards that old intent while preserving a genuinely
newer queued intent. V84's unconditional preserve option could leave the
completed quest's destination as if it were a fresh join; a harness test
reproduces and checks that distinction.

On result/Town recovery, if the protected selection still equals the exact
pre-quest captured team but UserInfo reports another valid formation, V85
updates only the UserInfo selection to that captured ID. The same account,
quest, age, ownership and exact six members must still validate. It does not
default to 1, select 2 universally, change any formation members, or replace
a different current valid selection chosen by the user. This synchronization
uses the existing recovery hooks; it adds no shared UID getter interceptor.

## Validation and limits

22 Node harness tests pass, including existing identity/profile/departure
guards, old/new join-intent retirement, explicit host/guest resume, active
request rejection, formation 2 versus valid profile 1, preservation of a
different valid current selection, and unchanged team/inventory bytes.
An initial fixture failure lacked NativePointer.toInt32; the fixture was
corrected before the successful run. Native API routines and Photon are
mocked in these tests, so this is not live repeat-party proof.

Both packaged scripts pass syntax checking. The packager validates native
opcode pins, exact per-client V84 input hashes, and that only the boot entry
changed. The native library is unchanged, so the V83 ARM64 execution proofs
still apply. Signing/alignment pass with the existing certificate.

Installed splits:

- 5555: `56e8b98e65c6ad22d141e2d537c3d0482f0bc2a879743502f087b08aa1fd9fb6`.
- 5595: `e3927370cdac66c8b8d04dbd1bde6e098ad808cdefa3398ab08de4d26af1c734`.

App data and base APKs were preserved; all nine split names and the changed
split/base hashes were checked. The eight inherited split contents were not
all individually rehashed. Local installation proof is
`outputs/SAOMD-v85-install-proof.json` in the task workspace.

Activation was confirmed on 5555 PID 22910 at 16:39:15.812 and 5595 PID 7802
at 16:39:16.174. Both reached 300 render frames. Continuous log filenames
still say v83; filter by current PID and V85 marker. Repeat-party connection
and the selection synchronization need live confirmation. Existing recreated
render-thread crashes, authoritative rewards/save and other quest types are
not established as fixed. No account reset, database deployment, Scout draw,
wallet grant or formation-member replacement was performed.


At 16:40:00.395, V85 5595 PID 7802 hit the prior recreated-GL-thread
null+8 failure on GLThread 225 during Town connection, before repeat co-op.
The user reopened it as PID 8373; V85 activated at 16:40:30.763 and it reached
300 frames, joined Town and loaded the peer profile. This does not establish
a startup-crash fix. 5555 remained PID 22910 in this observation.
