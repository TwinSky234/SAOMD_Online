# Town peer character correction - V41 mutual visibility confirmed

18 October 2026, Singapore time. Restoration branch only.

## Confirmed sources of wrong or missing avatars

V38 observed correct room IDs but original TownLogic snapshots still used local
UID 1. V39 translates the snapshot UID at the original caller 0xe83a58. Both
clients subsequently built two player objects. User screenshots confirm one
screen showed a peer, but with a blonde character that differed from the peer's
actual selected character, while the opposite screen lacked the expected avatar.

The original build555 DummyDriver peer-profile implementation at 0x12c0514 is
not a server account profile reader. For every requested UID it creates a User
named Kirito, assigns the remote UserCharacter ID 1 at 0x12c0aac, selects a random
character from the catalog (range selection at 0x12c0b14), and selects a random
level at 0x12c0b84. The original profile/character lookup at 0xc7b2b8 compares
UserCharacter+0x10 with the snapshot's selected local character ID. Thus a genuine
compact local ID such as 20 cannot be interpreted as the generated peer ID 1.
5595's observed selected local ID was 20, catalog master 226010. Manufacturing
another random peer profile cannot resolve that mismatch.

## Candidate behavior

The original type-4 Town snapshot carries three additional byte-keyed integer
fields: 0xc0 protocol version 1, 0xc1 master character ID and 0xc2 native level.
Its existing key 4 retains the selected character's compact local ID. These
public fields are emitted only when that local ID matches the authenticated
compact registry and the original native owned-character vector, owner ID and
master readback. No inventory, credential, private UUID or wallet is sent.

Before original TownLogic receives a type-4 message, the adapter validates its
public metadata, verifies that its UID is a current room peer, and verifies that
the master exists in the original catalog. Remote profile fetches wait for this
metadata. On the original DummyDriver's newly allocated peer-character path,
the bridge supplies the matching character ID, master and level to the original
construction/setter chain. Original getOtherUser results with mismatched
UID/owner/character/master are withheld. Local owners and account objects are
not rewritten. This is a development compatibility bridge, not a recovered
historical account server.

All original Town messages also receive the mapped wire UID in their temporary
network dictionary at the Town send boundary 0xc8c628; Party and unrelated
clients are excluded. This covers movement messages in addition to type-4
snapshots. The peer-metadata cache is bounded to 64 and cleared on reconnect.
The v4 development namespace excludes older clients without this profile bridge.

## Validation and limits

53 targeted Node checks passed, including the new room-peer metadata bounds,
wait-before-profile rule, original constructor arguments, rejected wrong master,
local owner isolation and Party exclusion; 13 Python package/content/ownership
guard checks passed. All 66 adapter native site prefixes match the exact pinned
library. Signatures v1/v2/v3 and zip alignment verify. The unchanged V37 C bridge
is retained; no new JNI/library loading method was introduced.

V41 split SHA-256:
8103c1d85359da5dad399943b88619908fe85b8ff689843b63c34b9dcfefb940.
Installed successfully on both 5595 and 5555 with existing base/classes3.dex,
account data, ownership guards and rollback APKs preserved. The first 5555
transfer failed; a single checked retry succeeded. No account/save reset, draw,
reward grant or database/API deployment occurred.

Both V41 screenshots now show the correct Kirito and Asuna avatars in Town
99560. Native readbacks match peer compact ID 1/master 11001 on 5595 and
peer compact ID 20/master 226010 on 5555. Each built two PlayerObjects,
with two distinct room actors and no duplicate or zero player IDs. The user
confirmed the correct character loaded, but only after about seven retries.
This confirms mutual correct-avatar rendering for this sample; movement and
longer lifecycle stability remain unaccepted. This is not a full restoration acceptance. Photon remains anonymous
in this development application, so the remote peer metadata is not a
server-authoritative ownership proof. Display-name/profile completeness, co-op
battle and rewards require separate validation.

The lifecycle crash is also unresolved: V37 later crashed on 5555 at
12:28:28.140 (process 5216, new GL thread 13025), after its short successful
reconnect sample. V39 failed on new GL threads during reconnect at 12:41:48.101
and 12:42:28.008 on 5555. V40 similarly failed at 12:49:27.715 on 5595, before
room join and before peer construction. The wrong avatar is therefore not
established as the cause of those earlier connection-stage crashes. Fatal
exceptions and stack protectors remain active.
