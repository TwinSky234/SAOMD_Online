# Scout-first client integration: current test package

The hosted personal API is working independently. The original app is **not restored** by these tools. There is no signed client patch or verified original scout response adapter yet. Scouting comes first; original-app ranking integration follows a verified draw/inventory/restart flow.

## What the supplied client proves

Build 555 forces the offline driver during startup, and that driver has empty scout methods. This is now code-traced, not inferred from a string. Seventy call sites use the offline predicate, so changing it globally would affect more than scouts. The request builder and partial result parser are recorded in [CLIENT_TRACE.md](CLIENT_TRACE.md).

## Asset completeness — resolved by Drive delivery

All three original asset-pack APKs were downloaded from the user-provided Drive folder on 2026-09-23. They contain all 41,922 listed asset entries. All 41,925 JAR-manifest digest entries (including each AndroidManifest) verified, with zero errors; manifests match the prior repository copies byte-for-byte. Package ID and versionCode match build 555. All 154 previously uploaded BIN files match the originals under `assets/en/data/`. This verifies archive/content integrity and manifest identity, not Android APK signing schemes. See [verification results](asset-pack-verification.json). No further individual image uploads are needed.

The following table is the **historical GitHub-only inventory before the Drive delivery**, not a current missing-file count:

The three uploaded JAR manifests were downloaded and checked against their Git blob SHA-1 values. Unfolding their continuation lines yields:

| Pack | Listed asset paths | Paths present exactly in repository | Scout-named paths |
|---|---:|---:|---:|
| InstallTimeAssetPack | 28,749 | 1 | 70 |
| InstallTimeAssetPack2 | 4,976 | 3 | 0 |
| InstallTimeAssetPack3 | 8,197 | 0 | 57 |

These are path comparisons, not content deduplication: the uploaded flattened master BINs may correspond to manifest entries under `assets/en/data/`. The missing images, CSB layouts, SSBP animations and audio cannot be regenerated from those master tables. The repository currently contains no PNG/JPG/SSBP image or animation entries. All 127 scout-named paths are absent at their original locations; some are master-data paths that may exist flattened. The detailed list is [asset-pack-inventory.json](asset-pack-inventory.json). The 127 names are a search subset, not a complete scout dependency list: shared fonts, layouts, portraits and textures also matter.

The current packs are already received. For future transfers, preserve whole original asset-pack APKs, or ZIP each extracted asset-pack folder with its original directories. Do not upload individual pictures. If a pack exceeds the upload interface's limit, run from this repository on your computer:

```sh
python -m tools.split_upload split /path/to/asset-pack.apk upload-parts/pack1
```

Upload `manifest.json` and all `part-*.bin` files from that directory together. Each part is at most 20 MiB. Repeat with a separate directory for each pack. Reassembly preserves the exact original APK:

```sh
python -m tools.split_upload join upload-parts/pack1 restored-pack1.apk
```

The join command checks each part and the complete file hash before publishing the result, refuses path traversal and existing output files, and never extracts or executes the APK. The manifests themselves do not contain the missing resources.

## BlueStacks Pie 64-bit: check the installed ABI first

The user confirms offline battles work in BlueStacks Pie 64-bit with a Galaxy S22 Ultra device profile. That display profile is not proof of the game native ABI. The existing ARM64 Frida probe is **not yet validated for BlueStacks native translation** and rejects a non-ARM64 process. Do not run it under the assumption that a 64-bit emulator must expose an ARM64 process.

1. In BlueStacks 5, enable **Settings → Advanced → Android Debug Bridge → Save changes**, following [BlueStacks support](https://support.bluestacks.com/hc/en-us/articles/23925869130381-How-to-enable-Android-Debug-Bridge-on-BlueStacks-5).
2. Use the local address shown in those settings. Keep the working game installed.
3. Run `python -m tools.bluestacks_info --connect 127.0.0.1:PORT` from this repository, replacing `PORT` with that shown port. The tool finds the standard BlueStacks ADB executable or accepts `--adb PATH`. It queries only package/version/ABI/split metadata, never root or save data. If multiple instances are connected, it requires an explicit selection.
4. Return the small `bluestacks-saomd-info.json` file. Its primaryCpuAbi/native-bridge properties determine whether the current ARM64 trace applies or the ARMv7 library must be targeted. If properties are inconclusive, further runtime inspection is needed.

The metadata parser and multiple-device selection checks pass locally; this collection script has not been run on the user’s Windows machine.

## Native ARM64 device observation

This workspace has no Android device, ADB, emulator or KVM available. Native patch behavior cannot be validated here. The probe is intended for a separate **ARM64 Android test installation of the supplied build 555** with a compatible Frida server or Gadget already available. A stock non-rooted phone does not automatically provide this capability. Do not uninstall the user's only saved game to prepare a test environment.

The Python `frida` package and device Frida runtime must be compatible. Use [Frida's Android setup guide](https://frida.re/docs/android/) and [JavaScript API documentation](https://frida.re/docs/javascript-api/). These tools are for an operator who already has an instrumentation-capable test device; they are not a one-click APK installer.

With the game running and the test device connected by USB:

```sh
python -m tools.capture_client --output client-capture.jsonl --seconds 180
```

Use `--spawn` only to start a fresh test process when needed. Open the scout entry and, if available, the ranking entry. Return the small JSONL log. It records driver selection, offline-check callers, scout call arguments, request field types and accessed response field names. It does not write game data, replace return values, unlock menus, redirect endpoints, record authorization headers, submit automatic draws, or change the live backend. If the disabled UI never reaches scout calls, the log will show that; the tool does not promise to recover a retired server response.

Before installing hooks, the host verifies the loaded executable section SHA-256 against the supplied ARM64 library. A mismatch installs no hooks. Adjacent one-instruction dummy methods are intentionally not hooked because interception trampolines can overlap. Invalid memory reads are bounded/caught; hook installation errors detach hooks already installed. The session is time-limited and detaches at completion.

Three Node tests cover hash-rejection behavior, route restrictions and credential/value exclusion from request-shape logs. Two Python tests cover upload round-trip, corruption rejection, path validation and overwrite refusal. These tests are **not** device validation. The Frida probe itself has not been exercised inside Android yet.

## Completion gate

An integration is ready only after a test device can open scouts with assets, load the intended personal pool, draw once, retry without double charging, retain the character after restart, and keep its offline quest/save flow working. Ranking then needs quest result mapping, score submission, restart persistence and event UI verification. Until those gates pass, no claim of a fully restored APK is made.

## Confirmed installed build (user ADB output, 2026-09-23)

The device at `127.0.0.1:5555` reports build 555 / 3.0.2, `primaryCpuAbi=arm64-v8a`, no secondary ABI, and `ro.dalvik.vm.native.bridge=libnb.so`. Supported ABIs are `x86_64,x86,arm64-v8a,armeabi-v7a,armeabi`. This confirms the installed native library variant matches our static ARM64 analysis. It does not establish that ARM64 Frida interception works through the bridge. The address is local to the user's Windows PC, not reachable from the analysis workspace.
