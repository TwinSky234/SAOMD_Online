# Recovered item and progression masters

The supplied iOS archive contains 735 item definitions and 2,810 equipment
definitions: 1,620 weapons, 662 armor entries and 528 accessories. Rarity variants
and evolution stages have separate original IDs; these counts are definitions,
not distinct named weapon families. It also contains 955 character definitions,
1,709 active skills, 1,435 passive skills and 1,256 slot-skill groups.

`tools/export_ios_progression_catalog.py` decodes 33 source tables without
reading a device, account, token or save. The output includes level caps,
strengthening prices/materials, equipment evolution links/prices, character
boards/costs, slot-skill costs, exchange entries, difficulty-specific enemy/drop
references and reward-box definitions. It writes searchable item/equipment CSVs
beside the full JSON. Recovery never grants ownership or activates an event.

The checked-in recovery report records every original source hash. All 29 of
these tables also present in the recovered Android asset directory match iOS
byte for byte. Four additional tables came from iOS: character levels, equipment
exchange, limit-break growth nodes and limit-break item amount rates. This
comparison does not prove that every asset in every historical server event is
available.

## Missing references and rules

The supplied data references 15 absent drop IDs, eight absent reward groups,
two absent equipment reward definitions, one absent equipment evolution target
and 13 absent passive skills. Exact IDs are in the report. All material IDs used
by recovered strengthening, ordinary ability-board and slot-skill costs exist.
All active skills referenced by the recovered character/slot tables exist.
Missing definitions must remain unresolved; another weapon or skill is not a
valid substitute.

Master data alone does not establish every original server rule. In particular,
the equipment evolution material-count rule, level-dependent sale pricing and
some ability-effect enum mappings still require verification against the native
code before a purchase, sale or unlock is enabled.

The user authorized reconstructed character EXP sharing and difficulty-scoped
chest rolls. The pure `gameplay_economy.mjs` planners retain original numeric
amounts, level costs and material IDs. Chest policy `private-gameplay-v1` rolls
each defeated difficulty-matching enemy's drop bucket categorically, preserving
original weights with a 10,000 denominator (or their sum if larger). Remaining
weight gives no reward. This is a reconstruction, not a recovered official
server algorithm. Callers must freeze choices and atomically save an owner/run
receipt before delivery; calling the planner again is not retry recovery.
The EXP planner treats each level table entry's `max_exp` as the cost to enter
that level; this interpretation still needs comparison with the original live
level-up flow before it is described as verified official behavior.

## Native verification and release boundary

The original offline equipment sell, strengthen and evolve drivers at `1d8e78`,
`1d8e7c` and `1d8e80` are empty returns. Recovering their definitions therefore
does not by itself make these actions function.

`tools/verify_ios_gameplay_cells.py` executes the original ARM64 code with the
actual supplied masters in synthetic memory. It verifies protected level/EXP
updates through `28680`, followed by the original stat recalculators, preserving
character identity, saved metadata, skill levels and ability cells. It also
executes resource parser `5b549c` and consumer `409d80`, constructing original
item/equipment objects and preserving the selected formation value. No phone or
account is accessed. This is CPU verification, not an iPhone end-to-end test.

Eighteen Node tests cover EXP boundaries/caps, upgrade costs/material shortages,
ability parents/level requirements, difficulty/death-scoped chests, malformed
master references and preservation of input formation/assignment data.

## Connected gameplay paths

The iOS runtime now connects completed owned quest-run receipts to original
quest EXP/Col, deployed-character level/stat updates, and defeated-enemy chest
tables for that quest difficulty. Supported chest contents are original items,
equipment and diamonds. Unknown masters, ambiguous enemy/stage identities and
unsupported reward types are recorded as unresolved and never fabricated.
This does not grant previous quests' rewards or alter any selected formation.

