# Town account identity bridge — V33 investigation

18 October 2026, Singapore time. Branch `restore/p44869-original-multiplayer`.

## Verified problem

Both clients shared Town 22012 with two Photon actors but duplicate native UID 1.
V29 caught the specific FieldHorizontal invalid controller dispatch on both
clients; one avatar disappeared. This is not evidence of correct remote avatars.
5555 also restarted after a later GL-thread SIGSEGV during reconnect at
01:33:47.328, so V29 does not establish all reconnect crashes are fixed.

The fresh Java audit on V30 authenticated both original installation accounts
without returning their credentials to JNI/GumJS. It measured:

| Instance | Native owned-character rows | Owners matching native UID 1 |
|---|---:|---:|
| 5555 | 9 | 9 |
| 5595 | 41 | 41 |

Each app received a different persistent server numeric ID. Changing only the
global game UID would make these existing owner references inconsistent.

V30's independent observer was installed before the private adapter's opcode
checks, invalidating its Town update prefix. The adapter disabled itself.
V30 verified authentication and ownership only; it did not test multiplayer.
V31 uses the adapter's existing validated hooks instead of a competing hook.

## Deployed additive backend

Migration `private_multiplayer_numeric_identity` creates the private
`saomd.multiplayer_identities` table. Its UUID primary key references the original
account; its unique server-generated numeric ID is within 100000000–2147483647.
The range avoids the offline placeholder and remains exact in 32/64-bit clients.
There is no UUID truncation, hash collision fallback, inventory-ID reuse,
client-selected identity or renumbering on retry.

The separate `saomd-multiplayer` function v1 accepts the original opaque
installation bearer and checks its SHA-256 against registered accounts.
`POST /identity` accepts only protocol 1/build 555 and allocates or returns that
authenticated account's mapping. `GET /identity` is read-only. Responses include
the caller's public account receipt and numeric mapping, never a credential,
wallet or inventory. Existing game API v29 was not redeployed. Readback matches
the prior source snapshot after trimming the snapshot's extra trailing newline.

Validation: transaction/rollback schema test mapped two accounts to two IDs and
preserved both IDs on retry; public/anon/authenticated table access was denied.
The applied table has RLS enabled. Both no bearer and a synthetic invalid bearer
returned HTTP 401. Both real Java clients authenticated successfully, and database
readback confirms two accounts and two distinct, bounded IDs after app restart.
Deployed identity function readback matches all three local source files.
The advisor's RLS-without-policies information is intentional for this server-only
table; no public client policy or grant was added.

## Installed V31 native boundary

The new Java class is added as classes3.dex. Existing classes.dex, Scout gateway
classes2.dex, manifests and original payload files are preserved byte-for-byte.
The original identity/credential classes are not recompiled. Java calls the
installed gateway's pinned private receipt/credential methods internally and
keeps the bearer out of native memory, GumJS, logs and new files.

The mapping fetch starts on the existing cold JNI initialization hook, on an
app-owned HTTPS worker. Town uses a separate `town-dev-v2` development namespace
so older clients advertising placeholder IDs cannot silently join the new test.
If the fresh mapping is unavailable, the scoped online gate does not open.

Only the original Town `uid` serialization call returning to 0xc8a370 receives
the server ID. The replacement is a separate temporary uint64 value; the source
native value is not overwritten. The Photon nickname is the numeric ID too,
which preserves the original client's numeric fallback contract.

After the original roster reconstruction, only the entry matching the local
actor (owner+0x318) and the exact published server UID is translated back to the
existing local UID. Other actors retain their distinct server IDs. This is a
network/local namespace translation, not a rewrite of account progress or native
character ownership. GameApi+0x80 and UserCharacter+0x68 remain unchanged.
The original FieldHorizontal crash guard and Scout recovery are retained.

Installed ARM64 split SHA-256:
`26e37b024f6cf062b044e74b4896301fdc1594cbb49af9f6e47cc4a19904f444`.
Installed additive bases remain V30:
5555 `f4759c5380cfc75f7b0b88fdd6e8e82d78b17b1045244d47b10beb9a04289acf`;
5595 `27d75db94938556f55b47b18b67800a6a8b8e02b964700679c583a935d1f47e1`.
All signatures v1/v2/v3 verify against the existing debug certificate. Updates
preserved app data. Both V31 clients passed JNI binding and 300 startup frames;
both re-authenticated their existing mappings before Town entry.

## Acceptance still pending

