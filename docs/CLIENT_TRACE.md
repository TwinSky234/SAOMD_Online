# Build 555 client trace

The base manifest identifies `com.bandainamcoent.saomdeu`, version **3.0.2**, versionCode **555**. The supplied ARM64 split has the same package and versionCode. This is a manifest match, not verification of every split signature or an installation test.

## Analytics correction

The earlier `setOfflineMode` string is **not evidence of a game unlock switch**. The native function at `0xb3da98` resolves Java class `com/adjust/sdk/Adjust`, method `setOfflineMode`, signature `(Z)V`. The DEX methods belong to Adjust's analytics SDK and pause/resume analytics handlers. Do not patch these to restore scouting. Native `InitializeScene` and `StartScene` offline-confirmation type strings are separate leads that still require tracing.

## Driver dispatch

RTTI and AArch64 relative relocations identify these vtables and method targets (virtual addresses):

| Operation / slot | RealDriver (`0x2203a48`) | DummyDriver (`0x2203158`) |
|---|---|---|
| Scout list / `0x298` | `0x12e1aec` | `0x12c7790`: `ret` |
| Scout detail / `0x2a0` | `0x12e1f40` | `0x12c7794`: `ret` |
| Draw / `0x2a8` | `0x12e27e0` | `0x12c7798`: `ret` |
| Ranking call / `0x2c8` | `0x12e3754` | `0x12c7b0c`: nontrivial body |

The list and draw call sites load slots `0x298` and `0x2a8` from the driver object at caller offset `+0x10`. RealDriver callback type names independently identify `fetchLotteryActiveList`, `fetchLotteryDetail` and `drawLottery`. The dummy implementations of the three scout slots immediately return. This is verified code behavior when those methods are called; startup selection is now resolved statically: the factory at `0xdce210` calls `0xba3f5c`, which is `mov w0, #1; ret`; the branch at `0xdce26c` therefore falls into dummy-driver allocation. Its GOT entry at `0x2488240` relocates to dummy vtable header `0x2203148`. A device run is still needed to verify the loaded client matches this code and the full UI flow. The ranking dummy method is not a no-op and must be examined separately.

Only references to driver vtable headers found by the initial ADRP/ADD scan are at `0x12bb0c0` (dummy) and `0x12ccb78` (real). The dummy reference at `0x12bb0c0` is in its destructor; it was not the constructor. Actual dummy initialization is inline in the startup factory through the GOT. The real constructor is called at `0xdce2b8` and `0xdf0f9c` (the latter inside a maintenance request path). Changing every driver globally would risk breaking the existing offline quest/save flow; a scoped scout adapter is a candidate, not an implemented fix.

## Request construction

The draw builder beginning at `0xded2d8` assembles a cocos2d Value map:

| Key | Source at entry | Evidence |
|---|---|---|
| `master_lottery_id` | `w1` | Key reference `0xded340`, assignment call `0xded36c` |
| `count_type` | `w2` | String at `0x1b6d34a`, assignment `0xded3b4` |
| `step` | `w4` | Inline string, assignment `0xded3f0` |
| `numbers` | `x6` | Inline string, structured-value assignment `0xded43c` |

`w3` selects a route via a jump table; the default is `lottery/draw`. The `numbers` value is not established to be a simple pull count. Integer type tags differ for count_type versus master_lottery_id/step; do not invent enum mappings or an HTTP schema from these observations. The request is dispatched through driver slot `0x2a8` at `0xded4dc`. Transport method, authentication, serialization and response contract remain unresolved.

The list builder at `0xdecce0` starts with `lottery/active-list` and conditionally formats `{0}/{1}` using its integer argument before dispatching through `0x298`. Therefore, implementing only one literal list URL could miss client paths.

A parser at `0x13387d0` looks up `function_lock` and iterates values into a vector of 32-bit entries. The meanings of those IDs and the UI consumers have not been established. An empty list is not yet a verified unlock response.

## Reproduction and limits

Install `capstone==5.0.9` and `pyelftools==0.33` in an analysis environment, then run:

```sh
python -m tools.trace_arm64_client split_config.arm64_v8a.apk --output trace.json
```

