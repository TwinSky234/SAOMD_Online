# V88 backend foundation: keys, drops and progression

23 October 2026. **V87 remains installed on both BlueStacks clients.** No APK was
changed, no formation selector/member was changed, and no live key/reward/progress
write was submitted in this work. This milestone is not full online restoration.

## Deployed component

New isolated Edge Function `saomd-quest-runs`, version 1, is active on project
`dwttylsjxqgpukszxayf`. Only health and authenticated **read-only preflight** exist.
It does not replace `saomd-api`, `saomd-coop`, Scout, Shop or the native bridge.

- `GET /health`: HTTP 200, `mutations_enabled:false`.
- `GET /preflight?quest_id=4750001&difficulty=2`: HTTP 401 without authentication;
  a syntactically valid but unknown synthetic bearer also returns 401.
- `/start`: HTTP 404. Prepare/enroll/complete/cancel are likewise not HTTP routes.
- The deployed file graph excludes `repository.mjs`. The candidate mutating SQL
  schema was tested locally only and **was not applied to Supabase**.

The request uses the existing custom registered-account token format. Server-side
SHA-256 lookup determines the account; callers cannot supply a player ID. Key
balances are bound to that account. Errors do not echo tokens or SQL details.
The source and current Deno type check pass. Authenticated success is covered in
handler tests; no live user's bearer was extracted to probe the deployed endpoint.

The exact snapshot query was also executed read-only against the hosted database
using an absent all-zero account UUID. It returned the actual public 4750001
master, one difficulty, one Access Key condition and no player items. This is
saved as a public regression fixture without account information.

## Transaction engine, not yet routed or enabled

`supabase/experimental/quest_runs_v88.sql` and the candidate repository provide:

1. An idempotent run identity, immutable server-owned quest/reward manifest, and a
   unique active run per room/session. Participants come from the live directory.
2. Per-account enrollment of an owned formation snapshot. It is a record, never
   a replacement for the selected formation or `player_party_slots`.
3. Atomic start with matching live host/session/roster, all enrollments present,
   stable player/item lock ordering, and conditional nonnegative key deductions.
   One short payer rolls the entire transaction back; retries do not charge twice.
4. Per-participant success/Give Up/failure receipts. Duplicate success does not
   duplicate item rewards or clear counts. Altered retries, foreign participants,
   stale sessions and client-supplied reward fields are rejected.
5. Pending-native reward journals and separate per-quest/difficulty clear counts
   and best duration. Give Up/failure does not grant rewards or record a clear.
   Unused preparations can be cancelled without a charge or a fabricated refund.

This engine is not a combat authority. Native completion evidence, delivery
acknowledgement, real client enrollment/start handoff, host/guest disconnection
rules and result parsing still need integration. Gold/rank/character EXP are
recorded in the candidate grant journal; they are **not** credited to existing
player wallets/levels. Equipment, event points, first-clear awards and story
prerequisite projection need additional handlers. Do not report a pending journal
as native delivery or a successful game reward test.

The repository has no writes to character inventory, existing wallets, party
slots, formation revision, favorite, or selected-formation preferences. Candidate
SQL enables RLS and revokes public/anon/authenticated access to every new table.
No new grants/policies were applied to the hosted database.

## Original data recovered

The hosted database contains 1,532 drop records and 15,616 reward-group/content
records. Fixed level rewards have explicit gold, rank EXP and character EXP.
For example, 4750001/difficulty 2 gives master values 1908 gold, 60 rank EXP and
228 character EXP. These are source values, not amounts granted this session.

The original stage master can be partially decoded using established fields:
its quest vector is root field **1**, not field 0. Full generic schema decoding
fails on unresolved nested fields; the new bounded audit does not guess them.
It traces **4,829** stage-quest entries to enemy/drop/reward-group IDs and finds
**15 unresolved drop IDs**. Encounter reward types include items (1), equipment
(2), gold (4), and event points (9); native delivery cannot treat them all as items.

Concrete links:

| Quest | First stage | Enemy | Drop ID |
| --- | --- | --- | --- |
| Graced by Goddesses, 4202021 | 420202101 | 2100202 | 4202001 |
| ALO Asuna equipment Master +1, 4233025 | 423302501 | 1220173 | 8056005 |
| Illfang key quest, 4750001 | 475000101 | 1040369 | 0 |

