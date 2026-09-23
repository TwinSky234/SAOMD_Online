# Experimental build-555 translation module

`backend/client555.py` implements pure request translation and response
validation. It is not an HTTP endpoint, is not deployed to Supabase, and does
not connect the original app. There is no validated native enum profile yet.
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
field from `info.step`. This does not establish the number of pulls represented
by 2. No automatic mapping is shipped.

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
