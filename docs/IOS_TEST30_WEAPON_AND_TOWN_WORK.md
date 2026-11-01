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
