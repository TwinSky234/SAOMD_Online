# Original 2.4.0 first login and resource download evidence

**24 October recovery update:** 25,805 main and one preload resource records recovered against the original hashes; 1,339 main / 17 preload records remain unresolved. Original tutorial tables and loading-tip text are recovered, and 158 startup resources are staged separately. Native name-input configuration and local resumed downloads passed isolated tests. Existing accounts/formations and installed APKs are unchanged; the full first-login/tutorial flow is not enabled. [Evidence and remaining work](ORIGINAL_STARTUP_RECOVERY_V99.md).

23 October 2026. Static build510 analysis and content-recovery tooling only.
Both installed clients remain on V95 Java bases / V97 ARM splits. No account,
formation, APK, tutorial flag, wallet or progression was changed for this audit.

## What the original actually contains

The supplied 772,584,084-byte APK is SHA-256
`604fd7eef72410fe6d33d891571c19c93d3accb6e43e52645895948b03e743d8`.
Its ARMv7 native library is SHA-256
`dbbda2fdaf401fdf722347f2b6293ccfc7fd68604197b458c7c62bc3778c2b96`.
This pins the supplied archive; it does not independently authenticate its store origin.

`InitializeScene` has an actual Thumb update dispatch at `0x62672c`, loading
its state byte at object offset `0x270`. Its labels include registration,
tutorial-release fetching/checking, name input, balances, quest checks,
asset downloading, data checks, quest-tutorial checks and initialization.
These are conditional states with asynchronous callbacks, not proof that every
account passes through every label in that order.

The name-entry dispatch case at `0x6268d2` calls factory `0x6270d0`. That calls
constructor `0x7ba9a8` and initialization `0x7ba9e4`; the constructor installs
vtable `0x145c9c4`, whose RTTI resolves to `InputNameLayer`.
The original layout is `ui/name_input/name_input_s.csb`, containing “Name Entry”,
`TextField` and `tentative_name_field`. Name length rules, filtering and the
submission body still require recovery. No invented `user/name` endpoint is used.

The original contains `DownloadLayer`, `DownloadTipsLayer`, download layouts
and eight picture frames. The decoded first frame matches the user's Kirito
loading-card reference. The layouts contain `text_tip_number`, arrow buttons,
percentage labels, `LoadingBar` and a file-count label. `9999/9999` in the layout
is a design placeholder, not a real transfer count.

It also contains TutorialLoadScene, TutorialQuestScene, TutorialAdventureScene,
tutorial operation animation and story assets. API strings include
`quest/start-tutorial`, `tutorial/all`, `tutorial/start`, `tutorial/step`,
`tutorial/clear`, `tutorial/release`, tutorial Scout/equipment draws,
strengthening, evolution and ability-board unlocks. Their presence does not
recover the retired server's response schemas, starter grants or tutorial IDs.
The Asuna quest screenshot alone does not identify an introductory stage.

## Resource availability: actual bytes checked

The new audit validates size and MD5 for every record against English and
default APK assets. Matching files also receive a SHA-256. It ignores
`downloadState` as proof of local availability and rejects unsafe logical paths.

| Manifest | Records | Matching payloads | Absent payloads | Mismatches |
|---|---:|---:|---:|---:|
| project.manifest | 44,385 | 17,241 | 27,144 | 0 |
| project_preload.manifest | 162 | 144 | 18 | 0 |

The full-manifest missing-record sizes sum to 5,282,377,498 bytes. This is
**not** a required download size: compressed packages and individual records
can overlap, and per-scene dependency selection is not yet reconstructed.
Preload missing-record sizes sum to 39,803,934 bytes; do not add both sums as
unique content. The historical manifest version is `0.0.0`, which is not the APK version.

Original `data/tutorial_release.bin`, `tutorial_navigation.bin`,
`tutorial_battle_cutin.bin`, `quest.bin`, `stage.bin`, `reward_content.bin` and
`reward_group.bin` are among the missing payloads. Exact-byte comparison of
145 candidate master files in the current offline asset directory found zero
matches to the original manifest. Different encodings can still contain related
records; this comparison does not prove their decoded semantics all differ.
It does mean those files cannot be served as original hash-matching downloads.

HEAD requests for the manifest's exact tutorial-release, tutorial-navigation and
reward-content URLs failed DNS resolution for `assets-defrag-gl.gree.net` on
this machine. That establishes this attempt failed, not that no archive exists.

## What can be restored next, and what remains missing

Use the original layouts and native transitions when their build555 equivalents
and callback contracts are verified. Registration/name entry/tutorial state
must be account-bound and resumable for a genuinely new profile. Existing
accounts must keep their selected formation and must not be reset to trigger
the introduction. The current custom bootstrap is not proof of the original
registration protocol.

A real download service needs the missing content, validated against this
manifest, plus the scene dependency/package rules, cancellation/retry behavior
and native completion callbacks. Showing a progress screen without those
transfers would not restore the original resource system. No incomplete
manifest or fake completion callback was installed.

Rewards remain a separate unresolved server contract. V97 verified decoder
offsets for clear-user EXP, clear-character EXP and total gold in build555;
the captured co-op result still had zero reward values. Original reward table
paths and API names are additional evidence, not a verified roll, key payer,
grant amount or claim transaction. The user's verified-original-rules-only
constraint remains in force; no new grants or progression writes are enabled.

## Reproduce

From the repository, using Python 3.11 or newer:

```powershell
python tools/audit_original_startup.py ../original-2.4.0.apk ../../outputs/original-startup-reference/content-audit.json --candidate-dir split_InstallTimeAssetPack/assets --summary analysis/saomd240/original-startup-content-audit.json
python -m unittest discover -s tools -p test_original_startup_audit.py -v
```

The full catalogue stays in local outputs (about 31.6 MB); the compact tracked
[evidence](../analysis/saomd240/original-startup-content-audit.json) preserves
the pinned identities, startup dispatch, decoded-layout hashes, important
missing-table records and exact candidate comparisons. No proprietary images
or decoded UI binaries are added to Git. Seven regression checks cover false
readiness, corrupt/mismatched payloads, language fallback, path escape and
incorrect master substitution. These tests certify the audit, not gameplay.
