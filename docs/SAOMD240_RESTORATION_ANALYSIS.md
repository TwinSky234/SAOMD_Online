# SAOMD 2.4.0 original online APK: restoration analysis

Analysis date: 17 October 2026, Singapore time.

The four uploaded parts reconstruct the supplied APK exactly. Static inspection confirms original online client code and UI assets are present. This work does **not** establish a working multiplayer restoration. The implemented changes are offline archive verification and a manually enabled, observation-only Photon probe. No APK was installed, no device was attached, and no account/backend requests were made.

## Verified inputs

Drive folder: https://drive.google.com/drive/folders/1fBo2BB8QZ3bcRRl7cpH5b2Qhhpi3zEGK

| Input | Bytes | SHA-256 |
|---|---:|---|
| part001 | 209,715,200 | `2b19f36726f2616ce20e7d0f6515ac1fa9f4cb527e061a42c1651558745d599f` |
| part002 | 209,715,200 | `58e5506925f24a3979b1b06d268afc074242e31b6f6480e8e250cb8f33a98857` |
| part003 | 209,715,200 | `7c9612cf6a21d843601326a8ad6622f232300571ccb1faaa6c5e25b7fe472bd9` |
| part004 | 143,438,484 | `4bb0f964ecf7a83d0e8c20a426088c140af52a8c954e77a4b2b4e15c88348dc2` |
| Reconstructed APK | 772,584,084 | `604fd7eef72410fe6d33d891571c19c93d3accb6e43e52645895948b03e743d8` |

All part sizes/hashes and the complete hash match `SAOMD-2.4.0-PARTS-MANIFEST.json`. The folder also contains an unsplit APK with the same listed size; its bytes were not separately downloaded or compared.

Android binary manifest: package `com.bandainamcoent.saomdeu`, versionName `2.4.0`, versionCode `510`, minSdk 16, targetSdk 30. The supplied file has 18,504 ZIP entries, all passing CRC. Its single library under `lib/` is ARMv7 `libcocos2dcpp.so`, 22,363,512 bytes, SHA-256 `dbbda2fdaf401fdf722347f2b6293ccfc7fd68604197b458c7c62bc3778c2b96`.

The v1 signing block's CMS signature verifies offline. Its signed manifest hash and all 18,501 payload entry SHA-1 digests match, with no uncovered non-META-INF payload entries. The certificate subject identifies NAMCO BANDAI Games Inc.; certificate SHA-256 is `336ca2245718a9ca1672bf0bf2d324b29a836d899848ac0e8c08ba79097c03b3`. Verification used `-noverify`, so this establishes internal signature integrity, not independent publisher trust. APK v2/v3 signatures were not verified. “Original” here identifies the user's supplied archive, not an independently authenticated release provenance.

## Actual native network and Photon code

The ELF contains exported ExitGames LoadBalancing and Photon SDK methods. These are implemented functions, not merely endpoint strings. The disassembly also establishes app-side calls into them.

All addresses below are ELF virtual addresses for **this ARMv7 library only**. Callable Thumb entry values have bit 0 set; instruction addresses in the table are even.

| Evidence | Instruction address |
|---|---|
| App wrapper begins; later uses embedded Client at owner + 4 | `0x68b11c` |
| Wrapper calls `getLocalPlayer`, then `MutablePlayer::mergeCustomProperties` | `0x68b160`, `0x68b166` |
| Two branches in that wrapper call `Client::connect` | `0x68b21e`, `0x68b2b8` |
| App update wrapper tail-calls `Client::service(true)` through a linker veneer | `0x68b8c4` |
| App calls `Client::opCreateRoom` | `0x68b780`, `0x695dd0` |
| App calls `Client::opJoinRoom` | `0x696180` |
| SDK connect implementation | `0xc471b0` |
| SDK service implementation | `0xc47378` |
| SDK property setter checks `getIsInGameRoom` before forwarding | `0xc4a96a` |

