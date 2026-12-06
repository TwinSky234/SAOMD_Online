# All supplied Scout assets and step-up support

## Asset installation (v5)

`tools/Install-AllScoutAssets.ps1 -Adb <Google adb.exe>` opens a picker: select BOTH original Extracted2 and Extracted3 ZIPs together. The Python installer checks all 1,665 PNG sizes and SHA-256 values before invoking ADB. It preserves paths under the app's external `files/historical-assets/images/` directory. No APK, app save, or backend inventory is replaced. Installation takes a few minutes; keep both files together selected in the dialog. Re-running safely replaces the same source images.

The installed catalogue contains 546 character Scout layouts and 257 weapon Scout layouts. All other supplied images (including announcements and medal pictures) are installed too. This does not prove complete historical coverage or recover draw pools.

`tools/Run-BannerPreview.ps1 -Adb <Google adb.exe> -ArtPage 1` previews 12 character layouts. Pages 1–46 cover all 546 files; the final page has six. Page 0 retains the three verified v4 pilot pages. Every page remains a no-draw art preview. Weapon artwork is installed and indexed, but weapon Scout protocol/owned-weapon hydration is not enabled. Loading all layouts into one native screen has not been tested, so browsing is bounded.

## Hosted step-up contract

`GET /v1/banners/{id}/step-up` returns the player's next sequence, displayed step, revision, exact batch price, pull count, normal slot rates, guarantee slot rates, and guaranteed slot count. A draw POST supplies `expected_sequence`, `rules_revision`, and `expected_cost` alongside the existing banner ID, count and durable request key. Changed/stale quotes are rejected without charging.

Rules must explicitly supply each step's integer cost, count, complete character weights, guarantee subset/count (or null), repeat-from step (or null), provenance and sources. Guaranteed slots replace the final normal slots, not additional rewards. The sampler uses the step's explicit weights; rarity rate multipliers must first be resolved into full absolute weights. There is no inference of price rounding, full pools, rates or recurrence from artwork.

The existing player lock serializes transactions; completed progression is counted from committed draw rows for that player/banner. Response, wallet, inventory and ledger are written in one transaction. Retry keys replay their original result even after the sequence completes. A banner configuration must be immutable after activation; use a new ID for a changed version. The Python development API rejects step-up banners; execution is implemented in the hosted Edge API.

## Historical recovery status

No historical step-up banner is activated by this change. The working personal equal-weight Scout is unchanged. A screenshot is evidence for the text it displays, not a complete rules table.

For `21091_scout_top_s.png`, visible evidence is: 11x only; step 1 50% off; step 3 costs 200 and advertises six-star rate x1.5; step 5 guarantees one or more six-stars; after step 5 six-star rate x2. The undiscounted price, exact base/off-banner rates, rounding, and guaranteed-slot distribution are not fully established. Those unknowns prevent accurate activation. The picture is a Comeback variant, so original-release rules cannot be substituted silently.

Native multi-banner draw selection, step labels/prices and result reconciliation still need integration with the quote contract before in-game step-up draws can be enabled. Current asset-browsing mode never calls the step-up draw endpoint.

## Validation and deployment

Hosted Edge version 5 includes the step-up contract; existing banners retain `step_rules = NULL`, so no historical banner or new charge is enabled. The additive SQL is recorded in `backend/step_up_schema.sql` and the consolidated schema.

Ten focused native-preview/rule checks pass. A disposable PostgreSQL-compatible PGlite 0.5.8 database with pglite-socket 0.2.11 exercised the actual Edge request handler: discounted price, exact guaranteed slot, repeated concurrent submissions, stale sequence/price rejection, exhausted sequences, replay after exhaustion, unchanged normal draws, and rollback after an injected database failure. PGlite serializes connections; this is not a cross-worker production load test. `tests/step_up_transaction_test.mjs` also accepts an empty disposable PostgreSQL database via SUPABASE_DB_URL and ALLOW_STEP_TEST_DB=1. It never targets the user's account.

Security advisors reported only the existing informational no-policy notices for intentionally inaccessible tables; direct client grants remain revoked. No new public access was granted.


## Historical capability bridge

The live build-555 bridge now carries an explicit identity for every gallery entry:
the private client page ID, the numeric source target derived from the original
`*_scout_top*.png` filename, and the exact art filename. The hosted API exposes
only active banners whose database provenance is `historical_verified`.

A normal historical banner becomes client-playable only when the backend has an
exact source-target/art identity, a non-empty validated character pool, a
versioned `draw_options` object, source provenance, and an exact total price for
the requested count. The host also requires the entire pool to exist in the
captured build-555 roster. Price is never inferred as per-pull cost multiplied by
the number of results.

Unmatched gallery artwork stays visible but remains draw-disabled. Pressing one
logs its source target and art filename, which lets a device capture prove that
the selected native gallery page maps to the intended historical record without
charging diamonds. Step-up records remain non-playable in the native client until
the step UI/quote sequence is integrated; the hosted step-up transaction support
is unchanged.

Adding the capability bridge does not activate any historical banner. Activation
requires a separate database record with `provenance='historical_verified'`,
source-backed rules, and a complete pool.
