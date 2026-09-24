# Experimental build-555 translation module

`backend/client555.py` implements pure request translation and response
validation. It is not an HTTP endpoint, is not deployed to Supabase, and does
not connect the original app. There is no complete validated native banner/result profile yet.
All enum values in the tests are deliberately synthetic.

## Implemented behavior

- `translate_draw` maps a native banner and explicit `(count_type, step)` pair
  to a custom backend banner and supported pull count. Unknown mappings,
  nonempty selection numbers, extra fields and invalid integers are rejected.
- `active_list` validates the known `lottery_list` / `info` / `price_list`
  structure and preserves explicit locks. Native banner metadata must be
  supplied; it is not inferred from the smaller custom banner table.
- `draw_result` validates explicit native owned-item IDs, item metadata and
  remaining resource balance, then constructs a `data` map. Positive owned-item
  IDs only are supported; duplicate replacement sentinels require further work.

The functions enforce observed 32-bit signed/unsigned fields. They validate
only part of the native contract: additional fields, enum semantics, transport
envelopes and inventory synchronization still need verification.

## Verified draw-button behavior

The native path at `0xc3bfb4` passes count_type to the request builder. For
count_type **2**, it loads step from the Lottery object's `+0x9c` field;
other count types in this path send zero. The parser at `0xc5e5e8` reads that
field from `info.step`. The UI binding traced below associates 2 with its eleven-draw button.
No automatic banner mapping is shipped.

The `numbers` assignment at `0x1810918` allocates a 24-byte vector container
and copies the supplied vector. Selection semantics remain unresolved; only
explicitly profiled empty-vector requests are handled by the module.

## Requirements before enabling any draw endpoint

The patched client must persist one request key per intentional draw and reuse
it on retries. Hashing the request body is insufficient: two intentional draws
can have identical parameters. Authentication must retain existing player-token
checks; native IDs must never be treated as credentials.

The Python backend now provides an internal `draw_native555` entry point. It
translates the request and runs the existing draw transaction with a native
renderer callback. Provisional wallet and inventory updates, renderer writes,
strict JSON serialization, saved response and currency ledger commit together.
Exceptions roll the transaction back. Native retries use a reserved `build555:`
key namespace, compare the full native request (including step), and return the
saved native response without rerunning its renderer. Custom `/v1/gacha/draw`
behavior is preserved. History stores the normal custom result plus a
`native_build555` object containing the native request and response.

The renderer is trusted server code, receives the same transaction connection,
and must validate native semantics and allocate persistent owned-item IDs.
There is no default renderer, HTTP route, or hosted Edge implementation yet.
Authentication must be enforced by the eventual route before invoking this
internal function. This does not connect the APK.

Thirteen synthetic tests cover explicit mappings, retry identity, rejected
requests, response nesting and numeric bounds. These are not Android runtime
tests. Still outstanding: native enum/metadata profiles, complete banner/detail
and result contracts, transport/auth integration, inventory and save handling,
the scoped native driver, signing, and a BlueStacks launch/draw/restart test.

## Stable owned-character IDs

`inventory.native_id` is a unique positive signed-32-bit identity column. The
migration backfills existing inventory rows, retains the `(player_id,
character_id)` ownership key and does not change copy counts or balances.
Duplicate draws update the existing row, retaining its native ID. Sequence gaps
from rolled-back or conflicting inserts are expected; IDs must never be reset
or inferred from row order. Deleting and recreating inventory is not a supported
way to preserve a client's saved native IDs.

`backend.native_inventory.character_renderer` resolves owned IDs using both the
player and master-character IDs on the draw transaction connection. The native
metadata policy supplies still-unverified enum, animation and duplicate fields;
it cannot override `master_data_id`, `user_data_id`, or `is_new`. Missing
ownership, invalid metadata and malformed native fields abort the draw. No
profile is enabled and no HTTP route is added by this work.

New database tests cover migration of pre-existing inventory, repeat migration,
duplicate/retry stability, different IDs for different owners, rejected foreign
inventory, and rollback when metadata attempts to override an owned ID.

## Verification and deployment

Commit `6b73541d1e817188dc7f9dfb1c388f5ae97146c9` passed the full workflow:
51 Python tests, client probe checks, asset conversion/export, and 12 Edge API
tests (10 Python-specific tests skipped in the Edge run).

