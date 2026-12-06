# Experimental Scout banner preview

The user's codec-v2 capture verified the executable fingerprint, native JSON
conversion and observer startup on BlueStacks Pie 64-bit. This new mode tests the
next layer: a native Lottery object and its delivery to the existing Scout scene.
It is not connected to the personal backend and cannot perform draws.

## Preview v3: offline return in the shop event handler

Device capture `scout-touch-20260925-033122.jsonl` confirms touch was already
on, the Scout callback received phase 2, tag 13 reached the scene dispatcher,
and scene 23 was permitted. No banner request followed. V2's touch override
was therefore unnecessary; v3 observes that setting without changing it.

The dispatcher constructs a shop event with type 2, then emits
`FooterMenuEvent::pushShopEventName`. Registration at `0xb1128c` binds virtual
slot +0x5a8, which resolves to handler `0xb238dc`. That handler checks the
tutorial predicate, then calls the offline predicate at `0xb23904`. When true,
it immediately returns at `0xb23988`. The capture records offline=true at
return address `0xb23908`, matching this blocked path.

V3 overrides that one predicate result only while this handler is processing
shop type 2 on the same thread. Null payloads, other shop types, other callers
and threads are excluded. Nested event scopes are tracked and unwound. It does
not change driver selection or global offline behavior. The tutorial check
remains intact. The original handler then requests scene 10 / page 102.

New events:
- `scout-preview-shop-event`: received character Scout event.
- `scout-preview-shop-offline-gate`: reports original and substituted result.
- `scout-preview-scene-transition`: requested scene 10 / page 102.
- `scout-preview-scene-transition-return`: native transition return value.
- `scout-preview-touch-state`: observes the original touch setting.

This removes a demonstrated blocker; actual banner rendering is still unverified.
Draw/detail handlers remain blocked. No APK reinstall is needed.

## Preview v2: unresponsive Scout button

The v1 device capture passed the native codec and temporary banner tests, and
both footer changes ran. The user confirmed tapping Scout did nothing; no banner
request was recorded. Removing the padlock did not establish scene access.

V2 enables touch for the captured Scout widget only when the footer's touch-state
loop calls `0x16af368` (return address `0x1178f24`). The separate enabled getter
reads byte +0x382; the touch setter writes +0x383. This is a targeted test of a
possible remaining touch gate, not a confirmed diagnosis. The script observes
the footer callback, Scout scene request and availability result without changing
the tutorial state or forcing a scene transition.

New events: `scout-preview-touch-enabled` reports the previous setting;
`scout-preview-touch` reports the touch phase (2 is ended);
`scout-preview-scene-request` reports tag 13/23;
`scout-preview-scene-gate` reports whether scene 23 is permitted.
If the previous setting was already 1, the touch override was not the missing
step. These events locate the next blocked stage. Android behavior remains to
be tested; draws remain blocked. No APK reinstall is needed.

## Behavior

`Connect-BridgeProbe.ps1 -ScoutPreview` restarts only the app on the supplied ADB
serial. Start the app when prompted, then press Enter. After fingerprint and codec
checks, an additional test constructs a temporary native banner with two prices,
checks its fields and destroys it. A failure prevents preview hooks from loading.

If these checks pass, the script installs a local banner-list handler, substitutes
the two footer setter arguments that hide the Scout padlock and enable its button,
and blocks the GameApi draw and detail methods. It overrides one scoped shop-event offline result as described above; it does
not globally change the offline predicate or select RealDriver. The other offline buttons keep their behavior.

Once Town loads, tap Scout once. Do not test a draw in this build. The supplied
personal banner uses ID 555001 and has no associated production banner artwork;
rendering and detail navigation remain unverified. Missing assets or additional
scene assumptions may prevent rendering. Detail/draw requests are logged as
disabled rather than submitted. This test establishes where the scene reaches.

At capture end the PowerShell wrapper stops the test app, removing the temporary
UI and list state. The installed APK and other emulator instances remain intact.
A 90-second capture is recommended. Use a new output filename each run.

## Native ownership

`native_lottery.js` uses the game's operator new (`0x97aeb0`), a zero-initialized
0xe8-byte Lottery object, its hydrator (`0xc5e14c`), destructor (`0xc3ec34`), and
operator delete (`0x97bf60`). Parsed prices are 0x30-byte records. Name/description
and price vectors are read back before enabling the preview.

The banner's button image path is read from `info`, not each `price_list` entry:
`0xc5ee24` reloads the info map before `fd00c4`. This is significant for future
backend metadata. Type 2 is the explicit experimental character-banner profile;
other types are rejected by this adapter. It does not infer official banner odds.

`deliverList` invokes the GameApi callback `0xe25838` on the calling game thread.
The callback captures GameApi at +8 and request type at +0x10, copies native banner
pointers into its list, and publishes its existing list-completion event. The
callback owns transferred banner objects; the temporary vector only borrows them.
Objects are freed locally if preparation fails before the callback. Once callback
entry is attempted, the adapter does not free them on error, because ownership
may already have transferred. A failed preview should be closed/restarted, as the
wrapper does at capture end. Callback/UI reentrancy remains a runtime test risk.

## Diagnostics

- `native-banner-test`, accepted true: temporary native banner fields matched.
- `scout-preview-ready`: handlers installed; does not prove rendering.
- `scout-preview-footer-update`: scoped startup setter was reached.
- `scout-preview-list-delivered`: native callback returned successfully.
- `scout-preview-detail-disabled` / `scout-preview-draw-disabled`: intentionally blocked.
- `device-detached`: capture records the reason if the app exits during testing.

Local checks: thirteen Node tests for fingerprint gating, native numeric boolean
arguments, banner cleanup/transfer, invalid-price rejection, touch observation, read-only scene-gate observation
and offline override scoping (thread, caller, shop type, nested events and cleanup); JavaScript syntax
and Python compilation. These are not Android runtime verification. No successful
Scout screenshot or draw result has been observed yet.
