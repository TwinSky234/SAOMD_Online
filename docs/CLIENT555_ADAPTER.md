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

The draw transaction must allocate stable native owned-item IDs, apply the
inventory and wallet changes, render/validate the native response and persist
that exact response before committing. Calling the existing draw API and then
trying conversion could fail after a debit. The module therefore has no server
or database calls while this transaction integration is unfinished.

Thirteen synthetic tests cover explicit mappings, retry identity, rejected
requests, response nesting and numeric bounds. These are not Android runtime
tests. Still outstanding: native enum/metadata profiles, complete banner/detail
and result contracts, transport/auth integration, inventory and save handling,
the scoped native driver, signing, and a BlueStacks launch/draw/restart test.
