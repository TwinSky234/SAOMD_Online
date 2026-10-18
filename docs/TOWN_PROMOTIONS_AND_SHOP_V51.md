# Town promotions and original Shop entry â€” V51

18 October 2026. Branch `restore/p44869-original-multiplayer`.

The user confirmed stable V42 mutual Town avatars and Town switching on 5555 and
5595. This checkpoint preserves V42's entire boot script as an exact prefix and
keeps its native game, compiled renderer bridge, multiplayer adapter and account
state. 5555 retains V42; only 5595 has the promotion-only V49 split after the V51 regression rollback.

## Promotion carousel

The additive Java identity class prepares public promotional metadata in a
background worker. It uses the existing authenticated Scout catalog and existing
immutable content manifest/download implementation, checks each asset's SHA-256
and byte length, and atomically mirrors five verified master/source image paths.
The current catalog yields three promotions. The original BannerWidget receives
native master IDs and renders the original artwork, page dots and Scout action.

The render-thread adapter reads only bounded public JSON from a fixed local file.
It requires the current Android PID and a five-minute validity interval. It makes
no Java/JNI cache calls during widget initialization. Original FileUtils receives
one fixed search root; no global string decoder replacement is installed.
Native banner objects are retained with a bounded allocation count.

V48 passed Town â†’ banner artwork â†’ Scout â†’ Town in one process/rendering thread.
The original Scout screen opened; selecting the specifically advertised banner
has not yet been verified. The label below the image was not the artwork hit area.
News announcements beyond these Scout promotions are still incomplete.

## Shop diagnosis and narrow correction

The user's normal left SHOP tap reached callback RVA 0xfdaf18, which posts
FooterMenuEvent::pushShopEventName. It did not reach the diamond Shop UI.
Disassembly identifies the original handler at 0xb238dc. It checks the active
party restriction, then a patched offline-only getter at 0xba3f5c (mov w0,1;ret).
The existing Scout adapter bypasses this getter only for character Scout type 2.
The original diamond Shop event has type 0 and therefore remained blocked.

V51 bypasses that getter only inside a type-0 original Shop event, on its active
thread, at the exact return address 0xb23908, and only when its result is 1.
Nested non-diamond events, other threads/callers/results and party restrictions
are preserved. The original diamond Shop construction/show path remains intact.
It changes no balance, product, purchase or billing response. The original payment
service and in-game exchange endpoints are not restored by this entry change.

V50's guard rejected installation of the new hooks because the Scout adapter
already instruments the function entry. V51 verifies untouched caller instructions
instead. V51 started and passed 300 render frames, but the user then reported Scout
could no longer open. This rejects V51 regardless of its isolated test results.
The new shared-handler/getter hooks have been removed from source, and 5595
was restored to the prior V49 promotion-only split with data preserved.
The user confirmed Scout opens again after rollback.

## Evidence and reproducibility

- Six focused Node tests pass, including thread/caller/type/nesting isolation,
  preserved caller vectors, native guards, and fresh bounded file handoff.
- Earlier 47 Scout transport/ownership checks and 13 compatibility/content/Photon
  checks passed before the narrow Shop addition.
- APK signing/alignment verification passes (v1/v2/v3).
- V51 signed split SHA-256:
  `d7cf390cdca716fbef19f06bd05055a41d4559e1030e3900c120df2babe3a6d4`.
- 5595 V48 base SHA-256:
  `146f02429461eafea2d3aa4fff49139f1100337f81749dd49f62b0dd48cb22c`.
- V42 rollback split SHA-256:
  `86f36cd52e7c2e8808f08e03ff8f7f9c6e2c097bc6c3993e7dcf651c65393e57`.
- Logs: outputs/SAOMD-v45-live-5595.log (contains successive PID-tagged candidates).

V44/V47 failed with translated native crashes after render-thread Java/JNI cache
access; this is comparison evidence, not a proven universal crash cause. V48
removed that access and passed the limited return sample. Repeated reconnect and
longer two-client testing are still required for each new candidate.

No live API deployment, schema write, account reset, wallet change, Scout draw,
purchase, inventory grant or reward was performed. Full downloader, first-login
onboarding, co-op search/join/battle and complete quest/drop services remain work
items. The verified original 2.4.0 APK is the reference; this client is build555.


## Original 2.4.0 comparison after the reported regression

The actual reconstructed original APK was rehashed: 772,584,084 bytes,
SHA-256 `604fd7eef72410fe6d33d891571c19c93d3accb6e43e52645895948b03e743d8`.
Its ARMv7 library SHA-256 is
`dbbda2fdaf401fdf722347f2b6293ccfc7fd68604197b458c7c62bc3778c2b96`.

RTTI identifies BaseScene's original vtable at 0x141c5b8. Slot 181 is Thumb
function 0x5a5a1d (instructions begin 0x5a5a1c). The corresponding build555
ARM64 handler is 0xb238dc. Comparison of actual instructions shows:

| Event type | Original 2.4.0 route | Build555 route |
|---|---|---|
| 0 | Diamond Shop popup at 0x5a5a80 | Diamond Shop popup at 0xb23994 |
| 1 | Scene 10, page 103 (0x67) | Scene 10, page 103 |
| 2 | Scene 10, page 102 (0x66) | Scene 10, page 102 |

The original reads EventCustom user data at +0x14 and event type at +0x14.
The 64-bit build reads the corresponding fields at +0x20 and +0x24. These
layouts must never be copied across architectures. Both retain a party-state
restriction before routing. Build555 additionally calls 0xba3f5c and returns
when it reports offline; this check is absent from the original handler.

This verifies the original routing, not the safety of stacking additional runtime
hooks on the existing Scout workaround. The prior mock did not model the installed
Scout hook's interaction, so passing it was insufficient. The full V51 runtime
log shows four banners delivered at 19:01:39 but does not prove later Scout taps
worked or identify the exact failure. Do not present hook overlap as a proven
root cause. No replacement Shop activation is installed until that interaction has been verified. Normal Scout navigation after rollback
was confirmed by the user.

Local disassembly evidence: work/original240-shop-disassembly.txt and
work/shop-event-handler.txt. Full failed-run log:
outputs/SAOMD-v51-full-11276.log. Current rollback split SHA-256:
`7e109ae377dcae3bb3498d932d448b04e73d5ca87c6234a9f77f3e3c8a24710b`.
