# V60 quest party host/guest correction

19 October 2026, Singapore time. Branch restore/p44869-original-multiplayer.

## Runtime evidence

User reported creation crashes, another number on joining, connection error and
another crash. Both accumulated logs and Android crash buffers were inspected.
5595 still had V58; 5555 had V59. The older 5595 handoff race therefore remained
when it acted as guest. V59 alone also contained a distinct dispatch defect:
5555 joined advertised room 71856 at 18:33:57 but entered roomCreate, then
createReturn returned actor 0/error 32766. No joinReturn was observed. A repeated
attempt reached the handoff again before SIGSEGV on a different GL thread.

The native crashes include libhoudini null/+8 dereferences. The x86 tombstones
do not identify the original ARM instruction. A corrected room operation cannot
yet be claimed to fix those lifecycle/translation crashes. Old Growthbeat HTTP
worker exceptions also appear while the same process continues rendering; they
are not proof of the co-op native crash cause.

## Original behavior and correction

Original setter 0xc8a284 writes PartyNetwork+0x321. Earlier bridge code treated
this as a networking-enable switch and unconditionally called setter(1).
Original predicate 0xc8c7f0 returns that flag when context+0x2d0 is false. The
original dispatcher at 0xc996f0 then chooses create (0xc990f0) for true, or join
(0xc99860) for false. The original join handler explicitly calls setter(0) at
0xd99b4c. The bridge was overriding this guest choice.

The compiled bridge now exposes st_request_role(owner, host), rejecting values
outside 0/1. The accepted authenticated join coordinator passes guest=0; normal
creation passes host=1. The frame pump still connects and updates either role.
Legacy st_request retains its host default. No original native game instructions,
Town routing, database schemas, account identifiers, inventory or wallet values
are changed by this candidate. V59 prerequisite and metadata fixes are included.

## Validation and installed artifacts

- 34 targeted Node checks pass.
- Unicorn executes the compiled ARM64 frame pump with guest/host/guest roles:
  each role connects and updates, passes the correct setter value, and does not
  reconnect on the following frame. Existing compiled identity/JNI checks pass.
- A separate Unicorn test executes the pinned original dispatcher AND its
  original role predicate, with synthetic native context. Guest selects Join;
  host selects Create. External catalog/SDK services are stubbed. This is not a
  live room test and does not validate the alternate protected-context branch.
- APK comparison verifies only the adapter script and compiled bridge differ
  from V56's split. The original game library and other archive payloads match.
- APK alignment and v1/v2/v3 signatures verify with the existing certificate.

Compiled bridge SHA-256:
a37c442d480d2d5464ae7fafd0396268ee9284205bf4d2c74caed7304a7c2120

Signed ARM split SHA-256:
775757f3abbf4874e1ef59187979a852f05211ae0232a471e5a13d1901b93886

Installed on BOTH 5555 and 5595 with partial split replacement and app data
preserved. Existing V58 bases retained. Startup: 5555 PID 16258 and 5595 PID
10125 both report the directory adapter ready, authenticated identity callback,
13-method JNI registration and frame 300. No live V60 join has yet been verified.

Next runtime check: create a free-event party on 5595 and join from 5555's Find
Party. Confirm joinReturn(error=0, actor=2), same actual room and roster on both.
Do not Depart yet. Party-specific numeric wire identities/profile compatibility,
metadata-fetch completion, repeated retry stability, battle sync and rewards
remain unverified. Search Number remains unimplemented. Directory reservation
or matching number text alone does not establish a working native co-op session.

## V60 live result and V61 roster diagnostic

At 18:51:48, 5595 created room 43463 as actor 1/error 0. At 18:51:57,
5555 entered joinReturn as actor 2/error 0 and SDK state 15. The user screenshot
confirms the same party number, host Depart and guest Ready controls, but neither
screen displays the peer. The host/guest operation fix is therefore verified for
this attempt; full co-op roster/profile rendering is not. No new native crash is
recorded during this particular successful join.

V61 adds only bounded public roster/slot diagnostics to the directory adapter,
not an avatar fix. It records game/SDK state, actor and public numeric identities,
three native party slots, selected local slot, and no tokens or property values.
The V60 compiled bridge and native game are unchanged. Both clients received the
V61 ARM split with app data preserved and passed frame 300 (5555 PID 24094,
5595 PID 18308). A repeated create/join is requested to read the actual roster.

V61 signed split SHA-256:
c6c2e6dace39b42961e9754b21e42056ef4be22c0dd283d434151966f06e1f03

Original 2.4.0 NetworkLogic RTTI/vtable was also inspected. Its direct join return
posts the result without changing game state itself, just as build555 does.
Build555's join event handler c8b630 updates the roster and then sets game state
5. Therefore a missing state transition must not be inferred from joinReturn's
body alone. The runtime diagnostic is needed before making that change.
