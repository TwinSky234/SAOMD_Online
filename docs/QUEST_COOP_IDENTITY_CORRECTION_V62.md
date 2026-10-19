# V62 quest party identity and slot correction

**REJECTED BY LIVE TEST.** Both clients repeatedly faulted at the shared getter
hook (0x16ec130) during Town entry. V61 is restored on both devices and in active
source; the V62 adapters are archived under client/experimental/. Tests below
are fixture/static evidence only. See [current handoff](CURRENT_HANDOFF.md).

19 October 2026, Singapore time. Branch restore/p44869-original-multiplayer.

## V61 runtime evidence

Room 95636: 5595 was actor 1 with mapped database identity 100000001; 5555
was actor 2 with mapping 100000000. BOTH native room rosters nevertheless
contained uid=1 for actor 1 AND actor 2. Both game state=5 and SDK state=15,
so no missing connection-state transition is inferred. Only slot 1 was populated.
Guest selectedSlot was 95636: the adapter incorrectly supplied the Party Number
as the original join callback's slot-preference argument. This is not an
account/database allocation defect. Town already publishes distinct wire IDs;
the existing static connection patch deliberately covers Town only.

## Correction

- The directory coordinator waits for the validated existing Java/native identity
  handoff before starting either quest-party role. It checks the local GameApi ID
  against that mapping. No token is read or passed to Frida.
- Original uint64 property writer c8a854 receives a mapped scalar only at verified
  Party callsites: connect's `uid`, create's `u1`, and the original `u1`..`u6`
  slot writers. Owner must match the accepted Party binding and vtable. The
  original scalar, GameApi, save and owned character objects remain untouched.
- Original roster hook routes Party reads to a separate bounded alias operation.
  Only the connected local actor's own mapped wire ID becomes local ID 1 for
  original ownership comparisons. Peer IDs remain mapped and distinct. Town's
  previous hook behavior remains intact.
- Incoming original room-slot readers c9becc and c9a154 establish thread-scoped
  frames. At their two exact Object::getData callsites, an own-wire scalar is
  presented through a retained local alias word. The received SDK Object and its
  payload are never rewritten or freed by this adapter. Other callers and peer
  IDs retain the original return value. This lets the original properties handler
  assign the local slot and publish its preferred-slot property normally.
- Join callback slot preference is now zero, selecting the host's original
  first-free-slot path; the five-digit Photon room key remains unchanged.

## Validation and installation

38 targeted Node checks pass. New interceptor fixtures exercise both accounts,
actual outgoing hooks, wrong caller/key/owner isolation, preservation of native
scalars and source account, nested incoming frame cleanup, unchanged SDK payloads,
peer-ID preservation and local-actor-only roster aliasing.

Unicorn executes the pinned original create/join dispatcher and original host
slot scan: an occupied host slot selects slot 2; two occupied slots select slot 3.
External SDK/catalog services are stubbed. These are not live multiplayer tests.

Archive comparison against V61 confirms only the adapter script changed. The
native game, V60 compiled bridge and all other split payloads match. Alignment
and v1/v2/v3 signatures verify with the existing certificate.

Signed V62 ARM split SHA-256:
b9c35491ac1684a346197b4499fad0290aa3bf500a4df2f2e61e24a698b02f9c

Installed on 5555 and 5595 using partial split replacement, existing bases and
app data retained. Both passed frame 300 (5555 PID 5843, 5595 PID 30228).

Live V62 distinct wire IDs, slot-2 assignment, correct peer profile/avatar,
ready/depart transitions, reconnect stability, battles and rewards remain
pending verification. Existing Town peer caches may affect profile-loading
results; no general Party profile-restoration success is claimed. There are
no database deployments, wallet/inventory grants, quest completions or account
ID rewrites in this change. Do not Depart before roster/profile verification.
