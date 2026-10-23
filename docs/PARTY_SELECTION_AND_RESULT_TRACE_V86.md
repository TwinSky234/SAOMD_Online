# V86: retain explicit formation selection; locate result-transition crash

23 October 2026, Singapore time. Installed on both authorized test clients;
startup passed. The user confirms formation 2 remains selected after reopening;
a result-transition replay is pending.

## What V85 actually proved

The user reports that 5595 returns to formation 1 despite selecting formation 2,
and that results now crash. In party 17499, V85 captured formation **1 on both
clients at Depart**, so a return-only capture cannot retain the user's earlier
choice of 2. This is a login/reload persistence problem as well as a return problem.

Both processes died before the original result recovery callback:

| Client | PID | Time | Failing thread |
| --- | --- | --- | --- |
| 5595 | 8373 | 16:43:04.984 | GLThread 230, TID 8929 |
| 5555 | 22910 | 16:43:05.062 | GLThread 414, TID 23496 |

Both report SIGSEGV at address 0x8 inside Houdini on newly created GL threads.
This does **not** identify a missing database field or establish which hook or
JNI call caused the fault. Neither process reached the new V85 repeat-session
path in this run; it remains unverified.

The isolated native test was extended to call the same registered render method
600 times across twelve sequential Java threads. Both clients returned
`JNI_12_THREADS_600_FRAMES_RESULT=0` (5595 16:51:50.737;
5555 16:51:51.306). This tests JNI registration/forwarding only. It does not run
the game's GL surface, Frida interception, scenes, account, or Photon flow.

## Selection change

The original API at `0xddc688` sends `user/current-party`. Its sole direct native
caller at `0xcd30d4` follows the formation UI's original protected-context setter
at `0xcd30c4`. V86 intercepts the large API function and accepts a choice only
from return address `0xcd30d8`, matching the already-selected owned formation.
Login/default reconstruction cannot write the preference through this hook.

The preference is scoped to the validated authenticated numeric mapping,
`selected-party-<wire>.json`, under the app's existing external files directory.
It contains only version, mapped numeric identity and formation ID. It contains
no token. Before Town's first original local actor constructor (`0xe835a8`), the
existing hook delegates restoration to this module. The native identity export
is available before Town-ready publication, avoiding a circular scene gate.

5595 alone has a one-time seed of formation 2, based on the user's explicit
correction. 5555 has no guessed seed. Subsequent explicit UI selections replace
the preference. A malformed or foreign-account file is preserved and rejected.
The chosen formation and all nonzero member IDs must exist and belong to native
inventory owner 1 before either selector is changed.

Only UserInfo's selection at `+0x90` and the original protected selection setter
are used. Formation members, character records, inventory identity, backend
account data, wallet and rewards are untouched. This local persistence does not
claim cross-device database synchronization.

## Result-crash diagnostics

Both port-specific base APKs retain all original contents except `classes.dex`.
That DEX adds Java stack logging for renderer construction, surface attach/detach,
surface initialization, pause/resume, and the first draw on each rendering thread.
Original native declarations and superclass calls remain in place. This will
distinguish Cocos surface recreation from other GL threads in the crash trace.
It is diagnostic instrumentation, **not a result-crash fix**.

The ARM split changes only the boot script. Native game and compiled JNI bridge
images are unchanged. V85's bounded repeat-session implementation remains in
place. The test update preserves all nine split names and app data.

## Validation and installed artifacts

17 targeted Node checks passed across V86 selection, V85 lifecycle and V63
identity/directory tests. They cover reload persistence, later choices, account
separation, invalid ownership, malformed files and preserving member records.
Both packaged scripts pass Node syntax checking. Native opcode pins match the
actual ELF. Both bases were decoded separately because their main DEX differs;
neither client's Java gateway was copied over the other's.

Both packages passed alignment and v1/v2/v3 signature verification with the
existing certificate. Device hashes match local signed artifacts. Both clients
registered the V86 module and passed 300 render frames:
5555 PID 23891 at 17:12:03.963; 5595 PID 9735 at 17:12:03.956.

| Client | Artifact | SHA-256 |
| --- | --- | --- |
| 5555 | V86 base | `96219add9a8a1d2fbe1f45385a2db813ead3d19e69911b0abee5ace09a62f6d2` |
| 5555 | V86 ARM64 | `8419e789241c4ac753d562c1f0052e1912904ca2785428ed8a8663d94b880df6` |
| 5595 | V86 base | `2853b25000d241c2459369d752c5466ebfadafe9fbc83d1120fff0e70c29e72c` |
| 5595 | V86 ARM64 | `afc81b592b7e0b44e4da307df5930d67826a53e3eb7b628e93ddc56a45d9d8fd` |

Game native SHA-256 remains
`fdd3d57df6d6a0d09b30a3b35becb86f53a005c9a459205889aa6999acac89a0`.
Install proof: workspace `outputs/SAOMD-v86-install-proof.json`.
Live logs: workspace `outputs/SAOMD-v86-live-{5555,5595}.log`.
Filter by current PID: buffers also contain earlier builds' events.

Follow-up: the user confirms 5595 retains formation 2 after reopening. The live
trace at 18:56:23.836 seeds its account-scoped confirmed choice 2; at
18:56:23.889 it restores both selectors from 0 to 2 without member changes.
Town then connects successfully and publishes local character 20/master 226010.
The captured process PID remains 9735, so this log proves scene initialization
and live restoration; a fresh-process persistence result is user-reported, not
independently demonstrated by a changed PID.

Next: replay the free-event result transition with Java/native thread diagnostics.
Do not claim the result crash, repeat-party flow or persistent rewards are fixed.


## Live completion and repeat-entry checkpoint, 19:05

V86 remains installed unchanged. No speculative renderer/native-thread repair was
added after the first failure.

First run: party 20534, 5595 host PID 9735, 5555 guest PID 17708. At
19:00:57.257 guest 5555 died with SIGSEGV/null+8 on TID 18322, named GLThread
456. No Cocos Java renderer lifecycle event was logged on that thread before the
fault. This does not prove it was a recreated Java render thread: native workers
can inherit a parent thread's name. The prior wording "new GL thread" describes
the reported name, not a proven surface lifecycle. Host 5595 reached original
result recovery at 19:00:57.357 and restored formation 2.

Host 5595 then retired its ended session, accepted the next frame request at
19:01:44.012 and opened party 80715 at SDK joined state 15 without restarting.
The user confirmed repeat entry no longer remained connecting.

The guest was reopened as PID 18352. Roles were reversed for party **98338**:
5555 hosted, and the still-running 5595 PID 9735 joined as actor 2, slot 2. Both
clients' rosters contain the distinct mapped accounts. Depart captured formation
1 on 5555 at 19:04:40.770 and formation 2 on 5595 at 19:04:41.171. Original result
recovery then executed on **both** clients:

- 5555 PID 18352, 19:05:22.745: missing selectors 0/0 restored to formation 1.
- 5595 PID 9735, 19:05:22.918: missing selectors 0/0 restored to formation 2.

Both PIDs remain alive after these callbacks. The user reports the later run did
not crash and both can join without the earlier connection stall. This is live
evidence of role reversal, same-process repeat entry on 5595, and both result
callbacks completing in the later run. It is not proof of indefinitely repeated
sessions on every client, authoritative reward persistence, all quest support, or
the cause/fix of the earlier intermittent native crash. The user's suggestion
that laptop load caused it remains an unverified hypothesis.

Keep the working V86 formation/connection paths. Preserve the first crash evidence
for a recurrence rather than adding a speculative hook or resetting account data.
