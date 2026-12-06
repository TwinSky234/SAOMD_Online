# Scout release schedule — v3.4.2

Supabase is the runtime authority for Scout release windows. The Windows helper no
longer reads `catalog/scout_release_schedule.json` to decide which banners are live,
and the Android/PC clock does not decide availability.

The existing `saomd.banners` table already has `starts_at` and `ends_at`
(`timestamptz`) columns. For `historical_verified` and
`personal_standard_fallback` Scouts, **both fields must be set** and the database
clock must satisfy:

```text
starts_at <= now() < ends_at
```

If either date is null, the Scout is deliberately unreleased and is not returned to
the game. No historical dates are invented automatically. Newly generated fallback
rows therefore stay hidden until a window is configured.

The permanent Personal Scout is different. Backend ID `personal-client555` remains
available with null dates, uses client ID 555001, keeps the 25/275 prices and 896
character-compatible pool, and uses the supplied **SAOMD × IDOLM@STER Dream Stage
Collaboration** image. That artwork is presentation only; it does not imply a
collaboration-only pool.

Example database update for a personal rotation window (illustration only):

```sql
update saomd.banners
set starts_at = '2026-10-01T10:00:00+08:00',
    ends_at   = '2026-10-08T10:00:00+08:00'
where historical_source_id = 20011
  and provenance in ('historical_verified','personal_standard_fallback');
```

You can edit those two fields directly in the Supabase database/table editor or run
an equivalent SQL update. The automatic Scout population workflow intentionally does
not overwrite `starts_at` or `ends_at`, so configured windows survive later pool
or mode refreshes.

When Scout is opened, the helper sends recovered source/art identities for matching.
The private API returns only database-scheduled, backend-enabled capabilities and
includes the authoritative release window. Only those returned capabilities are
injected into the native Scout list; Dream Stage stays first. There is no live
paging.

A banner that expires while the Scout screen is already open may still be visible
until the list is reopened, but the server checks the database window again before a
new transaction and rejects a fresh draw after expiry. An already committed draw can
still be replayed by its existing idempotency/request key. Keep
`scout-live-journal.sqlite` and its WAL/SHM companions; never delete them to recover
an interrupted draw.

The old `catalog/scout_release_schedule.json` is retained in the repository only as
historical/planning material. It is not packaged into v3.4.2 and is not consulted by
LiveScout at runtime.
