# V87: extend co-op to catalog-validated event selections

23 October 2026. Installed on 5555 and 5595, with nine splits and app data
preserved. Both passed 300 render frames. A different-quest live test is pending.
This is an extension of the V86 checkpoint, not a claim that every quest works.

## Complete catalog audit

The builder reads all **6,096** quest records from the exact four shipped master
tables. Installed APK entries `assets/en/data/{quest,quest_level,quest_condition,
event_quest_2}.bin` were read and hashed on **both clients**. All eight hashes match
the build inputs; this is not an assumed match to a local extraction.

| Classification | Records |
| --- | ---: |
| Master type 3, unique event membership, valid level data, no entry conditions | 4,935 |
| Same event/battle classification with entry conditions | 53 |
| Other master types requiring separate handling | 825 |
| Missing or ambiguous event membership | 283 |

Master type 3 is the same value as the verified free event. Catalog inclusion
does not prove every record is multiplayer, active, visible, or has every battle
asset. The **original MULTI menu, quest admission, readiness checks and asset
loader remain responsible for those decisions**. V87 does not manufacture rooms
for story-only entries or publish every historical event.

All condition-bearing records are excluded from the new local acknowledgement.
That includes access-key requirements, progression checks and condition types not
yet traced. A local success callback cannot stand in for authoritative inventory
validation/consumption. No key is granted, consumed, or bypassed by this change.
Those 53 records need a validated entry service before they can be enabled.
Special types also remain unimplemented; they were not silently mapped to the
ordinary event flow.

## Implementation

- The new catalog policy contains approved quest/difficulty pairs derived from
  pinned source hashes. Duplicate quests, ambiguous levels and invalid data fail
  the build. Packaging independently regenerates the policy and compares it.
- The existing Depart acknowledgement now checks that policy against the actual
  original GameApi level lookup. The host must still be admitted by the original
  game, joined to Photon, in status 3, with matching room/model/identity and all
  present guests ready. One to three players are accepted only **after** original
  admission; no minimum-player requirement is overwritten.
- Formation capture, packet sender mapping, result/Give Up restoration and ended
  session cleanup now cover approved selections. A validated next Create/Join
  may select a different approved quest instead of requiring the ended quest ID.
  Ownership, account, session and team-member equality checks are retained.
- At the single original co-op difficulty setter call `0xc9b640`, the former
  4202021/1-to-2 hardcode is replaced with the original GameApi lookup `0xdd3c48`.
  Its returned quest ID and level byte are checked, then the unchanged protected
  setter receives that actual level. Missing/foreign data falls back to the
  original argument. No shared lookup or setter is hooked.

The native change is confined to the existing 128-byte wrapper region
`0x21c2a00..0x21c2a80`. Game size remains 40,330,504 bytes. UID readers, loaded
acknowledgement, UI guard and compiled JNI bridge remain byte-identical. V87 adds
no runtime interceptors. Both V86 base APKs, Java gateways, renderer diagnostics,
account mapping and selected-formation preference code remain unchanged.

There are no database deployments, account resets, inventory grants, Scout draws,
formation member changes or reward grants. Persistent quest rewards/drops and
progression are still not implemented by this local connection extension.

## Validation

21 targeted Node checks pass, including every approved catalog pair, denied
key/story/unknown selections, ready rosters, one/three-player acknowledgement
after original admission, cross-account rejection, formation persistence and
the actual lifecycle hooks on **4022008**, rather than just 4202021. The lifecycle
fixture also switches its next request back to a different approved quest.

9,878 actual ARM64 wrapper cases pass across two load bases, covering every
approved quest's level, missing mapping, null lookup, wrong returned quest and
zero difficulty. Stack, callee-saved registers, original return address, Party and
account memory are preserved. API/lookup targets are stubbed for this emulator
test, so it proves wrapper ABI/selection behavior, not live quest play.

Both packaged boot scripts pass syntax checking. Alignment and v1/v2/v3 signing
verify with the existing certificate. Device hashes match signed artifacts;
both bases match V86 and all nine split names remain present.

| Artifact | SHA-256 |
| --- | --- |
| Shared game native | `16a644657ea2f563145cc84427fdef892720b61f034413e02d61ed23e03de3c6` |
| 5555 signed ARM64 split | `ba7a2e820c3bacf73b3e93b0d1be6192ce622e6190f5d328338d0d9e3f88fc03` |
| 5595 signed ARM64 split | `3466bdbca114d16904e6b6329d47596e29a8878d364374ea581cbdd18afb7e05` |

5555 PID 21715 passed frame 300 at 19:22:04.884; 5595 PID 3528 passed at
19:22:05.303. These are startup checks, not new-quest battle tests.

Workspace evidence: `outputs/SAOMD-v87-quest-catalog.json`,
`outputs/SAOMD-v87-native-level-tests.json`,
`outputs/SAOMD-v87-installed-catalog-proof.json`,
`outputs/SAOMD-v87-install-proof.json`.
The continuing live captures still use `outputs/SAOMD-v86-live-{5555,5595}.log`;
filter by current PID and V87 installation events.

Next: verify another free event through both clients' loading, play, results and
return; then test representative difficulty tiers and three actual clients.
Conditional/special quests need additional work; do not describe this build as
"all quests restored" or treat the catalog count as a live compatibility count.


## Second-event live test: 4233025

The user tested **Special Equipment Creation Event: ALO Asuna (Master +1)** and
reports it is working well, with an intermittent crash on a device. Party 78242
had 5595 host PID 4264 and 5555 guest PID 22286. Original lookup returned catalog
difficulty 2 for native difficulty 1; this pair is in the approved catalog and has
no entry condition rows.

At 19:28:45.423 the admitted two-player host received the local departure
acknowledgement. Both lifecycle captures ran, retaining formation 1 on 5555 and
formation 2 on 5595. At 19:33:19.320 host 5595 returned through Town and recovered
formation 2; at 19:33:25.997 it retired the ended session. A new request was
released at 19:33:28.626, and **party 90571** was advertised at 19:33:31.341, still
in PID 4264. This is a live second-event Depart/Town-return/repeat-host checkpoint.
It does not independently prove the result screen, persistent drops or rewards.

Guest 5555's Town return at 19:34:10.159 rejected its retained-formation proof
because Context quest had become 0 (same account/API and owned team still matched).
Do not weaken that same-session guard merely to claim complete guest cleanup.

Later native null+8/Houdini crashes remain recorded: 5595 PID 4264 at
19:35:37.029, TID 5202 named GLThread 292; and 5555's subsequent PID 23008 at
19:35:41.440, TID 24992 named GLThread 498. Both were reopened and publishing
Town snapshots as PIDs 5235/25016 at 19:36. The user's laptop-load explanation is
unverified. No further hooks or game changes were made in response to this report.

Keep V87's working selection/connection paths while preserving these failures as
unresolved evidence. Other catalog entries are candidates, not individually
verified. Conditional/special entry services and authoritative rewards remain
unfinished.
