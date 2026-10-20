# V64 â€” restore the host's original Party model

This candidate addresses a confirmed missing prerequisite for co-op admission.
It is not yet a verified avatar/battle restoration.

## Evidence

V63's initial state-2 connection stall did not reproduce in its follow-up
diagnostic. That diagnostic proved the owned SDK client receives fresh anonymous
auth, the private Photon Name Server address and server type 0. Both the
original-SDK Android probe and the game itself subsequently reached joined
rooms. The original endpoint-routing hypothesis is not established.

Two distinct faults remain distinguishable:

- 5595 PIDs 9276 and 15803 crashed on recreated GL threads at 22:49:59 and
  22:50:24. Both report native `libhoudini` PC `0x1175af`, fault address `0x8`.
  These are not the rejected V62 `Object::getData` illegal-instruction fault.
  The next process, PID 16369, reached Town and hosted room 68444.
- In room 68444, the host roster contained local ID 1/actor 1 and mapped peer
  ID 100000000/actor 2. Slot 2 remained zero. The guest disconnected after
  approximately 12 seconds. Distinct identities alone did not fix admission.

The original host join handler at `0xca0cc8` calls `de563c` at `ca0d28`.
That getter returns `GameApi+0xb8`, the owned Party model. A null model branches
directly to the return path; for normal co-op, a non-1 status at model+0x30 also
returns. The slot-selection code at `ca1054` is never reached in either case.

The host-status diagnostic recorded **partyModelPresent=false** while hosting
live room 15800, SDK state 15/game state 5. This confirms the prerequisite was
missing in the game, rather than merely inferred from disassembly.

## Correction and ownership

After a host's original room-create callback has completed, and before publishing
its directory advertisement, V64 requires a valid owned Party model. If absent,
it feeds the verified room key, selected quest/difficulty and local ownership
identity through the original parser at `1346c14`, which allocates and parses a
real Party object through `c4e28c`.

The receiver validates the resulting model ID, owner ID, status and first slot,
then transfers it into GameApi+0xb8, matching the original assignment at
`e3013c`. It does not replay that original callback's UI success event, which
would duplicate an already completed room-creation flow. Local GameApi ownership
remains ID 1; mapped wire IDs remain distinct. The host's native model is owned
and later deleted by the original game. Rejected parser results use the exact
original `dd8968` deletion path with a temporary holder. Existing records are
never overwritten: a mismatched record stops advertising and logs a conflict.

V63's Party-only native reader and unchanged V60 compiled renderer bridge are
retained. No new shared SDK getter hook, backend deployment, account reset,
wallet grant, Scout draw or Ready/Depart operation is introduced.

## Validation and installed candidate

- 40 targeted Node checks passed. Two new host-model contract checks cover
  local ownership, mapped-account preservation, room keys and invalid selection.
- Unicorn executed the original host admission gate for null, status 0, 1 and 2
  model cases. Only a real status-1 model passed. External services were stubbed;
  this is gate evidence, not a live rendering/battle test.
- The builder now checks every addon opcode pin against the actual packaged ELF,
  independently of mock fixtures. A draft cleanup-function pin was corrected
  before installation; the uninstalled first V64 draft is not a test artifact.
- Signed V64 installed on 5555 and 5595, preserving existing bases and app data.
  Both passed startup. On 5555, room 12863 logged
  `quest-host-native-party-record-restored`, followed by a native readback with
  partyModelPresent=true/status=1, before its directory lease was published.
  This verifies parser integration and ownership readback, not second-player
  avatar display. A subsequent two-client join assigned slot 2 and displayed two characters on both screens; their remote characters were wrong. See V65 for the next correction.

Signed ARM split SHA-256:
`f06f964ac37816ed059ef45462bdd2f9aff68fdbfad33485b0cd9ce7f54a06a5`.
Native game SHA-256 remains
`0c64a87b3c3ac1db579145ed59e43f41a56b5f16b85e37124f28d6b5bf709676`.

No repeated-join stability, mutual co-op avatars, Ready/Depart, battle sync,
validated quest progression, drops or rewards are claimed.
