# Scout restart recovery and co-op loading candidate — 23 October 2026

Branch: `restore/p44869-original-multiplayer`. No main merge or backend deployment.

## Scout result

The hosted SAOMD project is healthy. Both registered rollout entries remain enabled
with maximum pull count 11. Current `/v1/scout/catalog` and `/v1/owned-profile`
requests returned HTTP 200. An expired scheduled banner is excluded; two scheduled
banners and the permanent default remain available. No banner dates were changed.

5595 V73 still had a previously committed/claimed Scout journal. Opening Scout
published its recovery plan but could not verify the Scout-specific GameApi vector
header after restart. It returned a readable catalog with new draws disabled.

V74 permits an unobserved Scout vector to be registered only after the existing
full native identity scan matches the authenticated recovery plan. Wrong keys,
incomplete rosters, stale plans and previously observed wrong-thread calls remain
rejected. This complete-roster path makes no native allocations. At 13:22:00,
PID 7035 verified all 57 owned characters with nativeCreated=0, preserved existing
levels, and logged `scout-r5-jni-recovery-acknowledged`. Java independently checked
the fresh authenticated profile and receipt before deleting the old journal.
No draw POST, charge, inventory grant or animation replay was submitted by us.

That first menu still used its earlier pending snapshot. V75 also promotes the
current menu only after successful recovery and positive authenticated proof.
Failed recovery remains read-only. The user then confirmed the menu ready; PID
7545 logged `scout-r5-direct-jni-preview-draw-ready` at 13:26:15. A new charged
draw, duplicate conversion and full result animation remain untested this session.
The receipt check should be internal to the ordinary result flow, never a manual
Member Selection requirement.

## Co-op load adaptation

The earlier V69 load crash at d24400 followed a null quest-level lookup. The
shipped quest_level.bin has only difficulty 2 for quest 4202021. Executing original
ARM64 comparator b2c908 on the actual table confirms 1 does not match, 2 matches,
and 255 does not match. Original normal selection d5e3b8 copies native level-record
byte +4 into Context+1c8 via ba999c. Original Party start c9b38c instead copies its
Party byte +338, which was 1 in the observed test room.

V76 redirects only BL c9b640 to an empty RX padding wrapper at 21c2a00. With a
published private mapped identity, quest 4202021 and input difficulty 1, it passes
2 to the unchanged original protected-byte setter ba999c. All other cases pass
through. The original caller returns at c9b644. Party properties, original entry
requirements, roster, readiness and reward data are untouched. This addresses the
specific mismatch; a successful comparator test is not a successful battle test.

The wrapper passed 14 ARM64 cases across two load bases, including absent mapping,
other quests and other difficulties, preserving stack, callee-saved registers,
Party data and mapping record. The earlier Party UID reader passed its 32 ARM64
cases on this new native image. The original shared getter/setter bodies remain
unchanged. 94 relevant Node checks passed. Native proofs stub the setter body;
existing original setter implementation is reused on device.

V76 explicitly enables the existing bounded private local Depart acknowledgement
for this free-event test only, after original ready/admission/status checks. This
is not persisted run authorization. Rewards and shared battle completion remain
unimplemented/unverified. Other multiplayer quests are not newly enabled.

## Historical V76 artifacts and runtime

Both clients retain existing bases, asset packs and app data. 5595 retains its
explicit formation-2 recovery; 5555 retains its own V72 formation policy.

| Client | Signed split SHA-256 | Initial PID |
|---|---|---|
| 5555 | `8960849e93fe7fc54365b6b3b53cecd5dd39b7022a5ca6b52d81a16f927f7ed5` | 7402 |
| 5595 | `34c9c9c0cd6cf3f7f49243688778bb349afbd0ac44c6bba6c2c1059ed5eabc90` | 9107 |

Alignment and v1/v2/v3 signatures passed. Both reached frame 300 and continued
Town snapshot publication with their respective current characters. The two-client test reached start phase 3 on both sides in room 67467.
Guest 5555 PID 8015 reached the rendered quest/boss introduction. Host 5595
PID 9107 crashed at 13:35:51, PC 1254b70, null+80: original local-actor getter
b8517c returned null and the battle party UI immediately read actor+80. Guest
then disconnected after the host disappeared. The user subsequently reported
completion; guest crashed at 13:37:46, PC 12bc670, null+18: the offline result
driver looked up selected formation d71a6c -> ddac2c and received null.
This is not successful shared battle or completion validation. Native SHA-256 is
`bc6b99a8deb457ae56bd271c0752291650ffd40eb504b0673507a6f554b40003`.

