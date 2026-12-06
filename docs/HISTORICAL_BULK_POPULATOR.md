# Bulk verified historical Scout population

The bulk path is:

1. Research/asset tooling may discover any number of normal and Step-Up banners.
2. Only complete source-backed contracts are copied into `catalog/historical_verified/*.json`.
3. `tools/compile_historical_population.py` validates every verified contract together.
4. The compiler produces one SQL transaction in `generated/historical_verified_population.sql`.
5. Apply that SQL to the private SAOMD Supabase project in one batch.

Partial research under `catalog/historical_research` is never treated as executable configuration.

## Normal contract

A normal contract contains the exact pool and explicit draw count/cost options.

```json
{
  "schema_version": 1,
  "id": "historical-example-v1",
  "name": "Example",
  "source_target_id": 12345,
  "art_file": "12345_scout_top.png",
  "rules_note": "Complete verified rule set.",
  "mode": "normal",
  "sources": ["source description"],
  "pool": [{"character_id": 100, "weight": 10}],
  "draw_options": {
    "revision": 1,
    "options": [{"count": 1, "cost": 25}, {"count": 11, "cost": 250}]
  }
}
```

## Step-Up contract

A Step-Up contract contains the complete base membership set and every step's exact cost, count, absolute weights and guarantee.

```json
{
  "schema_version": 1,
  "id": "historical-step-example-v1",
  "name": "Step Example",
  "source_target_id": 23456,
  "art_file": "23456_scout_top_s.png",
  "rules_note": "Complete source-backed step rules.",
  "mode": "step_up",
  "sources": ["source description"],
  "pool": [
    {"character_id": 300, "weight": 1},
    {"character_id": 400, "weight": 1}
  ],
  "step_rules": {
    "revision": 1,
    "repeat_from": null,
    "steps": [
      {
        "cost": 125,
        "count": 11,
        "weights": {"300": 3, "400": 7},
        "guarantee": null
      },
      {
        "cost": 250,
        "count": 11,
        "weights": {"300": 3, "400": 7},
        "guarantee": {"count": 1, "ids": [400]}
      }
    ]
  }
}
```

The compiler does not infer rarity rates, prices, guarantees, rate-up normalization, or repeat behavior. It also checks that every pool character exists in the captured build-555 roster, so 2★/3★/4★/5★/6★ characters are handled by their actual master IDs rather than by era assumptions.

Run:

```powershell
python .\tools\compile_historical_population.py
```

This creates one deterministic SQL transaction. The SQL refuses to insert a banner when its banner ID or exact source-target/art identity already exists, preventing accidental mutation of a verified historical contract. Existing live banners are left untouched; changed rules require a new versioned banner ID.

After the Step-Up pilot is device-verified, the same verified-contract directory can contain hundreds of normal and Step-Up banners. One compiler run then produces the whole population batch.


## One-command automatic pipeline

Run:

```powershell
python .\tools\auto_historical_population.py
```

The command scans every recovered `scout_top` identity, joins the historical research files, validates canonical contracts, and automatically promotes a research entry only when the repository contains enough exact information to build the complete contract without inference.

It writes:

- `generated/historical_population_report.json` — full machine-readable success/failure report.
- `generated/historical_population_report.csv` — spreadsheet-friendly success/failure report.
- `generated/historical_population_queue.json` — every recovered Scout-art identity and its restoration state.
- `generated/historical_verified_population.sql` — one transaction containing all contracts that passed validation.
- `generated/historical_auto_contracts/` — contracts that were safely constructed from complete research evidence.

Report statuses:
- `succeeded` — complete exact contract passed schema and build-555 roster validation and is included in generated SQL.
- `failed` — not safe to populate; `reason` states the exact missing evidence or validation error.
- `skipped_alias` — alternate artwork for the same draw contract; no second backend banner is required.

GitHub Actions runs this pipeline on every push/PR and uploads the outputs as the `historical-scout-population-report` artifact. This means newly completed research becomes testable automatically without manually editing the bulk SQL.

The evidence gate is intentional: automation may transform explicit source-backed facts, but it never invents a missing pool, rate, price, guarantee, rate-up normalization, or Step-Up repeat rule.


