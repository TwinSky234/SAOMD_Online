# Quest co-op search/join candidate V58

19 October 2026, Singapore time. This is a join candidate, not a verified playable
multiplayer release. Both 5555 and 5595 have V58 base/split updates, installed with
`-r -p` and without clearing either account's data.

## Observed failure

The captured V57 log proves the original global Find Party request reached
GameApi `0xde7060`, type=1, questKey=0, eventId=0, driver vtable `0x2203158`, at
17:24:25.794. The function returned without a search-result callback. Static
analysis maps its driver slot to `0x12c4d3c`, a RET-only offline implementation.
The join-by-ID driver target `0x12c4d40` is likewise empty.

5595 subsequently created party 29685 for quest 4202026. 5555 created party 36141.
Both create callbacks returned error 0 and reached SDK state 15. They created
different rooms; these traces do not demonstrate a failed join handshake. The
old 17:01:27 native crash predates the captured search and must not be attributed
to that search without further evidence.

## Implementation

- `saomd-coop` v2 is an isolated authenticated Edge Function. Existing `saomd-api`,
  `saomd-multiplayer` and `saomd-shop` deployments were not replaced.
- New private `saomd.coop_rooms` and `saomd.coop_members` tables track short leases.
  Migration version is **20261019093704**. RLS is enabled, no public policies are
  provided, and explicit privilege checks confirm anon/authenticated cannot read
  or write these tables through the Data API. The advisor's informational
  no-policy finding is intentional for these private server-only tables.
- Existing installation credentials are checked against the registered account
  and persistent multiplayer mapping. Client-selected account IDs are rejected.
- Host publication checks the quest and exact catalog difficulty, permitting
  only quests with no entry conditions for this first test. Catalog difficulty
  and the original native difficulty byte are retained separately. No Access
  Key is consumed and no wallet, reward, inventory or progression is updated.
- Per-number transaction advisory locks serialize publication/admission, including
  initially absent numbers. Reservations count the host toward three players,
  expire after 15 seconds, and reject another session of the same account in the
  same party. Host leases expire after 30 seconds. Foreground clients renew them.
- The new Java worker performs HTTP with the existing private credential. Only
  bounded public request/result files cross into the native adapter. There is
  no new JNI call on the renderer thread and no credential export to the host.
- Native GameApi search/join entry points use the directory. Search responses go
  through original RealDriver handler `0x13463f8` and CooperativeParty parser
  `0xc4e28c`; their normal callback `0xe2f488` owns the resulting models and posts
  the original event. Joining uses original GameApi callback `0xe2ef58`, including
  the actual host's room key, party ID, quest and native difficulty. These callbacks
  execute on the original render thread. Scene-specific callback behavior still
  needs the in-game test below.
- Original Photon service callbacks publish only an actually joined host room.
  The native game file and the compiled renderer bridge are unchanged from V56.
  Town's existing ID mapping and profile corrections are retained.

## Validation and current state

Both clients initialized `quest-directory-adapter-ready` and the Java worker.
Both passed frame 300. 5555 logged an old Growthbeat HTTP exception on its
analytics worker, but the same process continued rendering and refreshing the
Shop afterward; this is not evidence that all startup crashes are resolved.

An authenticated **read-only search** through 5595's actual Java worker returned
HTTP 200 and zero rooms before any host was advertised. An unauthenticated HTTP
request returned 401. Java sent the normal HTTPS authorization request; the
credential was not extracted into the host-side diagnostic. Database
checks confirmed the new tables and their permissions. At that checkpoint both
tables were empty. Publication, lock contention, full-room rejection and native
callback behavior have not yet been validated against a live joined party.

Targeted room-contract, native-prefix, identity, Photon isolation, renderer/JNI,
Shop and promotion suites pass. Builder verifies original DEX 1/2 and all
undeclared payloads remain byte-identical. APK alignment and v1/v2/v3 signatures
match the existing signing certificate.

Signed SHA-256:

| Payload | SHA-256 |
| --- | --- |
| 5555 base | `f7cc88b9ee5573784cd908ac1caa87fd55195f5f95e6eb179ba48ec1868502b8` |
| 5595 base | `5d0298cac6125c5e896909ca22118c8e58a62dc93008d28d40551fb711245541` |
| Shared ARM split | `e35b82299c18661a2e5d5665b61630c8ba50bf849f2f46834d5aa78c70e9ff95` |

## Pending test and limits

5555 should form “Graced by Goddesses on the Front Line (Int.)” and remain in its
party. 5595 should open Join Co-op Party → Find Party, then join the advertised
room. Do not press Depart yet. Continuous logs are captured for both clients in
`outputs/SAOMD-v57-live-<port>.log` outside the repository (filename retained).

Native search-list display, joining and correct peer identities/profiles are not
yet proven. The original Search Number screen may use another fetch route that
is not bridged here; the implemented GameApi join-by-ID route is also used by a
selected search-list row. Guild/friend search filtering is unverified. Development
Photon access remains anonymous; directory authentication does not secure the
Photon room itself. Native party wire-ID compatibility, reconnect, host migration,
departure, battle synchronization, entry consumption, authoritative drops and
idempotent rewards remain separate work. API responses explicitly retain
`battle_validated:false` and `rewards_enabled:false`.