Continuous captures: outputs/SAOMD-20261023-live-{5555,5595}.log, outside Git.
Separate earlier GL-thread null/+8 Houdini and main-thread dead0000 crashes remain
unresolved; later startup success does not establish a general lifecycle cure.

## Remaining restoration

Verify both clients load one shared quest, then movement, enemies, damage,
character switching, disconnects, completion and authoritative rewards. Broaden
quest support only with verified original entry/catalog semantics. Full equipment
and assist profiles, original first-login naming flow, content-manifest/download
screen integration and original online event progression remain separate work.
Existing Java content sync code does not prove the original download UI is wired.
Do not advertise this candidate as full restoration of the original online service.


## Current V77 lifecycle candidate

V77 retains V75 Scout recovery and V76 difficulty adaptation. Native UI entry
125475c branches to RX padding 21c2a80. For private mapped multiplayer only,
it queries the original engine/local-actor getter and returns before UI work
if the local actor does not exist. Otherwise it replays the original floating
register prologue and resumes at 1254760. Non-multiplayer/unmapped paths continue
unchanged. It does not create a local actor or grant controls. Whether the null
actor is caused by registration order or an ID mismatch remains unproven.
The new large-function registration trace at b858e4 records bounded actor-map
keys and whether the original local-actor lookup succeeds after registration.

The JS lifecycle module captures the exact selected owned formation at original
co-op start c9b38c (private mapping, SDK joined, phase 3, free event 4202021).
Before the large offline result driver 12bb54c, a missing selection may recover
only that captured formation, with unchanged six member IDs, same GameApi and
mapped identity, same quest, existing owned characters and a bounded 15-minute
lifetime. A valid selection is preserved; no default formation is substituted.
It updates only in-process selection fields via the original protected setter
and UserInfo+90, never members/inventory, save APIs or the backend. A different
API/account, changed team, expired capture or missing ownership is rejected.
This is a bounded experimental return repair, not an explanation of the reset.

The UI wrapper passed 16 ARM64 cases with external engine/context queries stubbed;
arguments, return address, callee-saved registers and the original resume prologue
were checked. The UID reader's 32 and difficulty wrapper's 14 cases also pass on
V77's native image. Two lifecycle JS tests include actual hook control flow with
native-function mocks, missing-selection recovery, single-use capture, unchanged
members and account mismatch rejection. Earlier 94 + 21 relevant JS checks passed.

Current signed split SHA-256 values:

- 5555: `fe7d7ebe1cac2ba682f67456e27897cfd1db5b99f8fba3abfb93afca11261566`.
- 5595: `4f640ec6826e8e6da7a4ce9df7d434c58c61a9997a9fd0740dab8d44f9dd6b9d`.
- Native: `bd6ab7ef045e728853af46eb9aff794d1d6fa513c736f4e92229146807ed31a6`.

Both installed with data preserved, signature/alignment checks passed, lifecycle
hooks installed. 5555 PID 8788 reached frame 300; 5595 PID 10597 reached frame 60
at the initial snapshot. The subsequent runtime test failed as detailed below.
Extra lifecycle capture files are outputs/SAOMD-v77-lifecycle-{5555,5595}.log.


## V77 runtime failure: 23 October, party 50629

Host 5595 PID 10597 crashed at 13:48:08.931, PC d28c74, dereferencing a null
actor passed by d27960. The UI guard only moved the fault past the earlier UI
entry; it did not repair actor lifecycle. At 13:48:06.100 actor registration
left map keys 1 and 100000000 and a valid local actor. Registrations of ID 1
from 13:48:08.252 left those keys present but the original getter b8517c returned
null. That getter finds GameApi UID 1, then requires the actor's virtual type
check (vtable+18, argument 8) to succeed. This evidence does not prove a missing
map key or justify globally rewriting inventory UID 1. A new Town SDK appeared
at 13:48:08.264; a Town/battle lifecycle overlap is a hypothesis, not a finding.

