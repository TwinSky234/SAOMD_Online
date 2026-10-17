# P4.48.69 private Photon development integration

Branch: restore/p44869-original-multiplayer. This is a development candidate,
not a claim that multiplayer, account binding or rewards are restored.

Final test outcome: **in-game integration FAILED**. V6 crashed after connection;
V7 stayed on Now Connecting. Both were removed. The installed ARM64 split on 5595
was restored to the exact P4.48.69 hash and its Activity launched successfully.
No experimental candidate is currently installed in the game package.

## Verified native transport

On 2026-10-17 the original SDK embedded in P4.48.69 was executed in a separate
Android test package on BlueStacks 5595. Two native clients authenticated to
9b037705-051b-4962-bb0a-0b18097520db, selected Asia, created/joined a hidden room,
observed two players, exchanged reliable event 190 and verified int32 payload
424242 in both directions. Both reached disconnected state 1 during cleanup.
The source is tools/native_sdk_probe; no account credentials or database calls
are used in that probe. A second .NET probe explicitly tested GpBinaryV16/UDP.

## Adapter

client/p44869_private_photon.js configures only the PartyNetwork client. It
recognizes the Party constructor at 0xc9896c, the SDK C1 return at 0xc8a148,
owner+8 embedded client, and derived vtable 0x2278718. Town/Guild clients are
excluded. SDK destructor/address reuse removes tracked clients.

The original app ID and version are replaced during that client's construction.
Its connect parameters use the private app's NameServer and fresh anonymous
development authentication. Historical game authentication is not forwarded.
The offline predicate is allowed only in this Party's connect wrapper at return
0xc8a334; the global offline function and native bytes remain unchanged.

The original UI reaches local player-property updates while the native SDK stays
disconnected with zero service activity. After that observed co-op request, the
current adapter calls only the original per-object networking-enable setter on
the existing nativeRender thread. It observes original PartyNetwork updates but
does not call complex game update methods through NativeFunction. The V5/V6
manual update experiment was removed after a crash.
Region selection uses the real SDK, and no Photon state, room result, callback,
actor ID or operation return is fabricated.

## In-game tests and remaining issue

With user approval, only the ARM64 split on test instance 5595 was updated using
the existing signer. App data was preserved. Original P4.48.69 APK is retained
unchanged, SHA256 f20db7fc336b0b5610533c5c1b9531ade374aad183937200a762a81606251b7f.
Instance 5555 has not been connected or modified.

V4 proved Party construction/configuration but never reached connect/service.
V5 reached native states 2,3,4,5,6,8,9 (lobby) and then 22,1 (disconnect). The
original game called Network::disconnect at 0xc8aba0, not a Photon server error.
Static analysis shows Party's create path 0xc996f0 calls 0xc8c7f0; that function
ultimately returns owner+0x321, the per-network enable flag. If false, the create
path clears Party state and disconnects instead of creating the room.

V6 called the original setter 0xc8a284(owner,true) on the co-op request. The user
observed connection followed by a crash. Recorded SIGSEGV faults occurred on the
GL thread at null/near-null addresses. Tombstone backtraces show only x86_64
libhoudini.so frames, not the responsible ARM64 game function. This does not prove
whether the fault was caused by native reentry, a missing game contract, or another
game/translation issue. The signed V6 SHA256 is
fd1fac4ff3a187fc3fe7d025d3e17df7589f4f9dc9482c3206bac3531f2c1b4c.

V7 removed manual connect/update NativeFunction calls entirely and retained only
the original enable setter. Live capture confirms adapter installation, Party
construction, a real profile update request and networking enablement. No original
Party update or SDK state transition followed; the user remained on Now Connecting.
This isolates an additional missing engine scheduling path. Its signed SHA256 is
57dd9ef0cf8d11c04a681ca29792221c17780fa3347c044ffc49cb9ca2fd15a0.

The next implementation must restore Party scheduling through the native engine
and establish the ARM64 callback/room initialization failure with fresh diagnostics.
Do not suppress disconnects, fake SDK state, or reinstate the crashing manual pump.

## Bounds

The original boot bytes remain an exact contiguous suffix; the adapter runs first
to verify instruction prefixes before historical diagnostic hooks patch them.
The builder pins source APK/native/boot hashes, preserves every non-boot payload,
checks ZIP CRCs and refuses output overwrite. Source tests cover prefix/config
guards, constructor scope, callsite/thread scope, unrelated clients, retired
clients, activation timing, and absence of manual native connect/update calls.

The current connection is anonymous development access, not database-backed
Photon identity. The local Python custom-auth provider is tested, but Photon Cloud
still needs a reachable HTTPS provider and the Android ticket requester. Two
complete game clients, original room properties, battle start/combat/disconnect,
quest start/save and authoritative rewards remain unvalidated. Do not enable
rewards or describe this candidate as a complete online restoration.
