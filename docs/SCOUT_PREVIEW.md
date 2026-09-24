# Experimental Scout banner preview

The user's codec-v2 capture verified the executable fingerprint, native JSON
conversion and observer startup on BlueStacks Pie 64-bit. This new mode tests the
next layer: a native Lottery object and its delivery to the existing Scout scene.
It is not connected to the personal backend and cannot perform draws.

## Behavior

`Connect-BridgeProbe.ps1 -ScoutPreview` restarts only the app on the supplied ADB
serial. Start the app when prompted, then press Enter. After fingerprint and codec
checks, an additional test constructs a temporary native banner with two prices,
checks its fields and destroys it. A failure prevents preview hooks from loading.

If these checks pass, the script installs a local banner-list handler, substitutes
the two footer setter arguments that hide the Scout padlock and enable its button,
and blocks the GameApi draw and detail methods. It never flips the global offline
predicate or selects RealDriver. The other offline buttons keep their behavior.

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

Local checks: ten Node tests for fingerprint gating, native numeric boolean
arguments, banner cleanup/transfer and invalid-price rejection; JavaScript syntax
and Python compilation. These are not Android runtime verification. No successful
Scout screenshot or draw result has been observed yet.