Guest 5555 PID 8788 kept its local actor and entered the quest. Give Up crashed
at 13:48:38.416, PC f92868, null+10. The return-screen initializer f9275c reads
UserInfo+90, calls formation lookup ddac2c, then dereferences its leader without
a null check. This path did not call result driver 12bb54c, so the V77 retained-
formation repair never ran. Completion recovery itself remains unverified.
The pre-Depart captures were formation 2 on 5595 and formation 1 on 5555;
no formation members, inventory or database records were changed by the repair.

Do not request another identical run or claim V77 stable. Trace actor source/type
and restore the exact captured selection at the actual return transition before
retesting. Full battle synchronization, rewards and original downloads remain
unimplemented or unverified as listed above.


## V78: separate Give Up return recovery and actor source tracing

V78 changes only the boot script in each V77 per-client ARM64 split. The native
library, compiled bridge, Scout code, preserved base and other eight installed
APKs are unchanged. Native hashes and opcode guards are checked before packaging.
The new hook at original initializer f9275c validates both protected current
selection and raw UserInfo+90, because Give Up reads the latter directly.
Only invalid selections may recover the exact captured existing owned team;
a different valid selection, foreign identity, changed team, expired capture or
wrong quest remains rejected. Capture survives result processing until Town
initialization. No formation member, inventory, reward or database write occurs.

The existing large actor-registration observer now records original caller,
incoming/local actor vtable and type-method RVAs, bounded to 48 registrations
only after a validated Depart capture. It does not mutate the actor map, invoke
new virtual methods, or prevent the known host failure. This is necessary to
identify its source rather than add null guards to every downstream consumer.

Two targeted JS tests cover retained ownership/session rejection, completion
then Town, direct Give Up with valid protected selection but invalid raw ID,
single-use capture and read-only caller/type diagnostics. Signature v1/v2/v3
and alignment passed. Per-client installed signed splits:

- 5555: `97de16924df9d21a6d9789c3f4c91f7017c6cd07929dc07b68d07bc8fbdaf1f5`.
- 5595: `6d5aaffc084760d5191845aa4ef000f68e2d03f4cfbf486c0f81a5eceeb6a2a3`.

Read-only pre/post SHA-256 checks verified the exact old and new ARM64 split
and all eight inherited APKs on each instance. App data was not cleared.
5555 PID 9646 reached frame 300; 5595 PID 11485 passed startup but later crashed
at 14:03:56.108 on recreated GLThread 253, null+8 inside Houdini. Town join had
returned error 32760 shortly beforehand. This is not a new co-op test result
and its cause remains unresolved. No native ARM callback trace captured that
fault. User deferred co-op/Give Up testing until after their meeting. Do not
report V78 runtime recovery or shared battle as passed.

The broader [original-feature coverage checklist](ORIGINAL_FEATURE_COVERAGE_20261023.md)
records remaining services and actual downloadable-content gaps.


## V78 follow-up logs and V79 battle sender correction

Fresh ADB collection was needed after another ADB server replaced the connection;
old continuous files stopped at 14:03 and were not the current test evidence.
Both authorized ports were reconnected. No game data was cleared.

V78 host 5595 PID 17238, party 78761: at 15:10:09 the original d23a90 caller
registered local vtable 22d56b0/type method f279d0 and peer 100000000 vtable
22d3740/type method f120a8. At 15:10:11.145 caller d39fd0 replaced key 1 with
the remote actor type. The original local getter then returned null repeatedly.
At 15:10:11.663 the host faulted at d52e0c reading localActor+1914. The remote
actor supports type 9 (f120a8), while the controllable actor supports type 8
(f279d0). This identifies a remote-update identity collision, not a missing
initial local actor or a database ownership failure.

Guest 5555 PID 13621 faulted at 15:10:19.533 on recreated GLThread 317, null+8
inside Houdini. An earlier PID 13064 had the same null+8 pattern at 15:09:09.
These have no recovered native ARM caller; do not attribute them to the actor
collision or call them fixed by the packet correction. Give Up recovery remains
unverified because that return trace was not obtained in this run.

