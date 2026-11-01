# Private weapon Scout adapter

This is an **archived reconstruction**, not a recovered official server pool.
The source matches `ios/data/archived-weapon-pool-v1.json` and the native signed
`ArchivedWeaponCatalog.hpp`. Normal draws cost 15 diamonds for one or 150 for
eleven; the 63 equipment IDs were checked against the original iOS masters.

All non-health routes authenticate the existing private SAOMD opaque bearer
credential by SHA256 and derive ownership from that record. This is not a
Supabase Auth JWT endpoint; deployment must use `verify_jwt=false` while retaining
the handler's private-token check. No service key belongs in the iPhone app.

`schema.sql` creates only isolated weapon rollout,
receipt and grant-ledger tables, with RLS and no anonymous/authenticated grants.
There is no default enabled player. Baseline existing equipment is not imported
or replaced, and no character inventory or formation table is written.

The transaction locks the same player row as the existing Scout/Shop operations.
It checks idempotency before a changed rollout or catalogue can block delivery
of an already committed result. A request key with different input is rejected.
One immutable receipt, distinct equipment grants and the wallet debit commit
together. A second new draw waits for acknowledgement of the previous receipt.
ACKs require the exact expected native readback digest and are idempotent. This
digest is a client consistency check, not device attestation.

The native caller must verify the catalogue, original equipment masters,
resources, current wallet, full character/item/assignment digest and formation
before preparing a request. It must record application intent before invoking
the original equipment consumer, then commit/read back its complete checkpoint
before marking CHECKPOINTED and acknowledging. A changed/partial witness blocks
replay rather than overwriting the account. No native banner is activated by
adding this function or by constructing the client journal.

Run `node --test contract.test.mjs`. Tests cover exact archived tier boundaries,
every within-tier slot, random rejection sampling, simultaneous retries, key
conflicts, interrupted transactions, ACK retries, capacity/funds/owner/catalogue
guards and distinct instances for eleven duplicate masters. The transaction
store in these tests is an isolated serialized mock; they do not charge an
account. `tests/weapon_scout_schema_rollback.sql` separately checks the deployed
PostgreSQL constraints inside a transaction that always rolls back.

The isolated schema and function version 1 were deployed on 2026-11-01 to the
existing private project. Health returned 200 and unauthenticated catalogue
access returned 401. All three tables have RLS and no anon/authenticated
privileges. No rollout rows, draws or equipment grants were created by the
deployment; native live delivery and physical tests remain pending.