## Automatic historical web research

For the complete local workflow, use:

```powershell
python .\tools\run_historical_automation.py
```

That command first runs `tools/harvest_historical_research.py --online`, then runs the contract/population pipeline.

The web-research stage:
- inventories every recovered `scout_top` source target;
- reuses curated historical source URLs already recorded under `catalog/historical_research`;
- automatically searches for additional public historical pages by banner ID/title;
- fetches a bounded number of pages;
- extracts candidate 2★/3★/4★/5★/6★ percentages, single/11x prices, Step costs and guarantee text;
- keeps bounded evidence snippets and source URLs rather than copying full pages;
- writes one evidence JSON per banner ID.

Outputs:
- `generated/historical_research_report.json`
- `generated/historical_research_report.csv`
- `generated/historical_research_evidence/<source_target_id>.json`

The research report is intentionally separate from executable contracts. Internet text extraction can produce false positives, so candidate facts remain evidence until they meet the exact contract requirements. The subsequent population report shows which banners were complete enough to activate and which exact fields are still missing.

For a no-network deterministic check, use:

```powershell
python .\tools\run_historical_automation.py --offline
```


## Personal standard fallback policy

When exact historical rules are still missing, the personal restoration now generates a clearly labelled fallback instead of leaving the banner untestable.

Precedence:
1. `historical_verified` exact contract.
2. Automatically recovered complete exact contract.
3. `personal_standard_fallback` testable reconstruction.

Fallback rules:
- detected Step-Up banners reuse the device-tested v3.3.1 Step-Up mechanics;
- other banners use the tested broad build-555 normal fallback pool/rates with 1x=25 and 11x=250;
- when the research evidence identifies a Scout as free, every configured cost for that Scout is 0;
- fallback rows keep recovered source-target/art identity so the original client can route to them;
- fallback rows are never labelled `historical_verified`.

Generated outputs:
- `generated/personal_standard_fallback_report.json`
- `generated/personal_standard_fallback_population.sql`
- `generated/personal_standard_fallbacks/*.json`

The one-command local pipeline includes this stage:

```powershell
python .\tools\run_historical_automation.py
```

If exact historical rules are recovered later, the verified contract takes precedence and the fallback for that exact source/art identity is skipped.


## Default automation mode

The default one-command pipeline now uses the personal-standard rules automatically for every recovered Scout that does not already have an exact verified contract.

Run:

```powershell
python .\tools\run_historical_automation.py
```

The default behavior is:
- exact verified historical contract -> keep/use exact contract;
- Step-Up detected from research/evidence -> generate the device-tested v3.3.1 Step-Up template automatically;
- free Scout detected -> generate the same template with zero cost;
- every other recovered Scout -> generate the standard normal template automatically (1x 25, 11x 250 with the tested broad personal pool/rates).

The final ready-to-test output is:

- `generated/automatic_scout_population.sql`
- `generated/automatic_scout_population_report.json`
- `generated/automatic_scout_contracts/`

The user does not need to manually choose a fallback. The automation performs the classification and generation itself.


## Automatic database push

The default one-command local pipeline now writes generated automatic Scout contracts directly to the configured Supabase/Postgres backend after generation.

One-time local setup:
1. Copy the Supabase Postgres connection string from the project Connect panel.
2. Save it in a git-ignored file at the repository root named `.env.local`:

```text
SUPABASE_DB_URL=postgresql://...
```

Do not commit this file or paste its secret value into source files.

Then run:

```powershell
python .\tools\run_historical_automation.py
```

Default behavior:
- harvest/research banner evidence;
- generate exact contracts where already verified;
- generate the standard normal/Step-Up/free personal contracts for the remainder;
- write those automatic contracts into `saomd.banners` and `saomd.banner_pool`;
- verify the persisted pool row count inside the same database transaction;
- skip an automatic fallback when the same source/art identity is already `historical_verified`;
- emit `generated/automatic_scout_database_push.json` with every saved/skipped database row.

Use `--no-push` only when a dry local generation is desired.

The live SAOMD API must support `personal_standard_fallback` provenance. API v10 and the corresponding banner constraint update provide this support.
