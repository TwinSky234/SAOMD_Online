# V94: missing original UserItem construction verified

23 October 2026. V94 ARM splits are installed on both authorized clients, 5595
and 5555, with their V89b bases and application data retained.

## Live result

5595 PID 6887 entered Town, opened Items and returned. The bridge constructed
original objects for 50001, 50002, 50003, 50005 and 2003, preserving the existing
50004 object. Its GameApi-owned vector readback returned exactly:

| Item | Quantity |
| --- | ---: |
| 2003 | 25 |
| 50001–50005 | 0 each |

The receipt scope is `native-earned-item-readback`, mapped owner 100000001,
process 6887, `complete_master_coverage: true`, `missing_zero_item_objects: []`.
This coverage means every object in the delivery plan exists; it does not mean
every master item is owned. The server has not granted new items in this test.
5595's selected-party file still specifies formation 2. The new code contains no
formation or member writes; members were not independently re-read from native
memory in this test. 5555 installed and started V94; its native delivery and
co-op result trace remain pending.

## Construction and ownership

V93 used recovered original code but rejected its temporary descriptor during
range enumeration. V94 trusts only the retained `Memory.alloc(24)` descriptor
created by this module. Game vector buffers and item objects retain the bounds
and readability checks. V93's failed preparation was cleaned up before install.

Before any original quantity changes, every planned ID is checked through
original DataApi master lookup 0xb36fd4. Missing items use the game's allocator
0x97aeb0 for 48 bytes, original protected-value constructor 0xb6330c at object+8,
and protected setter/getter 0xb383d8/0xb2d224. Each constructed ID and amount is
read back before publication.

The bridge copies the old pointer vector using original 0xe39058, appends only
new objects through original 0xc8316c, and validates the staged IDs and exact
pointers. Existing object pointers are preserved. After validated quantities,
the staged descriptor replaces the GameApi item vector at +0xc8 on the existing
Town SDK callback. Only the old pointer buffer is freed; the game assumes
ownership of the newly constructed items. Failure before transfer frees the
staged buffer/new objects and rolls existing quantities back. No GameApi fetch
flag, profile, character, selected-party, base DEX or game ELF is patched here.

Construction is capped at 64 missing objects per application and 4096 total
entries. An unsupported master or larger batch rejects before allocation.
The worker still requires an authenticated, complete, fresh, process/account-
bound inventory snapshot with the pinned item-master SHA-256.

## Verified-rules-only requirement

The user explicitly chose **only verified original rules**. Do not activate the
suggested independent /10000 rolls or host-pays-at-Depart policy. Those are not
verified original rules. Zero-cost dynamic key events, key spending, random
loot, equipment, event-point awards, mission key claims, EXP distribution and
new progression writes remain pending their actual contracts.

The recovered clear bases are known from quest_level: 4202021/master difficulty
2 lists gold 1908, rank EXP 60, character EXP 228; 4233025/difficulty 2 lists
8488/130/520. These are not yet credited. Native difficulty, stage sequence,
boost handling, character EXP distribution and the result/save handoff must be
kept distinct. Do not treat an offline DummyDriver result as an official reward
or apply main-story progression rules to event quests.

A normal free co-op completion on 5595 was requested to capture the actual
original save/result payload. No completion evidence exists from this test yet.
Both clients should remain open afterward. The V88 repository remains unrouted,
its SQL candidate remains undeployed, and no live database mutation was made in
this checkpoint. Main-story prerequisite behavior already present is retained.

## Validation

- 30 targeted JS/PostgreSQL-WASM checks pass, covering construction failures,
  object identity, quantity rollback, replay, account/process binding and
  formation preservation.
- Eight executions of the pinned game's actual ARM64 vector copy/append code
  in Unicorn pass. External allocator/free/memcpy are stubbed. These tests prove
  pointer/capacity/buffer behavior; the native constructor was instead validated
  by the live Android quantity readback above.
- Runtime opcode guards include the added constructor/vector/master sites.
- Both APK signatures and alignment checks pass with the existing certificate.
- The packager verifies only libsaomd_boot.js.so changed from pinned V89b ARM
  inputs. The game ELF remains
  `16a644657ea2f563145cc84427fdef892720b61f034413e02d61ed23e03de3c6`.

Signed installed ARM SHA-256:

- 5595: `a98150c749aab7425edac7b3cc091a6cb61382a18d6c8f7d99fbfa74b818980d`
- 5555: `edd05071106b84dc21befac1becea52949d278d98c714f24929c15dcfdd5d334`

Reproduce vector tests with pyelftools/unicorn available:
`python tools/verify_native_item_vector_v93.py /path/to/pinned/game.so`.
Run targeted JS/PG tests with `node tools/quest-run-tests/run.mjs` after installing
that tool folder's pinned dependencies.
