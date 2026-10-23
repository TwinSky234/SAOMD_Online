# V83: preserve V80 and correct the original loaded-ack UID lookup

V82 was rejected after the user reported formation and Town regressions.
Both clients were restored to exact V80, preserving app data, their base APKs
and nine split names. The user confirmed that Town/formation worked again.
No loaded-ack or ended-session cleanup marker from V82 was recorded before
that report, so the regression's cause is not established.

## Narrow change

V83 starts from each client's exact signed V80 split. Only
`lib/arm64-v8a/libcocos2dcpp.so` changes. Boot JavaScript, JNI bridge, Scout,
formation policies, Town and directory logic are identical to packaged V80.
The rejected V82 receive hook and ended-model cleanup are not included.

The original 2.4.0 ARMv7 and build555 ARM64 handlers both read a received
loaded-ack packet UID, index the loading map by that ID, then set its byte.
The message is **0x43 (decimal 67)**; the host's following start message is
**0x44 (decimal 68)**. The earlier prose saying simply “43/44” was ambiguous.
See `tools/verify_original_loaded_ack_contract.py` for exact pinned instructions.

V80 translates outgoing battle UID 1 to the authenticated mapped wire ID.
Its native local actor remains ID 1 to preserve inventory ownership. The
original ready handler could consequently insert its own acknowledgement
under the wire ID while the local roster expects 1. Actual live map contents
have not yet been measured, so this remains a mechanism supported by static
evidence rather than a confirmed explanation of every loading stall.

V83 redirects only the BL at `0xc9f710`, the original type-0x43 UID getter
call. The compiled helper calls the unchanged getter. Only when multiplayer
is exactly 1, the validated mapping record's native ID is 1, its wire ID is
nonzero, and the received UID equals that wire ID does it return local ID 1.
Every peer and unrelated ID is preserved. The original handler performs
the map insertion, and the original host barrier still checks the roster.
There is no packet mutation, forced readiness, database write or team change.

## Validation and installation

- 324 actual ARM64 helper execution cases pass across two load addresses,
  three multiplayer flags, three native IDs, three wire IDs and six incoming
  IDs. Original getter/context queries are stubbed. Stack and callee-saved
  registers are preserved; only stack writes occur.
- Existing native reader (32), difficulty (14), and UI guard (16) cases pass
  against the resulting native image. These remain synthetic/stubbed checks.
- 12 Node harness tests pass for lifecycle, identity, admission and profiles;
  the primary adapter fixture also runs its inline assertions.
- Packaging proves that only the native library differs from V80. Native
  SHA-256: `fdd3d57df6d6a0d09b30a3b35becb86f53a005c9a459205889aa6999acac89a0`.
- Signatures v1/v2/v3 and alignment pass with the existing certificate.
- Installed on 5555 and 5595 with inherited split replacement. Base hashes
  and all nine split names were checked before and after; other inherited
  split contents were not individually rehashed in this install.
- 5555 signed split:
  `5c17d4927ce85134306ae96296753abcd87c1e3542de181d8117337c416f5dab`.
- 5595 signed split:
  `62d0ff402e02a41c325b9f928fe980b6184507b661995b011b123fdbf6de8c97`.

Both initially reached 300 render frames. On 5595 PID 5462, a recreated
GLThread 213 then faulted at null+8 at 16:01:47.895, while Town's SDK was
connecting (state 5), before a co-op loading acknowledgement. This matches
the earlier unresolved rendering-thread failure pattern; the precise cause
is still unproven. After reopening, PID 6041 created party 67872 successfully.
It is not accurate to describe startup or all crashes as fixed.

Fresh logs are `outputs/SAOMD-v83-live-5555.log` and
`outputs/SAOMD-v83-live-5595.log` in the task workspace. Installation proof is
`outputs/SAOMD-v83-install-proof.json`; execution proof is
`outputs/SAOMD-v83-native-proof.json`. These local files are not repository
artifacts. A compact native proof is committed under `analysis/saomd240/`.

Shared battle, completion/Give Up and a second party creation need live
verification. V83 does not implement ended-session cleanup or reward/save
services. The connection hang after a previous attempt remains open; do not
claim that the loading patch also repairs it. Do not replace account teams
or delete a Party model speculatively to recover that route.

