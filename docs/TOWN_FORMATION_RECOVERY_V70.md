# Town recovery after the departure test - 20 October 2026

## V73 correction - 21 October 2026

The user reported that V72 selected the wrong team and Member Selection crashed.
They explicitly identified formation 2 as the intended party. Town entry in V72
was a limited recovery, not acceptance of its formation 1 fallback or Member
Selection stability. The fresh PID 4276 capture has no native-fatal record yet;
the reported Member Selection fault remains unlocalized.

V73 removes the implicit fallback 1. Recovery accepts a valid current selection
or an explicitly configured user-confirmed formation, still requiring native
ownership and an existing owned leader. Valid selections are left untouched.
The builder option `--town-recovery-formation 2` is used for 5595 only. Without
that option no arbitrary numbered fallback is chosen. This is an installation
recovery option, not account synchronization or a general original-login fix.
It does not overwrite any formation members, inventory or backend state.

5595 V73 signed split SHA-256:
`c31afb45626b3a86b5018c0221a17c6dd5339ed3d1be8bf8f25b3489470a8d3f`.
Alignment and v1/v2/v3 signatures passed; PID 7504 reached frame 300.
Ten relevant recovery/profile/identity JS tests pass. Live formation 2 and
Member Selection verification are pending. 5555 remains on V72; do not install
5595's formation-specific artifact there without confirming its intended team.
Depart acknowledgement remains disabled.

## Historical V72 installation

V72 is installed on both 5595 and 5555 with existing bases/app data preserved. Signed split
SHA-256: `5159f5f557db11c40dd2c2f597c177594e4de9cfc1342d9b73b71e7cdc77cd72`.
Alignment and v1/v2/v3 signatures passed. PID 20274 reached frame 300.
The user confirmed Town opened on 5595. At 12:03:43 PID 20274 logged
requested/current 0, available [1,2,3,4,5], recovered 1, followed by the
owned-selection repair. The same process continued publishing correctly
translated Town snapshots through 12:04:12; no native-fatal event is recorded
for that PID in the captured log. This verifies this recovery attempt, not
all future launches or multiplayer battles. 5555 startup passed; Town is pending.
The current 48-check targeted JS suite passes.

**The V69 local Depart acknowledgement is disabled by default in source and
is not enabled in V70–V72. Do not repeat Depart tests yet.**

V70 failed: recovery required scene-ready identity during Town construction,
producing `Native scene identity not ready`. V71 removed that circular dependency
but still crashed: PID 18184 at 11:45:24 reported requested/current selection 0,
available formations [1,2,3,4,5], and no recovery. Its fallback 100 was absent.
V72 uses existing first saved formation 1, with the same ownership/leader checks.
Three focused recovery tests pass, including the installed hook with scene
identity unavailable; these are synthetic checks, not live Town proof.

## Evidence

V69 room 07837 reached original start phase 3 on host and guest after the
local acknowledgement at 11:32:50. The user saw loading followed by a crash.
Guest 5555 PID 9908 crashed at 11:32:56: original game PC d24400, LR d243e4,
frames c33d90/c2c9b0/c24a4c. This dereferences a missing quest-level lookup result.
The original event catalog contains only difficulty 2 for quest 4202021, while
the room's native selection was 1. A context/catalog conversion issue is a
working hypothesis; no runtime protected-difficulty readback or fix is claimed.

5595 then repeatedly crashed during Town construction at e835e8. That code
reads UserInfo+90 as a formation ID, calls central lookup ddac2c, and immediately
reads returned record+10. The null return caused a fault at address 10.
Rolling 5595 back to V67 preserved data but reproduced the same failure at
11:37:01/PID 14277. Do not describe V67 rollback as a demonstrated recovery.

## Bounded recovery

The profile adapter now observes the large original Town actor routine e835a8.
It leaves an existing valid selection untouched. If the selected ID has no
record, it checks native local owner 1, scans bounded
native formation/owned-character vectors, and prefers the current native
selection, then existing first saved formation 1. A candidate must exist
exactly once, belong to local owner 1, and contain a leader found exactly once
in that owner's existing native character vector. The original get100 code
ddad40..ddad4c confirms formation owner at +8 and its special ID 100;
that special ID is absent from this account and is not the recovery fallback.

Only the missing in-process UserInfo+90 selection is repaired. No new formation
or character is allocated, no inventory/UID is rewritten, no backend call is
made and no native save API is invoked. Invalid/ambiguous/foreign candidates
are rejected. Logs report requested/current/available/recovered formation IDs
without credentials. This is not a diagnosis of why the saved selection became
invalid, and does not prove repeated-launch or multiplayer stability.

Shared quests, quest-load context conversion, full profiles, authoritative run
authorization and rewards remain unfinished. Keep the known rendering-thread
null/+8 recreation fault separate from this Town formation null/+10 failure.
