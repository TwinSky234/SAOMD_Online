# Private rank reconstruction, 31 October 2026

The user authorized an approximate player-rank curve on31October2026. This
supersedes verified-only requirements for rank thresholds only. It does not
authorize invented character-EXP sharing, random-drop selection, key payers,
enemy identities or floor layouts. No recovered table supports a numerical
claim that this curve is close to official SAOMD thresholds.

`private-rank-estimate-v1` uses explicit EXP-to-next-rank design anchors:

| Current rank | EXP to next |
| --- | ---: |
| 1 | 90 |
| 10 | 900 |
| 50 | 6,000 |
| 100 | 18,000 |
| 200 | 55,000 |
| 254 | 85,000 |
| 255 | Capped; no next rank |

Intermediate costs interpolate linearly and round upward to10EXP. Early ranks
are reachable within a few original early quests; later ranks take progressively
more clears. These are private design choices, not recovered historical facts.
All254 transitions are strictly increasing. A revision must migrate existing
policy state explicitly; changing anchors silently is prohibited.

The core preserves the existing rank and existing rank_exp verbatim as a legacy
value. New EXP starts a separate versioned counter at the current rank. Existing
rank_exp is not reinterpreted because its original cumulative/per-rank meaning
is unverified. No account is downgraded or reset. Character level, abilities,
party capacity, formations and selected party remain outside this policy.

`rank_awards.mjs` is a transaction-oriented server core. The `saomd-rank`
service authenticates the existing account token and supplies a hash-pinned
original quest-level amount. It locks the player, validates run ownership and
atomically saves rank state with an immutable receipt. Network retries reuse
the receipt; a genuine second run can earn again. First-clear callbacks alone
are not run identities. Failure and Give Up produce zero-award receipts without
enrolling/updating rank state. Main-story entry checks use the selected
difficulty's original appearance record.

The November 4 iOS candidate journals each original quest/start locally, then
matches the original save and result callbacks. Pending receipts survive an
app restart. It projects the original result's past/after rank fields instead
of the offline driver's fixed rank 255, and checkpoints the current owned
profile without changing its inventory or formation. Deployment creates no
progression rows and does not backfill earlier runs.

Local Node tests cover all transition boundaries, cap, EXP overflow, old rank/EXP
preservation, retry identity, repeated quest runs, membership, malformed client
amounts and rollback. Native host tests cover journal recovery and rank-only
result projection; physical iPhone quest completion remains a separate test.
This policy adds no unverified rank-up capacity rewards or character EXP rules.

The original encounter export separately recovers stage→enemy→drop references,
event quest links, banner paths and floor rewards. Its1,423 positive-floor stages
are not automatically1,423 FCE encounters: event classification and runtime
availability must be verified. Raw boss/spawn enums and drop-rate numbers retain
their original values without assigning unsupported probability semantics.
Fifteen missing drop references stay unresolved. Original game IDs remain
separate from the community research package's Fanadata IDs.