The property path matters: the app merges custom player properties before either connect call in the wrapper at `0x68b11c`. `MutablePlayer::mergeCustomProperties` updates a local hashtable and may invoke a virtual method at slot `0x84` when it changes. The SDK `opSetPropertiesOfPlayer` implementation returns without forwarding when `getIsInGameRoom()` is false. Thus a trace showing getLocalPlayer/property update while disconnected is compatible with pre-connection setup. It does not by itself prove a missing connection hook or a network packet failure. This is evidence from build510, not proof of identical build555 behavior.

The service path is also present. The app wrapper at `0x68b89c` executes local work and tail-calls service on owner + 4 with argument true. Linker veneer `0x86ebac` resolves to the Client service PLT entry; the SDK service wrapper then delegates to PhotonPeer service via another veneer. A direct-call-only search would miss these branches. Static presence does not establish that the scheduler actually invokes this loop at runtime.

The connect wrapper calls `AuthenticationValues::setParametersWithUsernameAndToken` at `0x68b1c8`, establishing that the original path supplies custom authentication parameters. It then branches on a byte loaded from its settings object at `+0x54`. Literal/GOT resolution identifies two concrete server-selection paths: the call at `0x68b21e` obtains the SDK `Client::M_NAMESERVER` object through relocation `0x1534acc` and passes final argument 0; the call at `0x68b2b8` constructs the literal `taxbizgf.room-defrag-eu.wrightflyer.net` at `0x11e2304` and passes final argument 1. Both construct an empty username argument for connect. The flag/enum names, settings provenance, authentication token semantics, and server's present availability have not been established. These are not interchangeable with a generic REST URL; no embedded IDs or auth material were reused.

RTTI/string evidence includes `l_client::PartyNetwork`, `onRegisterMultiPlay`, `startPolling`, and `LC_PartyNetwork_retry_to_register_multiplay`. Ownership of each anonymous wrapper has not been definitively mapped to that named class. Do not rename or patch anonymous functions on this evidence alone.

Native strings include:

- `https://api-defrag-eu.wrightflyer.net/api`
- `https://assets-defrag-gl.gree.net/assets/`
- `taxbizgf.room-defrag-eu.wrightflyer.net`, resolved as the server argument on one connect branch
- `quest/multi/start`, `quest/multi/save`
- `lottery/active-list`, `lottery/character/detail/`, `lottery/equipment/detail/`
- `lottery/draw`, tutorial/bonus/medal/event/selection draw variants
- `{0}lottery/ratio?master_lottery_id={1}`

Their presence identifies client capabilities; it does not prove a request's timing, HTTP method, complete schema, or server availability. No original endpoint was contacted.

## Scout and asset findings

There are 17,893 `assets/` entries and 218 paths containing `lottery`. Original character/equipment result scenes, Scout controls, crystal consumption/reward dialogs, and Quest Board party scenes are bundled. Concrete examples include `assets/ui/lottery/character_lottery_s.csb`, `assets/ui/lottery/character_lottery_result_s.csb`, and `assets/ui/quest_board/quest_board_party_info_s.csb`.

Native string keys include `master_lottery_id`, `count_type`, `remain_resource`, `function_lock`, `replace_item_list`, and `replace_item_amount`. These support comparison with the repository's Scout translators, but do not establish compatible object layout, count-type enums, historical odds, or all response fields. No rates or ownership records were manufactured from banner art.

The English `project.manifest` is readable JSON, with Cocos2d-x v3.7, manifest version `0.0.0`, content path `4f5ab2ef33f630e93a8adf3f0631f035/`, and 44,385 asset records. A path comparison against `assets/en/<key>` and `assets/<key>` finds 27,144 unmatched keys, including downloadable ZIP records and later Scout still images. This is a path-level content inventory, **not** a count of necessarily broken assets: downloadable packages and alternative resolution may cover some records. It nevertheless prevents a claim that the APK contains all historical downloadable content or server master data.

## Repository comparison and isolation

Read repository heads:

- `main`: `23c0333a5e8ab661fbc12577a9a7701641977aa1`
- `codex/personal-backend`: `d454f3c0d453249725d0db38942fb35246e4e5da`
- `codex/p44869e-duplicate-scout-review`: `c75dddec70f7dbd824e70d49a5e5599cf1023924`

