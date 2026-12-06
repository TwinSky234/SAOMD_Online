# Supabase deployment

## Database

The existing **SAOMD** project (`dwttylsjxqgpukszxayf`, Singapore) is active. Its database is populated and the `saomd-api` Edge Function is deployed. See [deployment results](DEPLOYMENT.md).

The Edge API uses the server-side `SUPABASE_DB_URL` secret and pinned postgres.js dependency. Deploy `supabase/functions/saomd-api/index.ts` with its `deno.json` import map. Gateway JWT verification is disabled because the function validates its own hashed personal bearer tokens on every private route. `/health` is public. Do not place a database password or service-role key in a client.

For a separate deployment:

1. Apply the migrations in `supabase/migrations/` in filename order to a dedicated project.
2. Obtain its PostgreSQL session-pooler connection string and set `DATABASE_URL` server-side with SSL.
3. Decode assets, review the manifest, run `python -m backend.manage import-assets --directory decoded --allow-incomplete`, then `seed-personal` and `create-player`.
4. Deploy the Edge API, or host the optional Python API with HTTPS and the same database connection.
5. Verify authentication, draw retries, inventory, ranking persistence and player isolation before connecting a client.

The deployed import helper accepts only expiring, hashed import-job tokens and exact preauthorized batch hashes. All 352 initial batches completed; their authorizations have expired. Keep audit tables for verification. Provision a fresh job through a trusted administrator for a future batch import; do not reuse credentials or reset existing players.

The backend uses a private `saomd` schema. Do not add it to Data API exposed schemas. All tables have RLS enabled; PUBLIC, anon, and authenticated roles have no schema/table grants. The backend currently connects as the migration owner, so it enforces player ownership in every private API query. No public SQL RPC or definer function is needed. A leaked database password would bypass these API checks; the app client receives only a revocable player token.

Rotate a player token by generating a new random token and replacing its SHA-256 hash through a trusted admin connection. There is no token recovery endpoint. This service is personal-use and does not yet implement Supabase Auth sessions, public sign-up, rate limiting, or multiplayer trust/anti-cheat.

## Verification SQL

```sql
select count(*) from saomd.asset_sources;  -- 132 for this snapshot
select count(*) from saomd.master_records; -- 155046
select count(*) from saomd.characters;    -- 955
select count(*) from saomd.equipment;     -- 2810
select count(*) from saomd.quests;        -- 6096
select relname, relrowsecurity
from pg_class c join pg_namespace n on n.oid=c.relnamespace
where n.nspname='saomd' and c.relkind='r';
```

Hosted security advisors reported no errors or warnings. Informational RLS-without-policy notices are deliberate: direct client access is denied and the private API enforces ownership. See [the advisor explanation](https://supabase.com/docs/guides/database/database-linter?lint=0008_rls_enabled_no_policy). Source foreign-key indexes were added after the performance review. The pre-existing empty public.banners table was preserved and secured.

## Updating data

Each source import is transactional and takes an advisory lock. Unchanged source/schema/JSON hashes are skipped. Changed sources replace their generic JSON records and update known catalog fields; historical catalog IDs are retained so saved inventory remains valid. Imports do not reset players or currency. Different sources commit separately: a failed import can be resumed, but this is not an all-files atomic version switch. Do not modify banner pools while serving draws; publish a new banner ID for changed rules.

Official docs checked: [database connections](https://supabase.com/docs/guides/database/connecting-to-postgres), [row-level security](https://supabase.com/docs/guides/database/postgres/row-level-security), and [changelog](https://supabase.com/changelog).
