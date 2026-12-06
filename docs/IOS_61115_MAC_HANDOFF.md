# Compile SAOMD_Revive build 61115 on macOS

Clone this repository, run the Mac build command, and install the verified IPA using the existing signing setup. The app is the regular online SAOMD_Revive game. Its build number is **61115** and its display name is **SAOMD_Revive**.

## Clone and compile

Use a full Xcode installation with the iPhoneOS SDK and standard CPython 3.11 through 3.14. Confirm that Xcode is selected and that its device SDK is available.

~~~bash
xcodebuild -version
xcrun --sdk iphoneos --show-sdk-path
~~~

Clone the latest default branch. If the Mac already has the repository, fetch the latest main into a clean local checkout.

~~~bash
git clone https://github.com/TwinSky234/SAOMD_Online.git
cd SAOMD_Online
bash tools/build_ios_61115_macos.sh
~~~

If python3 points to a different version, select an installed supported interpreter.

~~~bash
SAOMD_PYTHON=/absolute/path/to/python3.11 bash tools/build_ios_61115_macos.sh
~~~

The command checks the committed input hashes, creates a fresh directory under artifacts/, installs the three pinned Python packages from PyPI, downloads and verifies Frida Gum 17.24.3, compiles the ARM64 iPhone library, packages the IPA, and runs verification. Internet access is used for the Python and Frida downloads. [LIEF](https://pypi.org/project/lief/0.17.0/), [Capstone](https://pypi.org/project/capstone/5.0.9/), [Unicorn](https://pypi.org/project/unicorn/2.1.4/), [Frida](https://github.com/frida/frida/releases/tag/17.24.3)

At completion it prints the full path to artifacts/ios-61115-macos.XXXXXXXX/package/SAOMD_Revive.ipa. The adjacent release.json records the size and SHA-256. compile.log and package.log are retained in the same build directory.

## What is in the clone

| Path | Purpose |
| --- | --- |
| ios/ | Current iOS restoration source for continued development. |
| ios/release-reference/61115/ios/ | The exact native source snapshot used for the released 61115 baseline, with its macOS compiler entry point. The first Mac build uses this snapshot. |
| ios/release-inputs/61115/ | The prepared 61114 base IPA, 61113 hook-verification inputs, 61115 artwork, and their hash manifest. |
| tools/build_ios_61115_macos.sh | End-to-end Mac compilation and packaging command. |
| tools/package_ios_61115.py | Packager and verifier for the freshly compiled library. |
| tools/verify_ios_61115_inputs.py | Checks the committed compiler source and app input hashes. |
| supabase/ | Backend functions, catalog data, and database migrations. |
| catalog/, fb/, generated/ | Recovered catalogs, schemas, and generated data. |
| docs/handoff/saomd-conversation/ | Chronological user/Codex conversation and screenshots. |

The current development source includes later startup and download experiments. The build command uses the committed release snapshot to reproduce the 61115 client baseline. For later feature work, inspect the current source and the release snapshot before selecting the next build's source.

The recovered game executable and prepared app resources come from the committed base IPA. The project compiles restored client behavior into SaomdBridge.dylib. The packager embeds that new library and the Underworld episode while preserving the prepared game executable.

The app's runtime service configuration comes from its Info.plist and bootstrap code. Historical labels such as diagnostic-only remain in bridge metadata. Login, saved progress, multiplayer, and runtime resource downloads use the existing services.

## iPhone Simulator compatibility

The standard build command produces an IPA for a physical iPhone or iPad. A supported full-game Simulator rebuild is blocked by the missing original game-engine source. A separate binary-conversion experiment is described below; its runtime compatibility has not been established.

The binary audit on 7 December 2026 found the following in the prepared 61114 app and the released 61115 app.

| Component | Recovered build target |
| --- | --- |
| `Payload/QAGL.app/QAGL` | One ARM64 executable, with `LC_VERSION_MIN_IPHONEOS`, minimum 8.0 and SDK 14.4. Its bytes are retained unchanged between these two builds. |
| `Payload/QAGL.app/Frameworks/SaomdBridge.dylib` | One ARM64 dynamic library, with `LC_BUILD_VERSION` platform 2 (`iOS`), minimum 15.0 and SDK 16.4. |
| App metadata | `CFBundleSupportedPlatforms` is `[iPhoneOS]`, `DTPlatformName` is `iphoneos`, and `MinimumOSVersion` is 15.0. |

Neither native image contains an iOS Simulator platform 7 build or an x86_64 slice. The two ARM64 platforms also require distinct builds on an Apple silicon Mac. Apple's [TN3117](https://developer.apple.com/documentation/technotes/tn3117-resolving-build-errors-for-apple-silicon) documents why precompiled iOS device libraries must be rebuilt for the Simulator target.

The repository contains the restoration bridge source and prepared game executable. It has no original game-engine source or Xcode app project that can rebuild that executable for Simulator. Switching the bridge's SDK or changing the app's platform metadata would leave this dependency unresolved. The existing macOS host tests exercise individual restoration components and do not launch the full game.

A supported Simulator rebuild requires an authorized Simulator-compatible game executable and its dependencies, or the original game-engine source and dependencies to build against the `iphonesimulator` SDK. The [source and archive search](IOS_SIMULATOR_SOURCE_SEARCH.md) found neither among the examined public projects and local archives. This does not establish that no private developer build exists.

### Experimental Apple silicon Simulator trial

ARM64 device binaries can sometimes be converted for an Apple silicon Simulator, as demonstrated by [Simforge](https://github.com/EthanArbuckle/simforge) and [Bogo's investigation](https://bogo.wtf/arm64-to-sim-dylibs.html). The experiment here uses Apple's `vtool` on a copied executable. It does not run those third-party conversion programs.

On an Apple M-series Mac, with full Xcode and an installed iOS Simulator runtime, run:

~~~bash
bash tools/build_ios_61115_simulator_macos.sh
~~~

The command verifies the committed release inputs, works in a new directory under `artifacts/`, compiles the restoration bridge using the `iphonesimulator` SDK and official Frida 17.24.3 ARM64 Simulator Gum library, and runs the existing hook-reader/trampoline packaging checks. It then prepares a copied app, converts the copied game executable's platform load command, sets Simulator app metadata, and ad-hoc signs the copy. A separate verification step checks that code, section locations, entry points and dependencies are preserved. The normal iPhone build command and its pinned release inputs are retained unchanged.

The script prints the candidate `.app` path and the manual `simctl` commands for installation and launch on the chosen Simulator. It does not install or launch the app automatically. Its intermediate IPA is only a packaging input and is not a physical-device release. The final Simulator `.app` is an experimental candidate, not a verified replacement for the device IPA.

The helper's portable copy and binary-integrity checks can run on Windows. Native compilation, Apple's platform conversion and signing, Simulator installation, and actual gameplay must run on the Mac. The script's completion only establishes the structural checks it reports. It does not establish a working title screen, tutorial, Town, audio, downloads, account transfer or multiplayer.

The game executable links legacy frameworks including OpenGLES, OpenAL, iAd and AssetsLibrary. Missing Simulator frameworks or symbols, device-specific runtime assumptions, and Frida graft-reader differences can still prevent startup. Preserve `compile.log`, `package.log`, the generated app manifest and verification report. If launching fails, capture the Simulator crash report and its missing-library or symbol message before deciding what needs porting. Keep the existing accounts, saves, party formations and backend settings unchanged during the trial.

## Verification and output

The input verifier checks SHA-256 and size for the packaging inputs and SHA-256 for every release compiler source file. The packager checks the base IPA, the newly compiled bridge, all 159 required hook offsets, 318 ARM64 reader cases, and 318 trampoline cases. It validates the ZIP, retained game executable, and episode artwork.

The output is an unsigned IPA. The compiler's --device-only option compiles the ARM64 iPhone library and skips the separate synthetic macOS host test suite. Use the user's existing iLoader signing identity when installing over their existing app.

Mac Codex should report the following after a build.

- The full IPA path, file size, and SHA-256 from release.json.
- Whether the native compile exited successfully.
- Whether packaging and hook verification passed.
- The compile and packaging log paths.
- Any device installation or gameplay checks that were actually performed.

The published Windows-built reference IPA has size 36,878,438 bytes and SHA-256 a0b65bb62e2019e4eff4a85b1cd9d6ae09335884d55fc1ac5c8f35b660bf25d1. A Mac compiler can produce different library and ZIP bytes. Compare the new IPA and embedded bridge against the newly generated metadata. [Reference SAOMD_Revive.ipa](https://drive.google.com/file/d/1OTAhYkwmjjXn2pS-7b8wSGJehOT710m0/view)

The first native Mac compile and device test remain pending. The packaging path was verified with the known released library, reproducing all 398 embedded IPA entries.

## Continue the restoration

The Underworld episode in 61115 is **Echoes at the Ferry**, with 11 pages and the supplied Eugeo and Eydis artwork. Runtime game resources download from the configured server.

Read the [conversation index](handoff/saomd-conversation/README.md) for feature history, screenshots, user requirements, and prior device results. The last current-source Node test run passed 507 of 509 tests. Two mission catalog assertions expect 113 entries while the catalog contains 125.

Building the IPA is a local client operation. Deployment and event administration use the existing backend workflows. The repository's manual Scout workflow is preserved as an operator action.
