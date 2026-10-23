# V92: live item-cache diagnosis

23 October 2026. V92 ARM split is installed on 5595 only; its base remains V89b.
5555 has not been updated beyond V89b in this checkpoint.

## Observed result

V90 retried the original item fetch from the existing Town SDK callback, but no
original item-response interception or native receipt appeared. V91 instead
inspected the original GameApi-owned cache. It contained one object and refused
the complete plan before writing anything.

V92 records item IDs as well as cache size. User-entered Town on 5595, PID 5379,
produced:

- native cache: one original UserItem, master ID **50004**;
- saved authenticated account inventory: item **2003**, quantity **25**;
- rejection: `Positive earned item missing from original loader: 2003`;
- no `delivery-readback.json` receipt;
- selected-party file still `{"version":1,"wire":"100000001","id":2}`.

This proves a native object-coverage mismatch. It does not prove a delayed
network response, successful delivery, completed key support or a database grant
failure. No quantity was written in this run because coverage validation rejects
a missing positive balance before calling any setter. The bridge has no
formation/member writes. The saved selection remained 2; full member contents
were not independently re-read in this test.

## Changes and safeguards

The queue retries readiness on the existing Town callback; it adds no JNI/render
hook. V91/V92 do not force the item refresh byte or call fetch themselves. V92
separates absent zero-balance key objects from positive deliveries. Absent zeros
are explicitly reported in a receipt if other existing objects can be updated;
they do not count as complete native master coverage. A missing positive item
still rejects the whole update. Present quantities use the original protected
setter and immediate getter readback, with rollback on failure.

No native object is allocated, removed or inserted by this candidate. Original
GameApi ownership, native ELF, formation module, profile code, Scout and base
DEX are unchanged. New drops, key spending, quest grants and progression writes
remain disabled; no database mutation or schema change was made here.

## Original construction path and remaining work

Disassembly confirms the offline driver at `0x12bdb48` obtains item IDs from its
stored player-data records through `0x12bdddc` (type 3), validates master lookup
`0xb36fd4`, allocates 48 bytes, constructs protected quantity storage using
`0xb6330c`, and applies the original setter `0xb383d8`. Thus the driver does not
necessarily create every item-master object. Its original response callback
`0xe38e7c` owns replacement of the GameApi vector at +0xc8.

The next implementation must supply missing earned items through a validated
construction/ownership path. It must not reuse a different key object, change
party data, or label a downloaded Java snapshot as delivered. Actual native
completion/save evidence and original reward semantics remain required before
new grant activation.

## Validation and artifacts

24 targeted JS/PostgreSQL-WASM tests pass, including late readiness, reentrancy,
missing-positive rejection, explicit missing zeros, protected-amount rollback,
account/process binding and retained run-ledger checks. These synthetic tests do
not certify native allocation, multiplayer results or actual earned-item
projection. APK alignment/signatures pass with the existing certificate. V92
passed 300 render frames, and the same PID remained alive after the Town trace.

Signed V92 ARM SHA-256:

- 5595 installed: `2cabeec77152ced275cd447fb129c43525e81d895dedb1d982df22b71869c71`
- 5555 prepared only: `74077af8f523b004d2ebfc9f25ea5af3724d55cb8bfe328837d6657bd8748123`

The packager pins its V89b input APK hashes and verifies the boot script is the
only changed APK entry. Game ELF SHA-256 remains
`16a644657ea2f563145cc84427fdef892720b61f034413e02d61ed23e03de3c6`.