## V83 live battle verified; re-entry remained broken

On both clients, party 67872 reached the battle scene after departure at
16:03:08. The logs show separate peer wire IDs and preserved local actors.
At 16:03:51–52 both reached result processing; the same captured formations
were recovered as 5555 formation 1 and 5595 formation 2. Town returned at
16:04:12–13 without a new battle crash in that run. The user explicitly
confirmed: "the quest is playable, and it even reached the end result".
This is a successful shared free-event quest/results run, not proof of
all quest types, drop accounting or persisted server rewards.

The user also confirmed that the host hung on Connecting afterward and
5555 could not create a new party either. Live records after disconnection
show SDK 1/game 9, no actors, empty slots, startPhase 3 on both. Host 5595
also retained the old Party model with status 3. Fresh screenshots show
5595's MULTI selection Connecting and 5555's empty search results. V83
therefore fixes the initial loading barrier in this run, not re-entry.

## V84: guarded retirement and adapter rearming

V84 preserves V83's native image exactly. It changes only the boot script:

- The existing Town-return hook consumes the formation recovery capture as
  V80 did, then retains a separate ended-session proof. It performs no
  session deletion or phase change inside Town initialization.
- Existing Party update/profile hooks ask that proof to retire the old
  session only after Town has returned, with the same authenticated/native
  account, same owner/quest, SDK 1/game 9, phase 3, empty actor vector and
  three empty slots. The original captured formation must still exist,
  be owned and retain the exact six members within the 15-minute bound.
- An existing host model must be the exact captured pointer, owner 1,
  status 3, same quest. Only that ended co-op model is destroyed through
  original dd8968; the guest has no host model. Original c9b2c4 clears
  the ended start phase. No owned characters or formation records are freed.
- The original adapter's one-shot request flag is rearmed after successful
  retirement. The compiled bridge is retired/retracked and the next
  original create/join flow makes the new connection request.
- Directory retirement preserves an already pending new join intent. The
  generic destructor path retains its old behavior. This prevents turning
  a requested join into an unintended new room.
- There are no additional runtime interceptors. In particular V82's
  c9f5e0 hook is absent; V83's compiled loaded-ack redirect remains active.

17 Node harness tests pass, including rejected active/replaced/foreign
sessions, remaining actors/slots, changed teams, unchanged formation/owned
character bytes, no cleanup inside Town initialization, consumed proof,
guest cleanup, adapter rearming, and preservation of a pending next join.
Native execution checks remain the V83 324+32+14+16 cases, as the library
is unchanged. Native cleanup/phase functions are mocked in the Node tests;
live correctness is not established by those tests.

V84 was signed/aligned and installed with app data and per-client base APKs
preserved; nine split names and exact changed split hashes were verified:

- 5555: `afbfc23e4e9e790b0730011086a365c49a82abdc79f3672c15ec7b650c3be951`.
- 5595: `b6ae4b54cad8fa06d31e80af93e3b5c38dfa07ffae35e1865fef43b3be12b529`.

Install proof: local `outputs/SAOMD-v84-install-proof.json`. Fresh continuous
capture filenames still say v83; use the V84 installation markers and current
PID/time. Repeat-party creation/join after completion is pending runtime
verification. Existing recreated-render-thread crashes remain a separate
unresolved issue. No database deployment, account reset, reward grant or
Scout draw was performed as part of these candidates.

## V84 live result: retirement ran, repeat entry still failed

Party 07995 was played on V84. Guest 5555 retired the ended session at
16:20:56.185, reset phase 3 to 0 and rearmed the request flag; host 5595 did
so at 16:20:59.988 and cleared the exact ended host model. Both logged empty
actors/slots, SDK 1/game 9, no Party model and phase 0 afterward. No subsequent
profile-triggered request or private connection followed before the user
reported Connecting forever. Thus model retirement/rearming alone does not
repair re-entry. The user also asked that formation not change to 1.
5595 had current selection 2 but UserInfo formation 1 on return. V85 addresses
the next explicit request route and this mismatch; see COOP_REPEAT_SESSION_V85.md.
