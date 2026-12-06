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
