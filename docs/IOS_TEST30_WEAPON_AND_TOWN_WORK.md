# Weapon Scout reconstruction and Town artwork

The user authorized an archived weapon-pool reconstruction on 2026-11-01.
This exception is specific to weapon Scout. It does not authorize guessed quest
drop rates, key-payer rules or other missing official server rules.

`ios/data/archived-weapon-pool-v1.json` is an independently extracted factual
catalogue, not a copy of the S'argo simulator implementation. It records both
archive commits and the original iOS equipment-master SHA256. The archive is a
community simulator reference, **not verified original server data**.

The first reconstruction is the normal Start Dash weapon pool: 24 two-star,
26 three-star and 13 four-star weapons. Tier probabilities are 71%, 25%, 4%;
selection within each tier is uniform. One pull costs 15 diamonds; eleven cost
150. There is no invented guaranteed four-star roll or step-up scheme. The three
explicit spelling aliases are listed in the generator; every resulting ID and
rarity must match one unique equipment master from the original IPA. Duplicate
weapons must be separate owned instances. This catalogue alone does not activate
charged weapon draws: dedicated durable equipment delivery and restart recovery
still need integration before enabling a weapon banner.
The archive's Start Dash roster is not asserted to be the exact day-one roster.
The equipment readback test additionally rejects replay, missing instances,
unexpected extra instances, changed old levels/favourites and changed equipped
slots, including the case of eleven duplicate masters with distinct owned IDs.

Town artwork uses `/v1/town/hub` and the existing public static content endpoint.
The original iOS `banner.bin` supplies IDs, image names and Scout targets. The
adapter rejects mismatches, duplicate IDs, expired schedules and unknown image
keys. It downloads only missing active images, bounds the transfer, verifies the
signed manifest's size/SHA256 and caches them outside account/save directories.
Town and Scout aliases are kept separate so reopening Scout cannot erase Town
image aliases.

Original iOS evidence:

- DummyDriver fetchBanners `0x1df8f8`, original parser `0x5d0afc`.
- Original GameApi callback table `0x11bb828`, signature
  `void(std::vector<Banner*>&, bool)`; callback owns parsed records.
- Banner record is 12 bytes: id at 0, position at 4, closed_at at 8.
- Town caller `0x14132c` requests **position 2**, filtered by `0x4127e0`.
  BannerWidget layout 1/3 is a different parameter.
- Source master SHA256 is pinned by `build_ios_town_promo_catalog.py`.

Synthetic tests exercise date/identity/image validation, bounded selective
downloads, cache reuse, hash rejection, stale-owner rejection and symlink/path
rejection. A separate original-CPU check consumes the synthetic banner snapshot
and exercises the original position filter. These are not physical-phone UI
confirmation. Banner navigation and image appearance still require device
validation after the combined candidate is ready.

No existing account, formation, wallet, inventory, completed quest, or database
row is modified by this source preparation or its synthetic tests.

## Validation completed