The separate local branch `analysis/saomd-240-original` starts from the Scout review head. No existing remote branch was changed or pushed.

`main` documents P4.48.60. The development branches contain later notes through P4.48.68 and a duplicate-only Scout recovery guard. Their labels and historical handover do not supply a verified exact installed P4.48.69 APK, source bundle, or matching runtime capture. The handover explicitly records that P4.48.53–60 artifacts were tested outside that branch and were not reproducible from it.

The existing `client/native_lottery.js` and original ELF evidence tools target build555 ARM64, with different native hashes, pointer sizes, layouts, and RVAs. The build510 ARMv7 addresses above must never be inserted into those hooks. `tools/live_scout_backend.py` initializes through a local-state merge and can submit draw transactions; it was inspected as source only and never instantiated or run. Existing wallet, ownership, journal, and Scout recovery behavior was left unchanged.

## Implemented and validated

`tools/saomd240_archive.py` verifies pinned manifest identities, order, sizes and SHA-256 values, reconstructs into a temporary file, verifies the result before exclusive publication, rejects duplicate ZIP entry names, checks ARM identity/native hash, and audits all ZIP CRCs. It has no network/device/backend code.

`client/saomd240_photon_observer.cjs` is a manually enabled diagnostic helper with a seven-method profile in `analysis/saomd240/photon-profile.json`. It checks ARM/32-bit identity and all expected instruction prefixes before attaching anything. It correlates Client pointers, method counts and call/return pairs; logs connect/create/join acceptance returns; rolls back partial attachment on failure; and exposes detach. It does not read authentication/property payloads, call native game functions, force connection/service, replace results, or write game data. Prefix matching supplements host archive verification; it is not a full runtime module hash. The observer is deliberately not auto-loaded into any existing boot script.

Validation completed:

- Full reconstructed APK size/hash, all four part hashes, native hash, ZIP CRCs, signed payload digests.
- Offline audit against the actual reconstructed APK.
- Python tests: manifest acceptance; reordered/missing/corrupt/path-escape part rejection; same-size corruption and truncation rejection.
- Node harness: wrong architecture and wrong prefixes attach zero hooks; incomplete profile rejection; partial-attachment rollback; Client event/return correlation; detach.
- Profile instruction prefixes extracted from the exact native library.

The probe has **not** been validated in Frida on a device. It is a diagnostic candidate, not a demonstrated runtime fix, and it does not yet collect constructor/destructor or asynchronous connection-callback history. No gameplay/multiplayer integration tests were performed.

## Restoration proposal and remaining proof

1. Archive the exact working P4.48.69 APK/boot/source hashes and matching native module before preparing any compatible build555 probe. Keep that checkpoint and live account untouched.
2. On an isolated test install/account, collect the exact multiplayer Client's construction, connect entry/acceptance, asynchronous connection/auth callbacks, disconnect/replacement, and service activity from startup through quest selection. The supplied ARMv7 probe is only a starting point for this original APK; build555 requires a separately verified profile and expanded lifecycle coverage.
3. Map the build555 owner/update path against the original flow. Preserve pre-connect property caching. Repair only the proven missing initialization/scheduling/configuration edge; do not globally fake Photon states or player numbers.
4. Determine whether a compatible Photon service is available and prove authentication, matchmaking/game-server transitions, callback order, room properties, event codes and serialization. An HTTP room endpoint alone does not implement that SDK protocol.
5. Validate two isolated clients through create/join, actor assignment, synchronized quest start, gameplay events, disconnect/rejoin and completion. Separately validate reward/save transactions and Scout retry/idempotency against disposable state before considering promotion.

No validated behavioral restoration patch can yet be justified from static evidence alone. Missing runtime lifecycle evidence, exact P4.48.69 artifacts, protocol/backend compatibility, downloadable content, historical master data/rates, and two-client integration remain material limits. The supplied APK is useful reference material; it does not recover the original server or live account state.
