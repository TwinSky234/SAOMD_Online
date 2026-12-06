# Preparing server Scout results for the offline client

The runtime capture `scout-player-state-20260925-104404.jsonl` has 952 unique
owned IDs and 952 unique masters. All (owned ID, master ID, level) tuples match
the static roster: 896 characters at level 100, 32 at 90, 22 at 80, 2 at 70.
The client's GameApi diamond balance is zero. Footer code at `0x117bb18` checks
offline mode and substitutes 1000 at `0x117bb24`; its online branch reads
GameApi +0x620 at `0x117bb2c`. Displayed 1000 is not a hosted wallet balance.

`tools.prepare_client555_result.prepare` combines a runtime capture, an
account-matched full server snapshot, and a native server result. It returns
a candidate persistent ID mapping and translated result. Both owned-ID aliases
are mapped consistently. Existing local levels are preserved even when server
inventory starts at level 1. Newness is based on local ownership; repeated new
masters in one batch are marked new only for the first occurrence. The result
balance must match the snapshot. Account conflicts, missing ownership, mismatched
aliases or levels, and unverified numeric owner IDs reject preparation.

The function is pure: no HTTP requests, charges, native calls or save writes.
The caller must authenticate server responses; matching a supplied account ID
does not authenticate an object. The bridge must serialize snapshots and draws,
persist the mapping before delivery, and journal prepared responses for retries.
A retry must replay the saved preparation rather than recompute newness from
later local state.

This prepares identity and level only. The native hydrator also processes skills,
ability progression and equipment fields. Preservation of those fields, native
completion/event delivery, display synchronization and durable restart behavior
are not yet enabled. No emulator run is needed for this pure module. The current
bridge still blocks actual draw submission.

Validation: 22 focused Python tests pass across identity reconciliation and
result preparation, including ID collisions, unchanged inputs, level preservation,
eleven repeated new results, stable replanning, account/balance/level/alias
conflicts, missing ownership, duplicate local IDs and incomplete captures.