V31 subsequently failed the user test: avatars were still missing and 5555
crashed during reconnect. Logs at 02:02:38.089 and 02:02:56.808 show fatal
SIGSEGV on recreated GL threads. Later shared-room rosters still reported
two actors and one duplicate UID. There were no wire-identity-published or
local-roster-alias markers. Therefore the original serialization helper hook
did not establish a mapped outgoing ID; the missing avatars cannot yet be
attributed solely to an additional remote-profile packet problem.

V32b replaces that helper hook with a scoped original GameApi getter return
projection at return address 0xc8a340. Static disassembly of the entire original
connection routine shows it consumes only UID at +0x80, name at +0x88..0x9f and
flag at +0xa0 from that return. It then overwrites its saved pointer with a
stack address. The projection allocates a zero-filled 0xa8-byte read record,
copies only the 0x28-byte UID/name/flag range, and replaces its numeric UID.
It does not copy the rest of GameApi, invoke methods/destructors on the record,
or overwrite the actual singleton. Source/opcode guards and tests isolate this
to the exact original Town connection caller; other getters return unchanged.

The Java mapping is now cached by the existing Town-update observer. Connection
callbacks read only the validated process cache and bounded native memory;
they no longer invoke JNI from inside the connection callback. Added bounded
markers record the actual caller and mapping readiness before claiming a wire
projection. The self-actor alias and original crash guard are retained.

V32b ARM64 split SHA-256:
`ee265c7820d0acd9afa2d422b8c518409e2fe1be3c1730383e828bd4ba304b0f`.
It is installed on both instances, with the same additive V30 bases and app data
preserved. Both fresh processes passed original JNI binding/300 startup frames
and re-authenticated their existing database mapping. New reconnecting diagnostic
captures are `SAOMD-v32b-native-5555.log` and `SAOMD-v32b-native-5595.log`.
Town/identity acceptance remains pending; V32b is not a proven avatar fix.

The V32b user test failed on 5595. At 05:21:25.106 the connection hook recorded
the expected getter caller 0xc8a340 with mappingReady=true, but no projection
completion marker followed. At 05:21:26.193 another GL thread failed with
SIGSEGV while the SDK was in state 5, before the room callback. On restart,
5595 again reached the expected read marker, joined as actor 2 and still
measured two actors/one duplicate ID at 05:21:51.960. This does not establish
that the getter return replacement ran. The native callback mismatch and
pre-room GL-thread crash remain unresolved; database authentication succeeded.

V33 removes the shared GameApi getter interceptor entirely. It uses only an
entry hook at the original next instruction 0xc8a340 (MOV x21,x0), with pinned
bytes f50300aaa04302d14a92f397. The hook validates the Town owner in x19 and
the original readable account record in x0, constructs the same bounded
UID/name/flag read projection, then sets the current x0 register before the
original MOV. It has no onLeave callback and does not intercept other GameApi
getter consumers. Tests assert this entry-only dispatch, isolation from other
owner types and preservation of the original UID value. The existing native
Party Number repair already uses an entry-only instruction-site/context hook;
that precedent does not prove V33's CPU register replacement on Android.

V33 signed ARM64 split SHA-256:
`5c1689870fb4858849f034e6784b7eeb4406a3d0a32453a2a8179ad1021e1f0a`.
Installed on both authorized devices with data retained and unchanged V30 bases.
Both fresh processes passed JNI binding, mapping authentication and frame 300.
5555 additionally logged a growthbeat-thread HTTP initialization exception;
subsequent frames used the same PID. That analytics exception is distinct from
the reported native GL-thread failures and has not been silently suppressed.
V33 first-client Town entry on 5595 is pending. Shared-room/remote avatar
acceptance and all-crashes-fixed claims remain unestablished.

54 targeted Node checks passed, including exact serialization callsite isolation,
local-only aliasing, other-actor preservation, unavailable-identity gating,
original JNI behavior and Scout ownership/recovery. These model checks do not
establish actual remote avatar rendering.

The requested next run must first show a V33 single-client projection marker,
then both clients accepted into the same V33 Town,
two native roster actors with zero duplicate IDs, and working local/remote avatars
without a fatal exception. If remote profiles still carry placeholder identity,
their original packet/profile hydration boundary must also be mapped and tested.
That has not been assumed or bypassed here.

Photon connections remain anonymous development connections: an authenticated
mapping fetch is not Photon custom authentication or server-authoritative peer
authorization. Co-op identities, peer profile hydration, battle synchronization,
name onboarding, the full downloader and original rewards/progression remain
unfinished. No paid draw, purchase, reward grant or native save reset was made.


## V34d static native bridge: startup verified, Town test pending

