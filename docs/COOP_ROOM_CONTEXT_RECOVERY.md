# Original party-room entry: confirmed fault and guarded recovery

17 October 2026, Singapore time. Branch `restore/p44869-original-multiplayer`.

## Result

V15 entered the original party-room screen on the authorized BlueStacks instance
127.0.0.1:5595. The selected quest was 4202025, “Graced by Goddesses on the Front
Line (Extra 1)”. The room-created callback returned normally and the process
remained alive after screen capture. This is one-client room-entry validation,
not a complete multiplayer release.

## Evidence chain

- V12: Photon returned actor 1, error 0. The state [0,4,5] dispatch entered the
  Cocos custom-listener thunk 0x1805340. Its game callable was 0xd9d850, a
  std::bind member thunk for QuestBoardScene.
- Static registration at 0xd93648 binds NetworkStateChangedEvent to 0xd994d4.
- V13: that handler requested Quest Board state 807 (0x327), entered the party
  layer creation and failed while constructing its party information view.
- V14: PartyNetwork+0x334 contained quest ID **0**; its following byte was 1.
  QuestBoardPartyInfoUI::init at 0x126caac called the original quest lookup
  0xb237b8 with ID 0 and received null, twice, before the GL-thread SIGSEGV.
- Static code retains the lookup result through stack+0x30 and dereferences it
  without a null check at 0x126e6d4. Its instruction matches the ARM opcode
  retained by the translator tombstone. The tombstone alone still does not
  provide an exact ARM64 PC; the pointer trace and successful recovery are the
  stronger evidence.
- V15: the bridge initialized the missing field to selected quest 4202025 before
  connecting. The same lookup returned readable quest data. Party view, layer,
  scene-state handler, event dispatch and createRoomReturn all returned.
  Subsequent observed SDK state was 15. Screenshot confirms the original room.

This corrects the earlier speculation that empty returned player properties or
missing invented room keys were proven to cause this crash. They were not.

## Recovery scope

The compiled frame bridge receives prefix-checked addresses for the original
context singleton, protected quest-ID getter, master singleton and quest lookup.
On the original GL thread, before its first connection call, it:

1. Reads the selected quest from context+0x1a0 through the original getter.
2. Requires a nonzero signed-32-bit ID and a matching original catalog lookup.
3. Fills PartyNetwork+0x334 only if it is empty.
4. Rejects a different existing quest; it never overwrites it or starts networking.

This is a narrow recovery of missing volatile room context. It does not implement
the complete original HTTP room-creation response. The byte at +0x338 is preserved;
its complete semantic mapping to database difficulty has not been validated.
The bridge still uses the experimental JNI frame pump, not a recovered original
scheduler. Native game code, DEX and the baseline boot suffix remain unchanged.

## Database preparation

The database already has quests, source catalogs, item inventory, progression,
owned characters and formation records. No new database or live migration was
needed for the new read-only `/v1/coop/preflight` source implementation.

It reads the selected quest/difficulty, event membership, four pinned build-555
source hashes, registered owned profile/formation and relevant entry-item balances
in one SQL statement. It validates the result and reports missing Access Keys
before a future client connection. Unknown condition types, inconsistent profiles,
missing catalog rows and ambiguous selections fail closed.

Historical event membership does not prove a currently published event. The route
therefore always reports connection_authorized=false, room_ticket=null and
rewards_enabled=false. It consumes no items. It has not been deployed and the
Android client does not yet consume it. Tests must not be described as completed
database-to-native integration.

The SQL ran successfully against the existing schema using an absent all-zero
player UUID; returned profile/inventory were empty. Only public catalog metadata
was retained as a fixture. Contract validation then used a synthetic owned profile.
No live account credential was extracted and no account/database write occurred.

## Validation and limitations

- Native isolated Android tests passed ABI/lifecycle, missing selection rejection,
  missing catalog rejection, empty quest initialization and conflicting quest
  preservation: SELFTEST_RESULT=0.
- 18 Node preflight/owned-profile tests, adapter/JNI guard suites, and 7 Python
  gate/config tests passed. Changed C compiled with -Wall -Wextra -Werror.
- Signed V15 split: f1aac927d6204237a843c2c2632908e09b29f66447fd31903f71479d43cc974b.
- Bridge: b6112f60650e65d7d23acdf7f2c10b14f9951890b42074ae5487b56d6eee65d7.
- Existing signer and APK v1/v2/v3 signatures verified; game/native/DEX preservation
  verified by builder. Only the authorized 5595 test installation was updated.

The party number is still blank. No second actual game client joined. Departure,
battle events, reconnection, leaving/recreating rooms, account-bound Photon auth,
correct remote player profiles, authoritative item consumption and idempotent
rewards remain unvalidated. The displayed offline roster is not proof of database
ownership synchronization. There is no evidence that every crash has been fixed.

Keep the exact P4.48.69 split available for rollback, preserve app data, and do not
promote the anonymous development candidate as a production multiplayer build.
