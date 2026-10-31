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