Material strengthening uses the original level-by-level equipment prices and
material groups, including weapons, armor and accessories with recovered rows.
The native callback consumes absolute remaining materials and a zero Col delta
after authoritative settlement, avoiding a second charge. CPU verification now
also executes that original consumer at `406d40`, checks its success callback,
new equipment level, remaining item amount and unchanged already-paid Col.

`saomd-gameplay` is deployed with opaque registered-player authentication. It
locks the owning player and atomically commits growth, balances, equipment and
one immutable receipt. Private per-run HMAC randomness freezes chest choices
across rollback/retries; an acknowledged receipt never applies again. Native
request journals, complete profile checkpoints and startup projection cover
lost HTTP replies and restart recovery. A cancelled, uncommitted strengthening
request is recorded as an acknowledged tombstone: a late retry cannot charge
it, and an already-committed upgrade cannot be cancelled.

The migration adds private wallet/growth/receipt tables, expands the existing
equipment ledger to retain original/quest items and reserves retired IDs. It
does not reset accounts or backfill levels, balances, ownership or clears.
Schema checks ran within `BEGIN`/`ROLLBACK`; all three new gameplay tables
remained empty afterward. Missing/invalid credentials return HTTP 401.

Test 50 (`60955`) is packaged as a 16,640,072-byte thin IPA, SHA256
`6c99903aedb1dfef627ca621eb82952c0a9c86f435afefbb8528e5cea57f59c0`.
Apple build `41701960839` passed the full suite, including 44 gameplay projection
assertions. The actual compiled reader and trampolines passed 138 cases each
for the 69-hook image. ZIP comparison verified only Info.plist, QAGL and the
bridge changed from Test 49; the same bundle and resource cache are retained.
No reset flag is present. See `IOS_GAMEPLAY_BUILD_TEST50.json` for release proof.

Install over the existing app with the same signing account. Complete an easy
quest, inspect character EXP/level and Col, restart and inspect persistence,
then strengthen one owned weapon/armor with sufficient original materials.
Do not reset or replace the selected formation for this check.

Test 49 remains the last device-tested rank build until the new IPA is tested.
The new paths have server transaction tests and original ARM64 CPU checks;
an Apple build and physical quest/upgrade check are separate release gates.
Selling prices, equipment evolution recipes, skill/ability effect mappings and
limit-break caps are not yet enabled by this integration. Recovered catalogue
coverage alone is not evidence that these additional operations work in game.

## Test 50 live recovery correction

The first phone run exposed a stale native diamond balance in the frozen quest
request. Credit-only quest settlement now keeps the locked authoritative server
balance and adds only its own chest delta. Spending/strengthening still require
their existing balance checks. Acknowledged quest retries may carry the now-grown
native checkpoint only when owner, operation and complete frozen run selection
match; they return the original receipt without another roll or balance update.
Unacknowledged retries still require the exact original request.

The server-only correction is deployed as `saomd-gameplay` version 5 and works
with the installed Test 50 IPA. Live phone readback confirmed both queued quest
receipts acknowledged, no pending request, saved character growth/Col/materials,
the authoritative wallet retained, and the same selected-formation fingerprint.
No save reset, manual reward grant, formation rewrite or replacement IPA was
used for recovery. Strengthening and further quest repetition remain separate
physical test cases; this observation does not verify evolution or skill unlocks.

## Reproduce

Run the exporter with the supplied `SAO MD v8.ipa`, `--out` pointing to a new JSON
path, and optionally `--compare-assets` pointing to recovered Android masters.
It refuses to overwrite existing recovery artifacts. The generated JSON's
SHA256 for this recovery is
`3c39aed31a16050a10ee903848f57890b8b5082304cb87ab4df55c6d173f59ab`.
The source executable SHA256 used by the CPU check is
`30e8c558f98cb9aa59d932324c10f21e8349ecc051e716edbc0d7820f7dd1d3e`.

Run the planner checks with
`node --test supabase/functions/_shared/gameplay_economy.test.mjs`.