ALO Asuna's drop group includes reward group 6805604 -> item 13001 x15 with raw
rate 10000, plus material groups with other raw rates. Those links are verified;
the denominator, independent-versus-grouped rolls, and other raw field semantics
have not been established as original server behavior. The audit retains raw
fields and does not roll/grant them automatically.

There are **19** type-15 key condition records, all observed scope 5. Seventeen
have positive amounts; two (4751001/4751002) have amount 0. A related quest warning
mentions using keys to raise boss level. Zero is not established to mean free or
consume-all. Who pays in co-op and the original consumption/refund moment are
also unverified. The plan compiler reports these blockers instead of guessing.

## Validation and limits

Six transactional PostgreSQL-WASM tests, four preflight/HTTP tests and six retained
formation tests pass (**16 total**). They use synthetic accounts and explicit
synthetic reward/key evidence, not live users. Real transactions cover rollback,
retries, session/roster checks, unowned formations, no reward on Give Up, and exact
preservation of party/member/character/wallet rows. PGlite queues requests through
one engine: this does not prove multi-connection server locking under contention.

Reproduce backend tests with `npm ci --prefix tools/quest-run-tests` followed by
`npm test --prefix tools/quest-run-tests`. The dependency and lockfile pin
`@electric-sql/pglite` 0.5.11. Deno 2.9.6 checks the deployed preflight with
postgres.js pinned at 3.4.9.

Supabase changelog/RLS/locking guidance was reviewed. Current relevant changelog
pages cover TLS cipher deprecation and Postgres upgrade changes; this work does
not upgrade the server or relax transport/security. Hosted advisors reported
existing informational "RLS enabled, no policy" entries, consistent with the
private service-owned tables; no unrelated permission changes were made.

Workspace evidence: `outputs/SAOMD-v88-loot-audit.json`,
`outputs/SAOMD-v88-preflight-live-proof.json` and the public key fixture in tests.

## Access Key earning sources — follow-up

The user correctly pointed out that rates are present in the drop tables and
Access Keys can be earned. This is not approval to invent host-payer or
independent-roll rules. Continue recovering those semantics rather than treating
a preference question as a prerequisite to read-only investigation.

`tools/audit_access_key_sources_v88.py` now traces the bundled **build555** masters
directly, without database/account/device writes. This does not certify an exact
2.4.0 event schedule. Its source hashes for mission, event-point and reward-content
match the hosted imported source hashes.

- **20 distinct quests / 132 enemy-drop row references** lead to key rewards.
  Repeated enemies and rows are retained, not misreported as 132 unique quests.
  Reward groups 6510401/2/3 give items 50001/2/3 respectively, one key each.
  Example: quest 4001121, "Once Per Day Only: Monday Defense", has all three key
  links. Other sources include daily EX quests and watermelon event quests.
- **77 distinct missions** award keys 50001–50004. Some mission reward bundles
  contain several keys, producing 81 mission/key pairs in the database join.
  Example: mission 903807 awards item 50004 x1 through group 940223. Its original
  mission text requires smashing all watermelons three times in the specified
  Hot as Hell quest; its type 65 and condition expression `2150043,3` are retained,
  not converted into an unconditional grant.
- **13 event-point milestones** award keys. Event 422601, for example, awards
  item 50001 x1 at both 24,000 and 38,000 points. These are separate thresholds
  sharing one reward group, so a future claim ledger must identify the milestone,
  not deduplicate solely by reward-group ID. Event 703401 also has key milestones.
- Item **50005** exists in reward groups, but this audit found no link from these
  stage/enemy, mission or event-point tables. This is an unresolved acquisition
  path, not proof the key was impossible to earn. Other source types remain to
  inspect.

Raw key drop rates include 33, 166, 200, 400, 800, 1600 and 10000. Keep those exact
values, slot numbers, row indices and unresolved fields. Their presence proves a
rate table exists; it does not establish denominator, grouped selection, spawn
rules, individual/shared co-op loot, or a live reward-delivery implementation.
Mission eligibility, historical availability and event-point accumulation also
need integration before claims are enabled.

Four actual-master regression tests pass: daily key linkage, distinct thresholds
sharing a reward group, conditional mission reward linkage, and unresolved key
50005 without guessed rolls/grants. Run:
`python -m unittest discover -s tests -p test_access_key_sources_v88.py -v`.
Full evidence is written by the audit to
`outputs/SAOMD-v88-access-key-sources.json` in the parent workspace.

Only read-only preflight is live. Key consumption, random drops, native reward
delivery and event progression remain unfinished. V87 clients, selected
formations and party members remain unchanged.
