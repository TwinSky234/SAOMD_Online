# BlueStacks rootless bridge test — scout is not enabled yet

This package builds a diagnostic copy of the supplied build-555 game. It tests whether an ARM64 Frida Gadget can reach the game's native code under BlueStacks Pie 64-bit. It does **not** connect scout requests to Supabase or unlock the scout menu. A successful diagnostic capture is needed before attempting the native scout adapter on this emulator.

Use a **fresh, separate BlueStacks Pie 64-bit instance**. Keep the instance containing your existing save. The changed signing certificate cannot update the original game, and the supplied installer refuses to replace any existing SAOMD installation. It never uninstalls or resets an app.

## Files and prerequisites

- The original base APK, ARM64 split, all three complete asset-pack APKs, and the other original language/density splits, together in a local folder containing only this game's APKs. No new uploads are needed.
- Python 3.11 or newer, Java 17, and BlueStacks with ADB enabled.
- About twice the total APK size plus 1 GB of free disk space.
- Run the following commands from the extracted helper folder (the folder containing `tools` and `client`). Example paths are editable.

## Build locally

```powershell
python -m tools.prepare_bridge_test --apks "C:\SAOMD-APKs" --output "C:\SAOMD-Bridge-Build"
python -m pip install frida==17.18.0
```

The first command verifies the supplied base/ARM64/asset-pack fingerprints, downloads pinned official tools, patches the Java loader in a copy of the base APK, adds Gadget to a copy of the ARM64 split, and signs/verifies the complete copied split set with one test certificate. Original APK files remain untouched. The generated Gadget authentication token stays in `C:\SAOMD-Bridge-Build\bridge\gadget-token.txt`. Do not upload that token file.

The initial downloads and copying/signing the large asset packs can take several minutes. A failed preparation leaves its output for diagnosis; use a new output directory for a retry.

## Install in the empty test instance

Find the fresh instance's ADB port in BlueStacks. Do not assume it is `5555`, which was the original game instance's port. Replace `TEST_PORT` below with that numeric port:

```powershell
$adb = "$env:ProgramFiles\BlueStacks_nxt\HD-Adb.exe"
& $adb connect "127.0.0.1:TEST_PORT"
python -m tools.install_bridge_test --bundle "C:\SAOMD-Bridge-Build" --serial "127.0.0.1:TEST_PORT"
```

The installer validates the signed file hashes and checks that SAOMD is absent before issuing a single split-set installation. If the original game is present, it stops. Do not uninstall your original game to make this check pass.

## Connect and capture

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\Connect-BridgeProbe.ps1 -Serial "127.0.0.1:TEST_PORT" -TokenFile "C:\SAOMD-Bridge-Build\bridge\gadget-token.txt"
```

The helper forwards only the local diagnostic port, asks you to launch the diagnostic app, and then attaches to Gadget. The app intentionally waits during launch until the helper resumes it. After connecting, let the game reach its offline home screen and try the scout entry once. No draw is sent and no diamonds are spent by the diagnostic tools. Capture ends after 180 seconds or Ctrl-C and removes the forwarding rule it created.

Return `client-capture.jsonl`. A useful capture contains `text-verification` with `accepted: true` and `probe-ready`. If it fails before producing a file, return the terminal error instead. Frida/BlueStacks native-bridge compatibility has not been device-tested; an unsupported-architecture or loading error is a test result, not evidence that scout works.

The real scout result test remains blocked on the native callback adapter, verified banner/response metadata, and applying the persistent character-ID mapping. Do not substitute the custom `/v1/gacha/draw` response directly into the native callback.

## What was verified here

On 2026-09-24, the supplied base and ARM64 APK copies were successfully rebuilt and signed. Both generated APKs passed zip alignment and v1/v2/v3 signature verification with the same test certificate. Re-reading the generated DEX confirmed that `Cocos2dxActivity.onLoadNativeLibraries` first loads the original native library, then invokes the diagnostic loader. Original manifest/resource bytes and the game's native library remain unchanged. No device installation or runtime capture has occurred here. The full three-pack signing step runs on your PC using its local copies.

Thirty targeted Python tests and three JavaScript probe tests passed, including refusal to replace an existing installation and rejection of corrupt APKs before contacting ADB. PowerShell itself was not executed in this Linux workspace.

Official tool references: [Frida Gadget](https://frida.re/docs/gadget/), [Apktool 3.0.3](https://github.com/iBotPeaches/Apktool/releases/tag/v3.0.3), [Frida 17.18.0](https://github.com/frida/frida/releases/tag/17.18.0), and [Uber APK Signer 1.3.0](https://github.com/patrickfav/uber-apk-signer/releases/tag/v1.3.0). Download hashes are pinned in the builder. The test signing certificate is not a production credential; no backend player token is included in the APKs.
