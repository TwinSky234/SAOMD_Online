# Native result records: isolated device check

Scout Preview v3 was confirmed on BlueStacks by the capture
`scout-v3-20260925-033925.jsonl`: scene 10/page 102 returned success, the native
list callback delivered one banner (requestType 105), and two draw calls reached
the disabled handler. The screenshot shows the character tab and 25/275 buttons.
The empty banner artwork is expected. No backend draw was submitted.

`client/native_scout_result.js` prepares owned native result vectors but does not
call GameApi or an animation. It preserves each full character map instead of
reducing a result to an ID/rarity pair. This map is needed by character hydration.
The startup test builds one and eleven temporary records, reads their scalar
fields and retained map aliases, then releases both batches. Synthetic IDs never
reach a character lookup, inventory callback, wallet or backend.

## Binary evidence

The same build-555 executable fingerprint gate applies before any native call.
- Parser `0x1335ed0`–`0x1335ef8` copies scalars, invokes the native map copy
  constructor `0xb0c230` at record +0x28, and stores the final flag at +0x50.
- Vector stride is 0x58 (`0x1335f18`).
- Signed/unsigned scalar layout is master_data_id +0x00 (u32), user_data_id
  +0x04 (i32), character_replace_item_id +0x08 (i32), item_type +0x0c (u32),
  amount +0x10, total +0x14, animation_rarity +0x18, replace_item_amount +0x1c
  (i32); boolean bytes are +0x20/+0x21.
- Native vector destructor `0xc04328` frees each retained map and the native
  allocation. Only its vector header uses Frida memory. No borrowed input map
  survives JSON codec cleanup; the copy constructor creates the retained map.

This check intentionally does not invoke response parser `0x1335974`: that
parser emits a network-completion event through `0xd0de44` before parsing. An
isolated record test should not pretend an actual network request completed.

## Device procedure

Use `downloads/SAOMD-Scout-Result-Check-v1.zip` with the existing `-ScoutPreview`
command. The new event is `native-scout-result-test`, accepted true, counts [1,11].
If it fails, startup aborts before preview installation. Open Scout and press
the single button once; if a confirmation appears, confirm once. The request
remains blocked but now logs its numeric arguments and selection-vector length.
This supplies the actual route/step/count profile needed for later integration.

The native callback, animation enums, wallet reconciliation, complete character
hydration, save persistence and backend retry handling are still outstanding.
A passing record test is not an end-to-end draw or proof of correct item enums.
No backend balance or inventory changes are made by this check.

## Local verification

Seventeen Node tests pass, including result cleanup on partial failure, rejection
before allocation, one/eleven-record round trips, independent retained maps, and
use-after-disposal rejection. The result tests use a native-memory mock; ARM64
copy/destructor execution requires the device test. Python capture code compiles.
