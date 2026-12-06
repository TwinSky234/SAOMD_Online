# Client inventory capture before enabling Scout completion

The device log `scout-result-check-20260925-103558.jsonl` confirmed native result
record tests for 1 and 11 items. It also recorded banner 555001, count types 1/2,
route 2, step 0, other 0 and an empty numbers vector. No draw was committed.

## Completion handler findings

The original request constructs its callback at `0xded49c`–`0xded4dc`:
GameApi pointer +0x08, route +0x10, banner ID +0x14, count type +0x18.
Completion callback `0xe249ec` expects (callback, result, success pointer,
request-type pointer, message string). The result has the item vector at +0,
remaining resource at +0x20 and other banner/progression fields beyond it.

For normal banner type 2, the callback writes remaining diamonds to GameApi
+0x620 (`0xe24de4`–`0xe24df8`). It searches the character vector at GameApi
+0xe0/+0xe8 by owned ID +0x10 (`0xe24f20`–`0xe24f48`). Matching characters are
reused, but `0xe250ac`–`0xe250e4` sets master, owner and level 1 before calling
the full character hydrator. A response must preserve the intended existing
progression; sending backend level 1 blindly could downgrade an offline character.

This is why successful result-record construction alone is not enough to invoke
the completion handler. The static 952-character roster is not a runtime save.

## Read-only capture

`native_player_state.js` captures the loaded vector on the same thread as the
first Scout list request. It checks the offline driver, bounds vector length,
rejects duplicate IDs/masters and invalid levels, and checks vector endpoints
again before emitting a complete snapshot. A failure emits an error instead of
partial rows. No addresses, credentials or owner/account identifiers are logged.

It reads master IDs using `0xb2c9d0(character+0x18)` and levels using
`0xb2d224(character+0x70)`, the same getters used by the hydrator. These are
protected integer fields, so raw integer reads would be incorrect. Owned ID
+0x10 and client diamonds +0x620 are read directly. This is the client's balance,
not confirmation of the hosted wallet balance.

Output event: `scout-preview-player-state`, scope
`client-character-identities-and-levels`, complete true, count, gameApiDiamonds,
and characters [{id, master_character_id, level}]. Complete refers only to that
narrow scope. It does not include equipment, party, abilities or a recoverable
save backup. The console prints only the summary; the JSONL contains every row.

## Run

Download `SAOMD-Scout-Player-State-v1.zip`, extract over the existing helper
folder, and use the existing `-ScoutPreview` command. Open Scout once. There is
no need to press a draw button. Capture ends automatically. Upload the JSONL.
No APK reinstall, backend charge, character mutation or completion call occurs.

Twenty local Node tests pass, covering read-only capture, rejecting ambiguity,
vector bounds, native record cleanup and the prior preview gates. The actual
roster/level getter execution still needs the emulator capture.
