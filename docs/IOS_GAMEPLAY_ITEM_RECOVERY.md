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

Five Node tests cover EXP boundaries/caps, upgrade costs/material shortages,
ability parents/level requirements, difficulty/death-scoped chests, malformed
master references and preservation of input formation/assignment data.

These recovery tools and planners are preparation for the next gameplay
integration. They do not install new runtime hooks, deploy an earning endpoint,
change live inventory, migrate player levels or modify any saved formation.
Test 49 remains the last device-tested rank build. Native delivery/checkpoint
recovery must be connected before backend character levels are changed, so a
crash between settlement and local save cannot block the next startup.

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
