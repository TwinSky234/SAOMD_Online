# Supabase deployment

## Database

Use a dedicated project for this restoration. The connection step was completed in ChatGPT, but project listing/SQL/deployment operations were not exposed to this session; nothing has been deployed remotely.

1. Obtain the project's PostgreSQL **session pooler** connection string from its Connect dialog. Keep the password server-side and use SSL (`sslmode=require`, or certificate verification where configured).
2. Set `DATABASE_URL` in the backend environment. Do not commit `.env` or put this URL in the APK or browser.
3. Apply `supabase/migrations/20260922110505_personal_backend.sql` through your normal migration process or run `python -m backend.manage init-db` using the migration-owner database connection. These are alternative ways to apply the same idempotent schema.
4. Decode the assets, review the manifest, and run `python -m backend.manage import-assets --allow-incomplete` against that project.
5. Run `seed-personal` and `create-player`; securely keep the returned player token.
6. Host the Python API on a service that runs Python/Docker with HTTPS, using the same server-side database connection. Supabase stores the database; this Python application is not a Supabase Edge Function.
7. Verify `/health`, authenticated `/v1/me`, one draw, retry of the same draw, inventory, history, and a ranking run before connecting a client.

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

Run Supabase's database/security advisors after applying the schema. This session could verify the local private-schema/RLS configuration, but could not run hosted project advisors without project tools.

## Updating data

Each source import is transactional and takes an advisory lock. Unchanged source/schema/JSON hashes are skipped. Changed sources replace their generic JSON records and update known catalog fields; historical catalog IDs are retained so saved inventory remains valid. Imports do not reset players or currency. Different sources commit separately: a failed import can be resumed, but this is not an all-files atomic version switch. Do not modify banner pools while serving draws; publish a new banner ID for changed rules.

Official docs checked: [database connections](https://supabase.com/docs/guides/database/connecting-to-postgres), [row-level security](https://supabase.com/docs/guides/database/postgres/row-level-security), and [changelog](https://supabase.com/changelog).
