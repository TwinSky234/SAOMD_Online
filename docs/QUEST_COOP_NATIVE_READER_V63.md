# V63 â€” isolated native Party UID reader, runtime connection investigation

**Historical checkpoint. Follow-up proved the private route and same-room joins; see [V64](QUEST_COOP_HOST_RECORD_V64.md) and [V65](QUEST_COOP_PEER_PROFILE_V65.md) for later evidence.**

V63 replaces the rejected V62 shared `Object::getData` interceptor with two
build-time Party-only BL redirects. This is an experimental candidate, not a
verified co-op avatar or battle restoration.

## Change and guards

`tools/build_party_uid_reader.py` requires the actual packaged V56 native image
SHA-256 `dfb3bf429bceca1094c9b77889640bd125047bbfa46baff78d8a937266687471`.
The older standalone `native-town-id-v34f.so` omits the working Shop changes and
is deliberately rejected. An initial build attempt caught this mismatch before
installation. Shop routing at `0xb23908`, the billing-query correction at
`0x122edb8`, and the original shared getter remain unchanged.

Only calls at `0xc9a274` and `0xc9bfa0` are redirected to a helper in verified
empty RX padding at `0x21c2910`. It calls the original getter at `0x16ec128`
exactly once. When the existing native identity record is initialized and the
returned ID equals this account's wire ID, it returns the record's local-ID
pointer. Other IDs, null results and uninitialized mappings pass through. SDK
objects are not rewritten. Program-header location/order/count, file size and
imports are preserved; the RX segment extends within its existing final page.

Patched native SHA-256:
`0c64a87b3c3ac1db579145ed59e43f41a56b5f16b85e37124f28d6b5bf709676`.

The JS adapter publishes distinct authenticated IDs at the original co-op UID
property writers, aliases only the local actor in the game's Party roster, and
requests automatic slot assignment with zero rather than the Party Number.
Native GameApi ownership ID remains unchanged. The compiled V60 bridge remains
byte-for-byte unchanged (SHA-256 `a37c442d480d2d5464ae7fafd0396268ee9284205bf4d2c74caed7304a7c2120`).

## Validation and limits

- Actual ARM64 helper, original getter and patched calls executed in Unicorn:
  32 cases across two ASLR bases and both callsites. Own inline/heap IDs, peer,
  zero, absent data, unpublished mapping, wrong vtable and a 64-bit local ID
  checked. Stack/callee-saved registers, SDK objects and mapping preserved.
- 38 targeted JS checks passed, covering account isolation, serializer scope,
  roster aliases and existing Town/Scout/Shop contracts. These are not proof of
  native runtime rendering or battles.
- Signed V63 installed on both 5555 and 5595 using partial split replacement;
  existing bases and app data preserved. Both passed startup/frame 300.
- User reported the next Town/co-op attempt did not work. Logs showed SDK state
  2 on both game clients without progression to region selection or a joined
  party. Both test processes remained alive during the recorded attempt.
  The prior V62 illegal-instruction fault was not observed in this attempt.
- The outgoing co-op serializer published distinct IDs 100000000 and 100000001.
  This alone does not verify room properties, roster assignment or avatars.
- A separate .NET Photon probe passed create/join and reliable events. More
  importantly, the isolated Android probe using the game's own native SDK also
  passed two-client join and reliable events on 5555 at 22:38:08 on October 19.
  These synthetic probes do not use game account files or prove game integration.

The original game's unauthenticated connect branch still builds the historical
server literal `taxbizgf.room-defrag-eu.wrightflyer.net` and calls the SDK with
server type 1. The development adapter is intended to replace that with
`ns.photonengine.io:5058`, server type 0 and fresh anonymous auth. In the stalled
game trace, old observers logged entry into SDK connect, while the development
adapter's accepted/rejected marker was absent. That is a routing/hook hypothesis,
not proof that the original endpoint was actually contacted.

A follow-up diagnostic adds bounded markers for tracked/ready client status and
completion of the private route rewrite; no auth values, keys, tokens or room
payloads are logged. It is installed on 5595, pending Town entry. 5555 retains the
initial V63 candidate. Do not certify avatars, stability, Ready/Depart, battle,
drops, rewards or full original-online behavior from these results.

Initial signed V63 split SHA-256:
`c9a645611a56d29aaae5f06cd4fdf1f890646e91eeef52af49d3c00434de3f94`.
5595 connection-diagnostic split SHA-256:
`751b82af574beae8a4dc81b60d4dad736ae6ba04fb1ed5714a839987018175ab`.
V61 rollback split remains available, SHA-256:
`c6c2e6dace39b42961e9754b21e42056ef4be22c0dd283d434151966f06e1f03`.