The tool checks the exact APK hash, resolves driver RTTI/vtables, translates virtual addresses through ELF load segments, and disassembles the relevant windows. [Committed evidence](native-arm64-trace.json) includes instructions and hashes. Manifest/DEX inspection used androguard 4.1.4. No original APK or hosted database was modified during this trace.

Still required before an installable restoration: driver-selection and UI-lock tracing, transport and response parsing, an adapter using authenticated backend operations, asset dependency checks, signed build creation and on-device launch/draw/restart/ranking tests. There is no tested unlock patch yet.

## Scout-first continuation (2026-09-23)

The offline predicate has 70 direct call sites in this native image. Globally returning false changes paths beyond scouting, including user, UI and resource behavior; no blanket offline-switch patch is shipped.

The real draw callback at `0x1335974` reads an optional `data` map (falling back to the response map), then `items`. Item parsing references `master_data_id`, `user_data_id`, `character_replace_item_id`, `replace_item_amount`, `item_type`, `amount`, `total`, `animation_rarity`, `is_new`, and `is_evolution`. Additional result parsing references `new_price`, `remain_limit_count`, `remain_resource`, `new_added_gift_count`, `new_step_type`, `new_label_image`, and `reward_bonus_item`. These accesses identify required compatibility work, not a validated full response contract or a justification to fabricate all fields with zero.

`RealDriver::drawLottery` calls transport wrapper `0xe43bf4`, which passes request-type 1 to `0xe42e64`. That transport combines the GameApi base address with the route, serializes the request map, constructs headers, and conditionally transforms the body according to a runtime flag at a settings-object offset `0x4a`. This makes a simple URL-only replacement insufficient evidence of compatibility. No traffic was sent to retired official endpoints during analysis.

All three complete asset packs are now received and verified. See [client test instructions](CLIENT_TESTING.md) for the BlueStacks ABI metadata check and the separate native-ARM64 observation probe. The latter is not assumed to work through BlueStacks native translation. Runtime compatibility is still unverified.

## Menu gates and scout-list parser

The reproducible tracer now resolves the footer button pointer table through ELF
relocations. Footer tag 22 is `button_equipment_lottery`; tag 23 is
`button_character_lottery`. Their touch callback at `0x1176e44` forwards the
widget tag to scene dispatch at `0xe7fdf4`, which first calls availability
function `0xe80e30`. The two scout branches are distinct.

Equipment scout maps to release ID 6 through the table at `0x1bac720`.
`0xdeffb4` checks release availability (`0xfc4fc0`) and the inverse of a saved
`function_lock_{0}` setting (`0xfc50e8`). In the offline branch, release IDs
1–18 use mask `0x2f5e`; bit 5 for release ID 6 is zero. This identifies one
equipment-scout gate, not every gate on the character scout path. It does not
justify making all features available or changing the global offline predicate.

The active-list success callback is `0x1338560`, resolved from its callback
vtable at `0x2208868`, invoke slot `+0x30`. It looks up `lottery_list` in its
input map and passes each element to the Lottery parser at `0xc5e14c`.
That parser first reads a nested `info` map. Verified info fields include
`id` (uint32), `type` (int32), `name` and `description` (strings),
`master_announcement_id`, `is_force_display_announcement`, `opened_at`,
`closed_at`, `step_type` (array), and `label_image` (array). It separately
parses `price_list`, including `consume_type`, `consume_master_item_id`,
`remain_limit_count`, `count_type`, and `button_image_path`. The surrounding
transport envelope and enum semantics are still unverified.

The observation probe now distinguishes active-list and draw parsing and
records string-field names as well as numeric/container-field names. It still
emits no field values and changes no execution. Its existing ARM64 runtime
restriction remains: this is not a working rootless BlueStacks installation.

The supplied base APK declares `allowBackup=false`, omits `debuggable`, and
uses `extractNativeLibs=true`. The user's device reports `su: not found`.
An ordinary root-based attach workflow is unavailable; a rebuilt diagnostic
or integration APK needs separate signing and device verification. No such
APK is produced by these tracing changes.
