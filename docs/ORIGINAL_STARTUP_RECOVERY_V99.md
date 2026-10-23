# V99 resource recovery and original first-login preparation

24 October 2026. This is a resource/tooling checkpoint, **not an installed V99
game build**. Both clients remain on V95 Java bases / V97 ARM splits. No backend
deployment, account creation, name change, tutorial reset, APK installation or
ADB write occurred. 5595's saved selection is still formation 2; 5555 still has
no selected-party override file and none was created.

## Actual resources recovered

The previous audit established what was absent **inside the supplied APK**.
This pass found a local downloaded game cache at
`Downloads/files/files/download` (manifest version 1.42.93), the `saomd8.apks`
asset packs, and exact recoveries from losslessly repacked offline masters.
Neither filenames nor that older cache's version were accepted as proof.

| Original manifest | APK-bundled, verified | Newly recovered | Still unresolved | Total |
|---|---:|---:|---:|---:|
| Main | 17,241 | 25,805 | 1,339 | 44,385 |
| Preload | 144 | 1 | 17 | 162 |

The recovered store has **24,408 distinct objects / 2,901,773,214 bytes**.
Records can share content; record counts are not counts of unique files or
unique download dependencies. Of the unresolved records across both manifests,
923 are images, 196 data, 22 SpriteStudio assets, 18 reduced textures and
197 packages. Missing packages can overlap individual resources. Do not claim
their sum is a required first-download size.

Recovery streams and hashes every candidate, checks the pinned manifest's
exact MD5 and byte size, adds SHA-256, and publishes only complete verified
objects. The store is separate from Android saves. ZIP member paths never
become output paths. A discovery index is merely a hint: every matched file is
reread and revalidated before publication.

The offline `.bin` masters are often already inflated. The new CCZp encoder
can losslessly recreate their containers. It tries compression levels and
accepts output only when it matches the original manifest exactly. Applying
the same lossless transformation to remaining asset-pack resources recovered
another 2,391 records beyond the initial pass. This
recovered the original `tutorial_release.bin`, including its differing release
16 value; substituting the older cache's same-size file would have been wrong.
No rows, rates or IDs are edited to force a hash match.

Recovered exact original data includes:

- Tutorial releases, navigation and battle cut-ins.
- Download/loading tips; download tips contain all eight original character
  cards, with their titles, image references and descriptions.
- Some event floor and guild/PvP first-rank reward tables, as well as other
  economy and gameplay lookup tables.
- Additional tutorial Scout artwork and introductory story portraits.

71 recovered tables were parsed using repository schemas with no parser
failures. **Parsing is not complete schema recovery.** For example,
`tutorial_navigation.schema` still has unnamed fields and an empty inner table;
its empty decoded list does not certify tutorial ordering. Reward table column
labels do not establish eligibility, rolls, claims or transaction rules.

The complete original quest, stage, drop, reward-content/group, story-content
and UI-text/file tables remain unresolved. No new reward grants, key spending
or progression writes are enabled.

## Working resource delivery, not yet native startup integration

`tools/original_resource_mirror.py` is a loopback-only, read-only test transport.
It serves verified resources from the pinned APK or the recovered store,
supports byte-range resume, and checks size/MD5/SHA-256 before delivery.
Unknown/missing resources return 404; failed integrity returns 422; invalid
ranges return 416. It does not serve fake download completion or account APIs.
Its route is a private recovery protocol, not a claim about the original CDN
or native AssetManager protocol. No service was left running.

Five real loopback transfers passed: the recovered tutorial-release/cut-in/tips
files and the APK-bundled name/download layouts. Main and preload manifests are
distinct namespaces: the two UI layouts are preload entries, and requesting
them from the main namespace correctly returns 404.

`tools/prepare_original_startup_bundle.py` stages **158 resource records** into
`outputs/original-startup-candidate-v99-recovered`, preserving original relative
paths. It includes the available preload resources, eight tip images, tutorial
tables and introductory story layout. **17 preload packages remain missing.**
The staged resources are original encrypted/packed bytes, not screenshots or
an HTML imitation. The candidate explicitly reports
`native_startup_integrated: false` and `full_tutorial_restored: false`.
This is not a proof of a complete battle scene dependency closure.

The later [V100 callback and public-recovery checkpoint](ORIGINAL_STARTUP_CALLBACKS_V100.md)
adds 236 exact main-manifest matches and a separately tested new-profile-only
tutorial-check candidate. The counts above describe the V99 checkpoint.

## Name entry and the existing-account constraint

Build555 retains InputNameLayer (factory `0xbebe00`, vtable `0x22bff90`) and
InputNameUI (factory `0xe8e194`). These addresses belong only to the pinned
build555 ARM64 ELF, not the original build510 ARMv7 ELF.

The actual setup blocks in both engines were executed in isolated CPU
emulators. They configure input mode raw value 6 and maximum length **10**.
The real native leaf setters wrote those values at the expected object
offsets. No game process, Java platform editor or native save was involved.
Seven additional ARM64 executions verify the native UTF-8 codepoint counter and the <=10 acceptance branch, including Chinese, emoji, and combining marks. They do not certify the Android editor filter or server-side name filtering.

The reason this screen must not simply be forced over a working profile is
concrete: InputNameLayer's loading callback/update calls GameApi `0xdd0d24`,
which deletes the active item objects from GameApi's vector at `+0xc8`, and
DataApi `0xba285c`, which destroys its cached singleton. TutorialLoadScene's
preparation also calls these routines. That is intentional initialization
behavior, but unsafe to invoke casually while preserving active native models.
The callback is visible at `0xe8e274..0xe8e28c`, and the same resets occur at
`0xe8e170..0xe8e190` and `0xc3a020..0xc3a028`.

The offline name-submit path also branches on a shared offline-mode getter at
`0xba3f5c`, currently returning true. A global flip would affect much more than
first login. It was not changed. Original registration response handling,
tutorial start/step/clear acknowledgments and fresh-profile native model
initialization still need verified adapters before these screens can become
an end-to-end first-login flow. Existing credential/profile/save presence must
bypass that flow; a loading timer is not evidence of a new account.

## Reproduce and evidence

Use the pinned original APK as the source of manifest identities:

```powershell
python tools/recover_original_resources.py --apk ../original-2.4.0.apk --output ../../outputs/recovery-new --directories C:/Users/chio1/Downloads/files/files/download --apks C:/Users/chio1/Downloads/saomd8.apks --plaintext-masters split_InstallTimeAssetPack/assets --repack-assets
python tools/prepare_original_startup_bundle.py --apk ../original-2.4.0.apk --stores ../../outputs/recovery-new --output ../../outputs/startup-new
python -m unittest discover -s tools -p 'test_original*.py' -v
```

The local stores and indexes are under
`outputs/original-resource-recovery/full` and
`outputs/original-resource-recovery/repacked-packs`; media, full tables, old cache and
private device data are not committed to Git. The compact
[recovery summary](../analysis/saomd240/original-recovery-summary-20261024.json)
pins both full index hashes, counts, critical resource hashes and remaining gaps.
See also [real transfer evidence](../analysis/saomd240/original-resource-transfer-check.json)
and [native name configuration](../analysis/saomd240/name-entry-native-configuration.json).
21 audit/recovery/HTTP/staging regressions pass, plus the two actual native
configuration executions and seven ARM64 name-length cases. These are not a live tutorial playthrough or game
stability certification.
