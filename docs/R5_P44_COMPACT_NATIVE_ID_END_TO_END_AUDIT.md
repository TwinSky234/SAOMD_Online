# R5 P4.4 compact native-ID end-to-end audit

Date: 2026-10-01 SGT

## Goal

Use one native local-owned identity contract for every legitimately owned character, including characters acquired later through Scout. This is not an Alice-only fix.

Identity namespaces remain distinct:
- masterId: original catalogue identity.
- backendOwnedId: Supabase ownership-row identity.
- localId: native UserCharacter+0x10 identity consumed by original game code.

Canonical policy: Kirito master 11001 = local 1. Every non-starter owner is ordered by immutable acquisition/backend-owned ID and receives compact locals 2..N. Existing owners may never be renumbered in-process. Backend-owned IDs must never be copied into UserCharacter+0x10.

## Pinned original ELF audit

The user's original build555 ARM64 ELF was recovered from the original before-arm64.apk.

- libcocos2dcpp.so SHA256: 71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952
- GameApi character vector accessor 0xDDA7F0 = ADD X0,X0,#0xE0; RET.
- whole executable direct BL callers of 0xDDA7F0: 21.

### Central formation lookup

Original 0xDDAC2C first searches GameApi pointer vector +0xF8, then +0x110, comparing the first u32 of each formation record with the requested formation ID and returning the matching record pointer or null.

Whole executable direct callers of 0xDDAC2C: 24.

### Formation vector

Original 0xDDAED0 = ADD X0,X0,#0xF8; RET.
Whole executable direct callers of 0xDDAED0: 21.

The central formation helpers also search the alternate GameApi formation vector at +0x110. The runtime bridge therefore normalizes BOTH +0xF8 and +0x110 collections whenever a central formation API is crossed.

### Six formation character local-ID fields

Static original code proves a formation record carries six character native local-ID fields:
+0x10, +0x14, +0x18, +0x1C, +0x20, +0x24.

Evidence:
- 0xE90F14 resolves current formation via 0xDDAC2C then compares its first three IDs with UserCharacter+0x10.
- 0x11AC7DC resolves through 0xDDAC2C and compares all six IDs.
- 0xFA18B0 obtains the +0xF8 formation vector and compares all six IDs against UserCharacter+0x10.

Therefore changing only visible Party Slot 1 is insufficient to migrate a legacy local ID. Hidden/sub/secondary formation members can retain an old identity and later be consumed by Party or battle code.

## Actual-device battle correlation

The prior Alice battle capture observed original character-vector caller 0xDAC434. In the same original native routine, 0xDAC294 calls formation get/create helper 0xDDAC90, 0xDAC2C4 calls formation get/create helper 0xDDADB0, and 0xDAC2F4 calls formation-vector accessor 0xDDAED0 shortly before 0xDAC434 calls character-vector accessor 0xDDA7F0. Static whole-ELF counts are 5 direct callers each for 0xDDAC90 and 0xDDADB0.

This establishes a direct formation source on the previously observed battle route. The bridge therefore covers a native boundary used by actual battle runtime, not only a Party UI candidate.

## All character-vector consumers

The owned native hydrator now synchronizes at **all 21** direct original
GameApi+0xE0 character-vector BL callers from the pinned ELF, not only the
earlier three UI/bootstrap callers.

The exact list includes the device-observed battle caller 0xDAC434. Before
each original caller consumes the returned vector, authenticated ownership is
checked and any missing legitimately owned UserCharacter is constructed with
its canonical compact local ID. Per-vector/epoch readback caching prevents
repeat mutation after the vector has been verified.

This closes the same-process future-acquisition gap: a newly Scout-owned
character can be first encountered by battle or another native reader without
requiring Member Selection to be opened first.

## Runtime architecture

### Canonical registry

client/r5_compact_native_registry.js maintains masterId / backendOwnedId / compact localId and rejects duplicate identities, non-canonical ordering, pre-existing owner renumbering, owner-count regression, and ambiguous backend/native numeric collisions.

Translation is generic:
- zero remains empty;
- already-compact IDs remain unchanged;
- an exact current authenticated backendOwnedId maps to that owner's compact localId;
- unknown/non-owned values remain untouched.

### Publication at every ownership lifecycle

The registry is republished by authenticated boot cache, fresh verified owned profile, cached-owned restore, and Scout recovery/post-acquisition ownership plans.

A third/fourth/etc. character acquired during the same process therefore becomes available to formation/battle translation immediately.

### Formation / Party / battle bridge

client/r5_compact_formation_bridge.js hooks both original central boundaries:
- 0xDDAC2C: normalize a returned matching formation record before its original caller consumes it.
- 0xDDAC90 and 0xDDADB0: normalize both GameApi formation vectors and each returned get/create record; these helpers are directly present in the observed battle routine.
- 0xDDAED0: normalize both +0xF8 and +0x110 formation vectors before original vector callers consume them.

For each of the six fields, it rewrites only:
current authenticated owner's legacy backendOwnedId -> same owner's compact localId.

It does not special-case Alice, map arbitrary unknown IDs, rewrite UserCharacter+0x10, import offline characters, call a native-save API, write the backend, or submit a Scout draw.

## Future-owner invariant

For an append-only backend identity sequence, existing compact IDs remain stable and each new owner receives the next compact ID. Boot, cached restore, Scout recovery/delivery, Party formation and battle formation consumers all use the same registry.

Unit coverage stress-publishes up to 100 owners in shuffled inventory order and requires every prior mapping to remain stable after every growth step.

## Device acceptance boundary

Source/static coverage is end-to-end for the identified native identity boundaries, including the formation source correlated with the previously observed battle route. This is not yet a claim that every route is device-proven.

The next device acceptance should be one consolidated run:
1. fresh launch / Town;
2. open Party;
3. select Alice as Slot 1;
4. return Town;
5. enter battle and perform gameplay;
6. complete battle and return Town;
7. fully restart;
8. verify Alice remains selected and Party opens.

Charged Scout remains OFF. A later real new-character Scout acquisition is still required before calling future acquisition behavior device-proven, but no additional per-screen ID architecture should be needed for that owner.
