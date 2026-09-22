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

The list and draw call sites load slots `0x298` and `0x2a8` from the driver object at caller offset `+0x10`. RealDriver callback type names independently identify `fetchLotteryActiveList`, `fetchLotteryDetail` and `drawLottery`. The dummy implementations of the three scout slots immediately return. This is verified code behavior when those methods are called; selection of the dummy driver during actual startup is **not yet proven**. The ranking dummy method is not a no-op and must be examined separately.

Only references to driver vtable headers found by the initial ADRP/ADD scan are at `0x12bb0c0` (dummy) and `0x12ccb78` (real). Their initialization callers are the next selection-tracing targets. Changing every driver globally would risk breaking the existing offline quest/save flow; a scoped scout adapter is a candidate, not an implemented fix.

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