V79 observes the existing large send routine c8c628. Only after an authenticated
Depart capture, while the exact captured Party owner is SDK-joined and the same
quest is in multiplayer, packet sender key 2 changes from local inventory ID 1
to the captured authenticated wire ID. Other packet fields and peer IDs remain
unchanged. The setter is the original c98680; readback uses original c951a4.
Per-invocation scratch avoids new shared temporary buffers. Native inventory UID,
formation members, globals, backend and rewards are not modified. Town's existing
translation and all native/compiled bridge bytes are unchanged. V78 return repair
and read-only actor tracing remain included. No null-return suppression is added.

Two targeted JS tests include actual hook flow with mocked packet getters/setters,
confirm mapping readback and native UID preservation, and reject other owners,
non-battle, disconnected and peer-ID packets. Packaging verifies opcode pins and
that only the boot script differs. Signatures v1/v2/v3 and alignment passed.
Installed per-client signed split hashes:

- 5555: `071a0dab22aa07953fa991a436eba5cbe6cb0964073b081ec75ad2579e88868f`.
- 5595: `9a6586ec488b358365708069f2f0007c0f03bf9f9487ac120138416ab6f6b8d9`.

Fresh pre/post checks verified the V78-to-V79 ARM64 hash, unchanged base hash and
all nine split names. Each update inherited the other eight APKs; app data was
preserved. Current captures: outputs/SAOMD-v79-live-{5555,5595}.log. Guest initial
V79 PID 14390 also suffered the separate new-GL-thread null+8 at 15:16:40.623;
subsequent process 14968 and host 18419 are running. Shared battle and Give Up
must still be demonstrated; installation and local tests do not establish them.


## V79 failed activation; V80 verified lifecycle installation

V79 host 18419 repeated d52e0c at 15:18:08.379. Guest 14968 crashed on completion
at 15:19:41.889, PC 12bc670/null+18, the same missing selected-formation result
lookup seen in V76. Neither process emitted lifecycle capture/translation or
recovery markers. A fresh reopened host also lacked lifecycle installation
markers. V79 therefore did not demonstrate an active repair and must be rejected.

V79 attempted to guard/attach c8c628 after the primary adapter already hooks that
same send routine. V80 removes the second hook and its runtime original-instruction
check at that modified site. Instead the existing primary send hook delegates to
a late-bound translateBattleSender method, then retains its original Town logic.
The lifecycle module still validates unmodified entrypoints; packaging validates
the original send-site bytes against the pinned native ELF. A new start marker
precedes installation. The precise reason the former rejection marker was absent
was not recovered; the old missing logs are not proof of any one failure mechanism.

V80 installation and candidate-installed markers are present on both clients:
5555 PID 15682 at 15:22:55.474/.482 and 5595 PID 19740 at 15:22:58.806/.813.
5555 later reopened as PID 16275 and both reached shared Town player exchange.
This confirms activation, not successful battle entry or completion recovery.
The recreated-render-thread failure remains separate and unresolved.

Twelve relevant Node harness checks passed across primary adapter, lifecycle,
co-op identity, profiles and departure gate. The primary adapter fixture also
verifies Party packet delegation while preserving Town-only identity handling.
No second send-hook is installed by V80. Signed per-client splits:

- 5555: `80dbbca933d39ce4c1e0a66e36529a7908c96a83309348444b7bbca58b4c4a06`.
- 5595: `4071b794f5e4d76bafd2ee25264df2dca00562150c7cd13424a74d03e0c04c3d`.

Fresh installation proofs verify exact V79 input/V80 output hashes, unchanged
base hashes and nine split names. App data was preserved; no backend, reward,
inventory or formation-member writes. User was asked to test one shared free
quest and completion with the now-active module. Runtime results are pending.


## V80 live progress: both quest scenes, then original readiness barrier

Party 33775, guest 5555 PID 16275 and host 5595 PID 19740, 15:24:20 onwards:
Both capture the correct teams (1 and 2). Sender translation readbacks are true
on both clients. Original d39fd0 remote registrations now use the peer's mapped
ID; original localActorPresent stays true. The user supplied a screenshot of
both quest scenes at 00:00, displaying Waiting for other players. This verifies
past the earlier host actor-collision crash in this run, not battle playability.

Host exit at 15:34:46 reached SDK 1/game 9, but retained Party model status 3 and
startPhase 3. At 15:35:05.693 the result recovery restored selected formation 2
from missing selection 0. At 15:35:25.298 Town initialized with valid selection.
This is one live result-selection recovery, not authoritative rewards or complete
completion validation. The user subsequently reported endless Connecting on
MULTI selection/party creation after playing once; do not call re-entry working.

