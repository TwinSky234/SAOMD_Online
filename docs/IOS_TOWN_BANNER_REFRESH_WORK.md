# Town banner refresh investigation (2026-11-01)

Test30's Town catalogue requests succeeded, but the user reports that its
banner appears after a restart and later disappears. The physical symptom is
not yet resolved or verified on a replacement IPA.

The original banner consumer `43829c` calls `41294c`, which deletes each old
GameApi record before replacing its pointer vector. BannerWidget `61377c`
shallow-copies that vector using `426ce4` at `6137e4`. Existing presentation
pointers therefore cannot safely outlive a later catalogue refresh.

The scoped existing Widget-init listener now passes immutable presentation
copies instead. GameApi keeps owning/deleting its original records. Snapshot
records are deduplicated by ID/position/expiry and retained by the runtime,
with a 512-record bound. Neither shared masters nor user/account/formation
state is modified. New diagnostics count successful/rejected snapshot copies.

Validation: the original parser/filter, pointer-copy helper and registry-delete
routine execute in the ARM64 harness. After deleting and poisoning the original
records, the copied presentation pointers still contain the expected records.
The standalone C++ test also covers deletion, deduplication, expiry changes and
malformed inputs. macOS sanitizer/build and physical display checks remain
pending. This is a concrete lifetime repair, not proof of the entire UI cause.

Separate weapon findings: the owned native checkpoint reports
`max_equipment_count = 0`, and the durable weapon journal is absent. No weapon
draw reached the server (zero weapon draw rows). Test30 explicitly uses
DreamStage artwork as a placeholder. Equipment capacity and correct weapon
artwork still need integration; this banner patch does not claim to fix them.
Private phone diagnostics/checkpoints remain outside the repository.

## macOS validation completed

Canonical source `2b7fed6a4f9b46050391941bc4c6417af4cb5588` passed
[macOS build 41293949373](https://github.com/hihi9999yty-oss/saomd-ios-build/actions/runs/41293949373).
The new C++ lifetime test passed with AddressSanitizer/UndefinedBehaviorSanitizer,
and the ARM64 bridge compiled successfully. Downloaded bridge SHA256:
`7fba2e92865467150f9743b735832764dbb955df4a697aff715e5c3da32d8fb3`
(12,229,720 bytes). The unchanged 56-hook executable also passed the reader and
trampoline validation against that exact bridge.

No new IPA was packaged or installed in this investigation. The user remains on
Test30; physical banner disappearance is still an open validation item. Keep
the compiled repair with the next combined candidate rather than require an
extra installation while weapon capacity/artwork remain unfinished.