V33's requested single-client run reached a successful Town room callback on
5595 at 05:39:18 with the same live process, actor 1/error 0. It did not emit the
wire-projection marker. It therefore did not establish the account mapping in
the actual native player property; the earlier getter/instruction interceptors
are not accepted as a proven ID fix.

V34d bakes two branches into the native library before Houdini translation.
They replace only the UID loads at 0xc8a358 and 0xc8a3b4. The original load runs
first, and the wire ID is substituted only when the owner has the exact Town
vtable, the source local UID matches the published record, and the mapped UID
is nonzero. Other owner types and unavailable/stale records return the original
value. Neither GameApi+0x80 nor character-owner IDs are overwritten.

The final native library uses checked zero padding at 0x21c27f0 for its code,
a 17-byte signature at 0x21c28f0 and a 24-byte mapping record beyond the original
BSS at 0x26764f0. Existing RX file/memory coverage and RW zero-fill length are
extended within their existing pages. ELF header, program-header location/count/
order, original allocated sections, dynamic imports/relocations and other file
bytes are preserved except the two ID loads, those segment lengths and the
previously zero padding. No writable executable segment is introduced.

Earlier V34/V34b appended-header candidates failed Android loading with
"missing PT_DYNAMIC" on 5595. They were each removed by a data-preserving
rollback to V33. An explicit relocated PT_PHDR did not resolve BlueStacks's
failure. V34c kept the original loader layout and loaded successfully, but its
adapter guard incorrectly compared a 16-byte read with a 17-byte signature.
V34d fixes that length and adds a complete-profile regression case. The failure
history remains in the native log; these candidates are not supported releases.

V34d signed ARM64 split SHA-256:
`f32463eb65f69d67c2b122419ab888ceb741198df6f1c1bef6fec05bbcec87bf`.
Native SHA-256:
`482f1e6b243f4b732b76e3bbfdccabfe73f4d8a3b8e6250eb71d818dc09a0a58`.
Installed on **5595 only**; 5555 retains V33 and must stay at title for this test.
Existing additive V30 base/DEX and account data are retained. At 05:57:47-55,
process 2015 passed static guards, JNI binding, authenticated mapping and 300
render frames with no observed native fatal error during that startup interval.

Validation: 57 targeted Node checks and 10 Python checks passed. CPU emulation
executed the actual compiled ARM64 branch/stub bytes in 16 cases, including
fallback, minimum/maximum mapped IDs, wrong owner, ID drift and 64-bit identity
checks. All other registers, stack, flags and source memory were preserved.
Build checks preserved every undeclared APK member; APK alignment, signatures
v1/v2/v3 and the existing signing certificate were verified.

The pending acceptance is an actual Town run showing a published mapping slot,
then `town-wire-roster-identity-readback` with wireLocalMatches=1. Only after that
should a matching second client enter the same development namespace. Remote
avatars, two-client stability and full original restoration remain unproven.


## V34e database-content regression fix

The user reported that V34d brought back unwanted offline content. The V34d
static record extended the final native LOAD end by 24 bytes, from 40,330,480
to 40,330,504. Thirteen legacy exact module-size declarations in the embedded
roster, owned-character factory, compact formation and UI bridges still pinned
the earlier size. Their rejection prevented the database-owned bootstrap from
running. Startup and Photon adapter checks alone did not cover this regression.

V34e changes exactly those 13 declarations to the new exact size, only for the
pinned native SHA and record RVA. No size inequality, native instruction check,
account validation, source asset or roster filtering rule is relaxed. Packaging
compares V34d with V34e byte-for-byte: only the boot member changes, and that
change is exactly the 13 verified declarations. All other APK payloads,
including the native library and DEX, are identical. Three build-compatibility
regression checks passed, including unknown-library/count rejection and
preservation of native offsets/opcode pins.

V34e signed split SHA-256:
`d79189c139d3271488342db125875212d55f61dca1221921171297768e7fe4e5`.
Installed on 5595 with app data preserved; 5555 is untouched and remains V33.
At 06:03:29 the original authenticated roster filter, Scout owner factory and
compact formation bridge all attached. JNI binding, mapping authentication and
300 render frames followed. At 06:04:19 the original native constructor
confirmed ownedCount=41, accepted=41, skipped=913, wantedMissing=0 and
localWriteFailures=0. The saved account roster is admitted through the original
constructor instead of the 954-entry offline source. The visible balance is
still 1000. No draw, purchase, reward or save reset was performed.

The current Town trace still reports authenticated-identity-not-ready and has
not shown the static mapping slot/readback acceptance marker. Re-enabling the
authenticated roster fixes the offline-content regression; it does not prove
Town ID publication, remote avatar hydration or complete multiplayer.
