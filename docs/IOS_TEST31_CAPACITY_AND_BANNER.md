# Test31: equipment storage and Town banner refresh

The user explicitly selected equipment capacity200 for zero-capacity saves.
NativeCapacityDefaults now repairs absent/zero max_equipment_count to200 while
retaining every positive existing capacity. It still repairs party_capacity
only when absent/zero, as before. It does not select or alter a formation.
The existing same-owner resume and startup activation paths apply these
validated defaults before original profile parsing and full native readback.
Fresh registered players receive the same storage value. Invalid/negative/
fractional values are rejected rather than silently replaced.

Includes the Town presentation-record lifetime repair from2b7fed6. The native
Widget copies independent immutable records, so subsequent original GameApi
refreshes cannot free the Widget's referenced data. No shared master mutation,
wallet grant, roster reset or formation rewrite is introduced.

Tests extend capacity validation, fresh-profile construction and the weapon
transaction witness. A synthetic zero-capacity checkpoint becomes200 and
passes both single and11-draw request validation while its wallet, preferences,
selected formation and party stay identical. Existing positive limits remain
identical. The original ARM64 banner/parser/registry-delete proof also passes.

Pending: final macOS build, packaging and physical-device validation. Dream
Stage remains the existing weapon poster placeholder; this candidate repairs
the zero-capacity preflight rather than claiming recovered original weapon art.

## Test31 packaged

Source948a339 passed [macOS build41294721302](https://github.com/hihi9999yty-oss/saomd-ios-build/actions/runs/41294721302).
Capacity/owner/formation tests passed136 checks. The weapon witness tests cover
both1/11 transaction requests after zero-to200 repair, and existing delivery/
recovery projections still pass. The exact bridge also passed the56-hook
reader/trampoline verification. Physical draw/display testing is still pending.

Packaged `SAOMD-iOS-Test31-Capacity200-Town-unsigned.ipa`,15,765,916 bytes,
build60933. SHA256:
`b1e2f14e7436fd35d13d4797dc4a967a8d9ca2d56638a3ba17c3395d0d26f1d6`.
The unsigned thin IPA reuses the verified41905-file phone resource cache. ZIP
integrity, bridge hash,553-entry artwork manifest and unchanged bundle identity
were checked. A copy is in Downloads. Install over the existing app with the
same iloader account; do not uninstall or clear data. Check Town after repeated
menu returns and30seconds, then one15-diamond weapon draw and equipment/restart
persistence. Current weapon poster placeholder remains a known limitation.
No live draw, top-up, account reset or phone save edit was performed to build it.