The additive inventory-ID migration was applied to project
`dwttylsjxqgpukszxayf` as version `20260923174214`. The repository migration
filename matches the recorded hosted version. Post-deployment checks confirmed
integer identity generation, range 1–2147483647, NO CYCLE, a unique index,
inventory RLS, and no direct schema access for anon/authenticated roles.
The live database still had 10,000 diamonds, zero inventory rows and zero draws.
The security advisor returned the same informational default-deny tables
without policies; no grants or permissive policies were introduced.
[Advisor explanation](https://supabase.com/docs/guides/database/database-linter?lint=0008_rls_enabled_no_policy).

These IDs are for the personal backend. They do not import or reconcile IDs
already present in the original offline save. Client inventory bootstrap and
save synchronization must be designed before exposing them to that save.
The Python renderer is committed but not deployed as a native-compatible HTTP
service; the hosted API remains custom-v1.


## Single and eleven button evidence

The hash-pinned ARM64 trace now reproduces these widget bindings:

| Widget | Binding | Callback GOT → function | Value sent to virtual slot 0x710 |
| --- | --- | --- | --- |
| `button_draw_once` | `0x113d860`–`0x113d93c` | `0x248c4f8` → `0x114f40c` | `w2=1` at `0x114f46c` |
| `button_draw_eleven` | `0x113d98c`–`0x113da60` | `0x248d2f0` → `0x114f3a0` | `w2=2` at `0x114f3e8` |

Both callbacks require touch event type 2 (ended), then dispatch the selected
banner ID from widget `+0x8a8`. The evidence identifies UI count choices; it does
not establish every banner's price, step rewards, guarantees or replacement
rules, nor prove the original client can consume a backend response.

The personal backend accepts 1, 10 and 11 results in Python, Edge and the draw
history constraint. Existing ten-result requests remain valid. Explicit native
`DrawOption` profiles can request eleven results. There is still no enabled
native HTTP endpoint or default live profile.

Pricing remains the configured personal **per-result** cost multiplied by count:
at 25 diamonds, eleven results cost **275**. This is not an official 10+1 discount
or guarantee. Native banner price metadata must match the configured charge
before any profile is enabled. No existing banner price or wallet is changed.

Tests cover eleven-result persistence, a retry returning the saved response,
rejection of a changed retry count, insufficient balance without extra inventory,
all eleven native result items, and migration preserving older draw history.

## Eleven-result deployment verification

Commit `29beec09cef5ecfa018d0f25b3a5c179fb3650b2` passed 55 Python tests and
13 Edge API tests (12 Python-specific tests skipped in the Edge run), plus
client probe checks and asset conversion/export. The hash-pinned scout-button
trace was reproduced locally from the supplied ARM64 APK.

On 2026-09-24, migration `20260924022602_eleven_pull_scout.sql` was applied and
`saomd-api` version 3 deployed. The recorded database constraint accepts exactly
1, 10 and 11. Health returned HTTP 200; an unauthenticated player request returned
401. RLS remains enabled. Security advisors reported only the same 17
informational default-deny tables without policies. Live state remained 10,000
diamonds, zero draws and zero inventory rows; no live draw was performed.

This deploys the custom API's eleven-result support. It does not enable the
original APK's scout menu or deploy the Python native adapter.


## Character hydration after a scout result

The GameApi draw completion callback at `0xe249ec` retains and uses more than the
small draw-result summary. In the character branch, it looks up the owned object
by `user_data_id` (`0xe24f20`), creates it if absent, sets its owned ID and master,
seeds its owner from GameApi, sets level 1, then passes the retained result map to
`0xc70dd4` (`0xe250ac`–`0xe250e4`). The result parser retains that map at item
`+0x28` (`0x1335e98`–`0x1335ef0`).

The second parser reads `user_id`, `id`, `master_character_id` and `level`, with
existing object values as defaults. The native renderer now supplies `id` equal
to `user_data_id`, `master_character_id` equal to `master_data_id`, and `level`
from the locked owned inventory row. It rejects metadata overrides of these
fields and `user_id`, as well as the existing summary identity fields.
`user_id` is omitted to preserve the owner seeded by the client; backend UUIDs
must not be put into this unverified native numeric field.

Tests cover authoritative aliases, preserving a stored level on another draw,
replaying the original response after the stored level changes, and rollback
for each prohibited identity/level override. This does not establish official
duplicate conversion rules or complete character progression defaults.
The hydrator also reads experience, ability-board and evolution fields; those
still require a verified profile and save synchronization before device use.

Reproduce the evidence without modifying the APK:

```sh
python -m tools.trace_character_hydration split_config.arm64_v8a.apk --output docs/native-character-hydration.json
```

The evidence file is tied to the supplied APK hash. This renderer remains an
internal Python component and is not enabled in the hosted custom-v1 API.


Hydration verification: commit `32e01e793897aa26b2afe3474378daf3829aeec3`
passed 61 Python tests and 13 Edge API tests (18 Python-specific tests skipped),
plus the existing probe and asset/export checks. The evidence script also
resolves the constructor's relocated RTTI as `N8l_client13UserCharacterE`.
No live schema, hosted API, player balance or emulator installation was changed
for this renderer update.
