# R5 — original N-owned UserCharacter construction candidate (2026-09-30 SGT)

**SOURCE ONLY. NOT A SIGNED/APK RELEASE AND NOT AN ANDROID PASS.**
The requested final delivery remains ONE ZIP containing the complete guarded signed
installer and test collection, not separate K1/K2/M7 patches.

## Exact recovered inputs

Previously uploaded and recovered signed K1 `before-arm64.apk` SHA256
`af6a24925b07c5b9f96c2b15cf68b87bddb06333576176c3015ca329762f5413`;
failed M6 `after-arm64.apk` SHA256
`29de567dca024090f6abf9c424f60ba5a6b541a7ec5cc8f6ea67bbdcb17a6db3`;
signed v0.5a BASE SHA256
`9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b`.
Extracted original historical build555 ARM64 ELF SHA256
`71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952`.
No device install, live backend action or native save mutation occurred.

## Concrete original, independently read from ELF

The **original Scout-result native route** (NOT inferred from a generic UI):
- `0xE24F20..0xE24F4C`: searches existing `GameApi+0xE0` original
  `std::vector<UserCharacter*>` by result `user_data_id` against object `+0x10`.
- `0xE24F50/58`: allocates original 0x830-byte model via `0x96EB50`,
  original `std::nothrow` GOT `0x2487900`.
- `0xE24F68`: calls exact `UserCharacter` constructor `0xB94AFC`.
- `0xE24D50..0xE24D54`: stores `GameApi+0xE0` address for original
  `0xE25044 -> 0xC83084` native vector push helper.
- `0xE250AC..0xE250CC`: copies result `user_data_id` to object `+0x10`,
  sets original catalogue master through vtable `+0x10`, retains owner
  64-bit identity in object `+0x68`.
- `0xE250D8 -> 0xC6F510`: authentic original protected Level setter plus
  gameplay stat recomputation.
- `0xE250E4 -> 0xC70DD4`: original map hydrator (map at result+0x28).

Original static check against exact recovered ELF: **18 of 18 pinned opcodes and
6 of 6 direct BL target RVAs PASS** (including observed Member Selection
`0x11AC684 -> 0xDDA7F0`). This is original-byte evidence, not native execution.

## New implementation

- `client/r5_owned_native_roster_plan.mjs`: validated current v0.5a ownership
  projects original Kirito master11001 to stable native ID1 and later earned
  masters to original backend-owned identity, not a transient inventory index.
  Maps authenticated Party and Favourite. Never imports the 952 generated owners.
- `client/r5_owned_native_append_source.js`: source candidate for the exact
  original constructor/master setter/protected Level writer/map hydrator/vector
  append at existing observed native Member Selection getter, with strict native
  source/opcode and complete authenticated epoch checks. It never assumes
  `character+0x70` is writable or takes ownership from original master catalogue.
  Protects against account-switch, stale verified Level rollback and uncertain
  partial native mutation by refusing further writes pending full process restart.
  Its actual Android safety and rollback remain unproven.
- `tools/build_r5_owned_raw_agent.mjs`: builds **RAW `.js` Frida script**,
  with byte-identical real-Android-tested K1 parent loaded before optional
  dependency eval. The Node build module filename `.mjs` is NOT the embedded
  Frida entry. This avoids original M6 `entry.mjs` first-`.js` loader failure.
- `tests/test_r5_owned_native_roster_plan.mjs`,
  `tests/test_r5_owned_raw_loader.test.mjs`: pure stable owned identity,
  progression, negative cases, correct raw loader and K1 survival on missing
  optional Java/native setup.
- CI `.github/workflows/r5-m7-loader-tests.yml` now builds both the M7 and
  N-owned raw source, runs all tests and performs a **real Linux Gadget QJS
  script-mode smoke** on both raw entries. Off-device PASS is not Android proof.

## Remaining release gates — do not send partial installer

1. Original Android installed Gadget 17.18.0 runtime: actual authenticated
   original v0.5a verifier bridge, one Kirito master11001 native ID1, original
   protected Level1 writer/readback and stat recomputation, no other generated
   owners; verify Town, Inventory, Party, Member Selection, Detail, Favourite.
2. Real second backend-owned character native construction, display, Party,
   Favourite, progression and relaunch; one actual Scout-acquired character must
   become visible without allowing old full-952 offline merge. Existing original
   Scout client wrapper must be reconciled with new registered native roster,
   not silently discarded when K1 replaces legacy R4.4 Gadget script.
3. Actual original native Party/Favourite confirmation callbacks -> authorized
   backend revisioned PUT -> new original same-account verified owned-profile.
   No automatic reset of starter Kirito in editable formation.
4. Full session/account switch and failed partial native construction handling.
   Native mutation must not leave another account's roster visible.
5. Exact signed ARM64 build preserving all other payload members, original
   matching signing certificate, BASE SHA, fresh read-only 5595 nine-split
   preflight, **ONE user-authorized inherited installation** and actual
   Android screenshots/log acceptance. No uninstall, clear data or rollback
   without explicit authorization.

**Current readyForCompleteUserZIP: false.**
