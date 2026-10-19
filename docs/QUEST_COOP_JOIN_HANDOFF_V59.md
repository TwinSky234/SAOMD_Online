# V59: preserve the selected host through the original join handoff

19 October 2026, Singapore time. V59 ARM split is installed on **5555 only**.
Its V58 base remains installed. Host 5595 stays on V58, preserving party 44413.
App data, game native file, compiled JNI/renderer library and backend are unchanged.

## Confirmed V58 result and defect

The user confirmed a live party appears in the original Suggested Parties list.
The screenshot shows host 5595 in party 44413, quest 4202021 (Int.). Search-list
avatar correctness is not established; the thumbnail differs from the host.

5555's trace establishes the wrong-room sequence precisely:

1. 18:00:34.965: original profile update requests the compiled co-op pump.
2. 18:00:34.979: the directory join request targets **44413**.
3. 18:00:34.983: before its response, the pump initializes old quest **4022008**
   and starts the Photon connection.
4. 18:00:35.324: authenticated admission returns host quest **4202021**, room 44413.
5. 18:00:35.485: the still-uninitialized native join path runs **roomCreate**.
   It generates **68843**, and the client becomes actor 1 of this new room.

The new number is not merely a label error. The actual client created another
Photon room and advertised the wrong quest. The original join callback also
branches through GameApi's room-metadata fetch `0xde584c` for this quest. Its
driver slot 0x1a8 is another RET-only offline implementation, so its completion
and the original join event never arrive. This supersedes V58's incomplete
assumption that invoking the first join callback completes initialization.

## Correction

- A Party-only coordinator defers the compiled frame request until the current
  render pass has classified the operation. Pending joins pause the pump using
  its existing retire/track bookkeeping APIs; this neither destroys the native
  SDK object nor changes the compiled bridge. Town tracking is preserved.
- Successful admission selects the host's verified QuestLevel through original
  context method `0xd5e3b8`. The catalog difficulty is checked and the protected
  selected-quest getter is read back. This restores the full volatile selection
  rather than writing a raw protected ID or changing the saved account.
- During that accepted join's synchronous callback only, `0xde584c` receives the
  already authenticated matching room metadata. Original RealDriver fetch parser
  `0x1346c14` allocates/initializes the CooperativeParty model. Original GameApi
  fetch callback `0xe30004` takes ownership at GameApi+0xc50 and invokes the
  original borrowed `std::function<void()>` completion. Its storage at +0x20 and
  virtual call at +0x30 were checked against the native implementation. It is
  never retained past the synchronous caller's lifetime. Other metadata requests
  fall through to the original function.
- The original join event must initialize PartyNetwork's room key, join mode 0,
  and host quest before the coordinator releases its frame request. Pending,
  failed or mismatched joins cannot fall through to the create path.

## Validation and pending test

34 targeted tests pass, including the pending/failure/different-number/different-
quest/create-mode barrier cases. Builder preserved original native/renderer and
undeclared payloads. APK alignment and v1/v2/v3 signatures verified.

Signed V59 ARM SHA-256:
`6df8a20411a15243405b1969afcc3b93ef2fffda9d14a5e29b3a9110e0abc483`.
5555 PID 9999 reported `quest-directory-adapter-ready`, accepted the existing
identity handoff and passed frame 300. The existing Growthbeat HTTP worker
exception was again logged while this process continued rendering afterward.

5595's room lease continued renewing after this installation. The requested test
is to join 5595 from Find Party on 5555, checking the same number and the real SDK
join callback. No successful V59 join, native metadata completion, peer-profile
exchange or battle is claimed yet. Do not press Depart during this test. Search
Number, native party wire-ID compatibility, avatar correctness, reconnect and
battle/reward integration retain the V58 limitations.

## Subsequent runtime result

V59's handoff barrier passed for room 71856, but original SDK Create still ran
and returned error 32766. Therefore its barrier alone does not prevent the SDK
create path; the earlier wording describes intent, not observed success. The
compiled bridge overwrote the original guest-role flag after the barrier. See
QUEST_COOP_ROLE_CORRECTION_V60.md for the separately validated correction and
remaining native crash limitations. Both instances now have V60.
