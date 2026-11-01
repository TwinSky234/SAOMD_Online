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
