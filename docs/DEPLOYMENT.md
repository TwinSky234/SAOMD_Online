# Verified personal deployment

Verified 2026-09-22 on the existing Free-plan **SAOMD** project in Singapore (`dwttylsjxqgpukszxayf`).

API base: `https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-api`

## Data and behavior

| Item | Verified result |
|---|---:|
| Decoded sources | 132 |
| Imported top-level records | 155,046 |
| Completed import batches | 352 |
| Per-source count mismatches | 0 |
| Characters | 955 |
| Equipment | 2,810 |
| Quests | 6,096 |
| Personal banner character pool | 899 |
| Personal account starting diamonds | 10,000 |

The personal banner charges 25 diamonds per draw with equal weight across imported rarity-4+ characters. These are custom rules, not recovered official rates. Solo ranking accepts client-reported scores and breaks score ties by shorter duration; it does not reproduce the original battle server or anti-cheat.

GitHub Actions passed 20 Python tests against PostgreSQL 17, plus 12 Edge API tests. One Python-specific fault-injection test is skipped for Edge. Both APIs passed native concurrent retry and overspend checks; both Edge Functions passed Deno typechecking.

Fourteen hosted checks passed: clean personal balance, saved ten-pull, stable retry, conflicting-key rejection, concurrent single-charge retry, inventory totals, saved draw details, draw history, cross-account draw isolation, stable ranking retry, score/time sorting, deduplicated quest clears, cross-account run isolation, and unchanged personal account. Temporary test accounts and their rows were then removed. The user's account retains 10,000 diamonds and has no test draws or runs.

The private saomd schema has RLS and no direct client grants. Player bearer tokens are stored only as SHA-256 hashes. The separately delivered private access file contains the personal token; no credentials belong in this repository. Import tokens have expired after completion. See [Supabase operations](SUPABASE.md) for the deliberate default-deny advisor notices.

## Remaining client work

The original Android app is not connected or unlocked. The base APK and native splits have now been supplied. Initial static findings are documented in CLIENT_INTEGRATION.md; request/response parsing and disabled scout/ranking paths still need code tracing and device verification. Custom `/v1/` routes are not claimed compatible with the original protocol.

Twenty-two binary assets remain unresolved: 13 missing schemas, seven CCZp containers and two schema mismatches. Unknown field meanings and omitted null-type fields are recorded in the [conversion report](conversion-report.json). Original binaries are preserved.
