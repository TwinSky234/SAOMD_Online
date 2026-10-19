# Free Shop and quest co-op checkpoint — 19 October 2026

The user confirmed their account balance updated to 100 diamonds. The private
free Shop is deployed separately as `saomd-shop` v1; the existing `saomd-api` v29
was not replaced. A single authorized 5-diamond claim changed 95 to 100, with one
ledger entry. No additional real-account claim is needed for multiplayer tests.

The original native Shop cards display seven free packs. Their amounts are
5/25/50/125/250/360/700. These are historical standard amounts, not a recovered
exact v2.4.0 server product catalog. A Java confirmation sends the existing
account credential to the separate endpoint; no Google purchase is simulated.
Account identity is resolved on the server, pack amounts are server-owned and
the account lock, balance update and idempotency ledger share a transaction.
Concurrent replay, rollback, conflicting pack reuse and overflow tests pass.
The dedicated synthetic API-test account was removed after live validation.

V56 additionally refreshes the wallet file from authenticated catalog reads and
uses the original native wallet setter `0xde0810`. Its Shop exit observer is
`0x122f89c`. The previous V55 observer `0x122f0d4` was the Support button and was
incorrect; the correction removes that hook. V56 was built and signed, but its
base APK has not been installed at this checkpoint. Existing V55 base on 5595
is preserved. Source V48 base SHA-256 includes its leading zero:
`0146f02429461eafea2d3aa4fff49139f1100337f81749dd49f62b0dd48cb22c`.

## Quest-party joining

Town visibility and Town Number switching are user-confirmed working. This does
not validate quest-party joining. Native analysis establishes a separate blocker:

| Original build555 operation | Entry | Driver slot | Offline target |
| --- | --- | --- | --- |
| GameApi searchCooperativeParty | `0xde7060` | `0x1b0` | `0x12c4d3c`: RET |
| GameApi joinCooperativePartyById | `0xde74e4` | `0x1b8` | `0x12c4d40`: RET |
| GameApi joinCooperativePartyByRoomKey | `0xde7794` | `0x1b8` | same empty handler |

The driver vtable is `0x2203158`. Search UI tail-calls the API from `0x1289828`.
Its callback `0xe2f488` copies the resulting model pointers into GameApi+0x280
and posts the original search event. Join callback `0xe2ef58` initializes the
room key, party ID, quest and difficulty at GameApi+0x5d0/+0x5e8/+0x5ec/+0x5f0.
The QuestBoard join event subsequently copies the room key to PartyNetwork+0x2a0,
sets mode+0x322 to zero and selected quest+0x334 before original Photon joining.
Original direct Photon joining is `0xc99860`; its SDK call uses the existing
room key. Do not turn join into create or invent a success response without a
live host and matching quest.

Original RealDriver search response handler `0x13463f8` reads a `data` array,
allocates `CooperativeParty` objects (0xe0 bytes), and initializes each via
`0xc4e28c`. This provides a stronger restoration path than guessed raw field
offsets. Native JSON codec already supports creating the required Cocos maps.
Database quest 4202021 has difficulty 2 and no quest_condition record; other
quests still require independent admission checks.

V57 installs **read-only diagnostics**, not the joining fix, on 5595 only.
It preserves V56 boot as an exact prefix and changes only its boot script.
Native game, renderer and existing account data are preserved. 5555 stays V42.
Signed V57 ARM split SHA-256:
`6c28f4311b149b716d23872fc3fe92c51fc842ca6cdad5205963506def3815c4`.
Startup reported `quest-entry-diagnostics-ready`, PID 7237. Search/join traces
are pending manual navigation; the app was observed playing the opening movie.
No party registry, join ticket, departure, battle or reward integration is
claimed by this checkpoint. The read-only preflight source remains undeployed.

An isolated `saomd-coop` directory source and additive private-table SQL are now
prepared, but neither is deployed. Four contract tests cover strict request
fields, free-quest admission, mapped host IDs, room expiry, three-player bounds
including the host, and duplicate-account sessions. Two native diagnostic guard
tests also pass. SQL concurrency, authenticated HTTP operation, native callback
integration and the host difficulty-byte mapping remain unverified; these tests
are not evidence of a joined or playable quest. No additional account, wallet,
inventory or progression writes were made during this quest investigation.

Validation: 11 Shop/promotion/contract tests pass after the V56 observer change.
APK alignment and v1/v2/v3 signatures verified. Canonical signer hashes can omit
leading zeroes in signer output; use SHA-256 from file contents.