## Original loaded-ack contract and V82 candidate

The supplied original build510 ARMv7 handler at 699594 compares message `0x43` (67),
reads its 64-bit UID through 692ec4, indexes GameContext+324 through 5e70c8 and
sets the returned byte to 1. Build555 ARM64's equivalent c9f704..c9f730 uses
packet UID getter c951a4 and GameContext+550/map insertion b8ad6c. The reproducible
verify_original_loaded_ack_contract.py verifies seven instructions per exact
pinned library. This is static contract evidence, not measured ready-map contents.
Original battle update d27764 checks every roster UID against that ready map
before sending message `0x44` (68); the barrier is retained.

V81 was built/signed locally but never installed. V82 includes its bounded receive
translation: only original incoming type `0x43`, same captured Party owner, GameApi,
wire account and multiplayer quest may alias its own mapped wire UID to native
inventory UID 1. Other peers and packet types are preserved. The original c9f5e0
handler still performs the insertion. A bounded post-handler report records
ready IDs, expected roster IDs and missing IDs. No readiness bit is forced.
Runtime ready-map evidence and barrier release remain pending.

V82 also repairs ended-session cleanup. After original Town initialization and
only SDK 1/game 9 with startPhase 3/0, a matching captured host Party model may
be cleared via original dd8968 (same pointer, native owner 1, status 3 and same
free quest). Replaced/foreign/active records are preserved. Original c9b2c4 sets
ended start phase to zero; the directory's old binding/lease is retired. If
network disconnection finishes later, the next original profile request can
retry this cleanup. The primary adapter re-arms its requested flag only for a
fully disconnected, phase-zero Party owner, retiring/retracking the compiled
bridge without fabricating SDK state. No account, inventory, team or reward
record is deleted. This is not a server reward/save implementation.

Tests cover self loaded-ack alias, peer/start/non-network/foreign-owner isolation,
retained formation, active-session preservation, replacement-model preservation,
ended-model native cleanup, phase readback, member/inventory bytes unchanged and
request rearming only after disconnect. The initial new primary test fixture
failed because its owner vtable/event callback were missing; that fixture was
corrected and the checks pass. Packaged code was unchanged by that test repair.

V82 signed splits installed with exact V80 input/output/base hashes and nine
split names checked, app data preserved:

- 5555: `15ae9313e6c5d42f436d50f168af81bf5548e5f0a499cba4f96e5dd8534bcf20`.
- 5595: `00fe49582270cd69b2c1a2d84939cc3ce3b89df664e560d24022bd42b75bf5a9`.

Lifecycle installation confirmed at 15:46:47.786 (5555 PID 17409) and
15:46:49.294 (5595 PID 20299). Native image and compiled bridge remain V80's.
Current continuous capture names still contain v79; filter by current PID/time.
A new free-event test was requested: wait for readiness, then completion and a
second party creation. Those runtime results are pending. Separate GL-thread
Houdini null+8 failures remain unresolved.

## V82 rejected; V80 rollback confirmed; V83 narrowly scoped replacement

The user reported incorrect formation/Town behavior after V82. Exact V80
was restored on both clients with data, bases and nine split names preserved.
The user then confirmed: "ok good is working again". No V82 loaded-ack or
ended-session cleanup marker was observed before that regression report;
the root cause of the regression has not been established. V82 is rejected,
not a working multiplayer milestone. Its experimental code remains for audit.

V83 subsequently replaces only the native library in each exact signed V80
split. Its boot scripts are byte-identical to V80; the V82 receive interceptor,
model deletion and reconnect rearming are absent. See COOP_LOADED_ACK_V83.md.
Shared battle and repeat-party creation remain unverified.

## V83 confirmed playable; V84 re-entry candidate installed

The user confirmed that V83's two-client party 67872 was playable and reached
results. Subsequent host and guest party creation both stalled. V84 retains
that exact native library and uses the existing callbacks to retire the
captured ended session and rearm the one-shot bridge, preserving a pending
new join. App data is preserved; local tests pass. Re-entry runtime proof is
pending. See COOP_LOADED_ACK_V83.md for the full limits and hashes.