The macOS build of `cc13ce5c78dcec086674c676ef0cef1063902c49`
[passed all compiled tests and ARM64 linking](https://github.com/hihi9999yty-oss/saomd-ios-build/actions/runs/41239801923).
The bridge has 55 required signed hook sites. The actual compiled graft reader
passed 110 positive/negative layout cases and its trampoline checks.

The original `0x5d0afc` banner parser consumed two synthetic entries with the
expected IDs, positions and closing dates without changing account memory.
The original `0x4127e0` filter returned those entries for position2 and none for
positions1/3. Both currently active public Town image responses matched their
pinned lengths and SHA256 values.

All **63** archived weapon IDs were separately run through the unchanged iOS
Scout equipment consumer, original equipment constructor, master lookups and
stat refresh using the original IPA masters. Each appended a level-one weapon,
emitted one result event and preserved the existing synthetic gear/characters.
UI event dispatch was modeled; these are not physical Scout transactions.
`verify_ios_weapon_scout_consumer.py --pool ios/data/archived-weapon-pool-v1.json`
reproduces the complete pool check when given the binary, snapshot, IPA and output.

No new IPA has been packaged or installed. The isolated equipment transaction/inventory API is now prepared in source,
with nine synthetic transaction tests. It has not been deployed or enabled.
Remaining weapon work is durable native application, complete checkpoint and
startup recovery integration, then catalogue/draw-hook activation. Town banner artwork
and click navigation still need physical validation in that combined candidate.


## Weapon receipt and result integration (2026-11-01)

The macOS build of `8f2d71482663e3551a96865292ec1b6477d1af9d`
[passed host tests and ARM64 linking](https://github.com/hihi9999yty-oss/saomd-ios-build/actions/runs/41242990753).
The durable weapon-only journal and transport tests passed, including a lost
POST response, reuse of the same persisted key after restarting the client,
malformed/stale owned profiles, owner changes and a lost acknowledgement reply.
Existing character Scout recovery and action tests also passed. These use
synthetic credentials, injected HTTP and temporary state, not live accounts.

`WeaponScoutDrawData.mm` converts only a signed-archive receipt with an exact
before-state witness into original LotteryResult fields. Single and eleven
results preserve distinct native IDs even when all eleven have the same master.
The unchanged iOS result parser `0x5c453c` accepted both synthetic payloads,
including each retained item ValueMap. The unchanged equipment consumer
`0x434230` independently appended eleven distinct level-one weapons while
preserving the old gear, characters and other GameApi fields, and emitted one
result event. This proves data/ABI compatibility, not live delivery or UI.

The latest compiled reader passed 110 layout cases and 110 trampoline checks.
The test harness now maps the actual bsearch stub address, which moved beyond
its old 2 MB fixture boundary as the bridge grew; no game hook was changed for
that harness correction. Full evidence is in
`ios-test30-weapon-result-validation.json`.

Weapon draw activation is intentionally still absent. The native readback and
application coordinator must use the existing full checkpoint path before ACK,
and startup must recover a committed receipt before normal profile refresh can
replace its wallet. The remaining Town check includes translating original
Scout targets to the active private catalogue and validating banner clicks.
No new IPA has been packaged, and no existing player, wallet, equipment,
formation, or progression row was edited during these checks.

## Native weapon application and recovery coordinator (2026-11-01)

Source `2a97316fa14ecede4eeb415bfa418caab9a4da29` was uploaded and built
using the signed-in internal browser. The
[macOS workflow passed](https://github.com/hihi9999yty-oss/saomd-ios-build/actions/runs/41287971150),
including the new weapon witness/coordinator tests, existing recovery tests,
and ARM64 linking. The downloaded bridge matches the release SHA256
`57a8ddc86d59ecd0fa121b7fefd3f4bda83f59aa92b1c42aceaa0b7dcd584d02`
(12,186,696 bytes). Its actual compiled graft reader passed 110 layout cases
and 110 enter/leave trampoline cases for the same 55 hook sites.

The weapon service now captures the original type-1 result callback, validates
the signed archived catalogue and original equipment masters, persists the
application intent, verifies complete native before/after state, and commits
the full profile checkpoint before delivery acknowledgement. The synthetic
coordinator tests cover callback application, checkpoint failure, lost ACK,
owner changes and recovery without applying the result twice. Full-state
witnesses include the unchanged formation, characters, equipped slots and
other profile fields as well as the exact equipment list and wallet.

A pointer-free checkpoint projection for a committed weapon receipt is tested
for single and eleven draws. It still needs integration into the cold-start
profile resume path before normal wallet merging. Weapon catalogue activation
and deployment of the isolated backend remain pending; this is not a live
weapon-draw verification. Town Scout target translation and physical banner
navigation checks also remain. No new IPA is packaged, and no live account,
wallet, inventory, selected formation or progression has been changed.

## Cold startup and native catalogue integration (2026-11-01)

The combined source `c9f2ce7290a72ff49f04baea6324b2e1127fb45a`
[passed macOS tests and ARM64 linking](https://github.com/hihi9999yty-oss/saomd-ios-build/actions/runs/41290119165).
The downloaded 12,226,904-byte bridge matches published SHA256
`e2cf388068d2bd94da29464a1119763d825440a76d338c4579e7098d1a926afd`.
Its actual reader again passed 110 layout and 110 trampoline cases across all
55 signed hook sites. The earlier startup-only build also passed after fixing
an Objective-C collection literal inside an assert macro.

Cold same-owner resume now checks the local weapon transaction before fetching
and merging an ordinary profile. For a pending receipt it persists APPLYING,
projects the exact grant into the saved full checkpoint, invokes the original
full-profile loader, verifies complete native readback and the durable saved
checkpoint, then checkpoints and acknowledges the receipt. It never invokes a
Scout result consumer a second time. Single/eleven tests cover interruption
before adoption, after checkpoint, lost ACK, changed owner/checkpoint, missing
save, failed full checkpoint and unproven after-state. These tests use synthetic
profile-loader callbacks; physical native adoption still needs device testing.

The optional weapon endpoint is now connected to the original Scout list.
Only an enabled same-owner catalogue with the signed 63-master pool, exact
71/25/4 percent tiers, correct 15/150 prices and permitted 1/11 count limit can
create a type-1 entry. A missing, disabled or invalid weapon capability does not
remove character Scout. The reconstruction uses the verified default artwork
pending recovery of a matching original weapon banner. Catalogue tests pass.
Scout list refresh refuses to replace the wallet while weapon delivery is
pending, leaving cold startup responsible for its recovery.

The separate backend and three private tables are deployed with **zero rollout
rows**. All 63 archived IDs match database equipment masters. Nine transaction
contract tests, live health/unauthenticated checks and PostgreSQL constraint
tests passed. The latter rolled back all inserts; post-check counts remain
zero draws and zero grants. RLS is enabled and anon/authenticated access is
revoked. Deployment evidence is in `ios-test30-weapon-backend-deployment.json`.
No character inventory, wallet, formation or progression row was edited.

Remaining before an install candidate: Town banner target routing, enable the
weapon capability for the intended test account, and package/validate the thin
IPA. Live weapon delivery and physical Town navigation are not yet verified.
Read-only routing research identified original BannerWidget touch handler
`0x61704c` (vtable `0x1229748 + 0x528`); it resolves the clicked button tag
through original banner master lookup `0x4383a4` and reads target field `f004`.
Do not patch a guessed global target or formation to force navigation.

## Test30 thin candidate packaged (2026-11-01)

Source `74566ac525d14a03e89e70215521fad8913c49bf`
[passed the final macOS build](https://github.com/hihi9999yty-oss/saomd-ios-build/actions/runs/41292092814).
Town routing now translates only the banner master returned to the original
click caller at `0x617100`. A private scalar-only FlatBuffer preserves its ID
and Scout type while substituting the current authenticated catalogue target.
Shared image/layout master lookups retain their original pointers and bytes.
Routes require matching scheduled master/source/image metadata, an unchanged
owner and an unexpired promotion. Other callers are untouched.

The original click handler was executed in isolated ARM64 tests with the real
ID10 master and targets 20023, 555001 and 555002. Each emitted the original
scene102 navigation event with the exact target and original banner-read ID.
Non-ended touches did not navigate; shared master bytes and synthetic account
memory were unchanged. UI feedback/audio/dispatch were modeled, so physical
navigation remains a device check. The added scoped lookup hook brings the
signed total to 56. The downloaded final bridge passed 112 reader-layout and
112 trampoline cases with the newly prepared executable.

The weapon rollout was enabled for four existing registered, identity-bound
accounts already enabled for character Scout, with their existing 1/11 count
limit. An atomic activation guard compared ten protected account/inventory/
formation/progression tables before and after; all were unchanged. Activation
created zero weapon draws and zero equipment grants.

`SAOMD-iOS-Test30-Weapons-Town-unsigned.ipa` is packaged locally, 15,763,231
bytes, bundle version60932, SHA256
`b74fa17418ee9f73e187945ec32a9f6acd8be4dff8e7e7b36181969f6bde3535`.
It reuses the previously verified static resource cache and includes the signed
553-entry Scout/Town artwork manifest. ZIP integrity, embedded bridge hash,
bundle identity and absence of the large bundled `en/` resources were checked.
No IPA or game binary was uploaded to GitHub. Full evidence is in
`ios-test30-package-validation.json`.

Install over the existing app with the same iloader account; do not uninstall
or clear app data. Test the Town banner's Scout navigation, then one weapon
draw (15 diamonds), equipment delivery, and restart persistence. Confirm the
selected formation is unchanged. A live on-phone draw has not been performed
by the agent. Character Scout/co-op/quest code is retained; their regression
checks on this combined candidate still need physical testing.
