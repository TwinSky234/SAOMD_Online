# Character inventory baseline synchronization

The verified build-555 runtime capture contains 952 unique local character objects
with owned IDs 1 through 952. This is the DummyDriver/offline roster visible to
the running client, not a recovered historical account save. The synchronization
work deliberately treats it as a personal-server baseline and does not claim that
all 952 were historically obtained by the original account.

## Contract

`POST /v1/player-state/merge-local` accepts only a complete version-1 build-555
`client-character-identities-and-levels` snapshot. It rejects partial snapshots,
duplicate local IDs, duplicate masters, unknown character masters, invalid levels,
and more than 4,096 rows. The hosted Edge route permits up to 128 KiB only for
this specific request; the normal API request limit remains 8 KiB.

The operation is additive and idempotent. Missing local masters are inserted into
the authenticated player's server inventory with `copies=1`. Existing server
rows keep their copy counts, and level is updated with
`max(existing_level, local_level)`. Nothing is deleted, diamonds are untouched,
draw history is untouched, and the Android save is not modified.

The local owned ID is validation evidence only. The server continues using its
own stable `native_id`; the host bridge maps by master character ID and preserves
the client object's local ID. This avoids colliding server/client ID namespaces.

## Live bridge behavior

Before live Scout becomes ready, `LiveScoutBackend.initialize` validates the
complete runtime capture, merges it into the authenticated backend, reads a fresh
server snapshot, verifies that every captured master exists at at least the local
level, and only then validates the compatible Scout pool. A failed merge or
incomplete read leaves live Scout disabled.

This means the next live connection establishes the full 952-character server
baseline while preserving the 67 server inventory rows / 70 recorded copies
already created by earlier personal Scout testing. Future duplicate draws remain
backend bookkeeping; the result adapter continues to preserve the existing local
character object's ID and level.
