# Compile SAOMD_Revive build 61115 on macOS

Compile the regular online SAOMD_Revive app on the Mac using Xcode, then package and verify the IPA. The resulting app connects to the existing login, save, multiplayer, and resource services. The build number is **61115**, and the display name is **SAOMD_Revive**.

Read this handoff first when continuing in Codex on the Mac. It reflects the user's latest request to compile the IPA.

## How this project builds

The app contains the recovered ARM64 game executable and its resources. The project compiles the restored client behavior into SaomdBridge.dylib, which the app loads at startup. The packaging script combines that freshly compiled library with the prepared app and checks the game executable and resource contents.

| Component | Location and purpose |
| --- | --- |
| Current development source | This Git branch, codex/mac-build-61115. The ios/ directory holds client code and supabase/ holds backend source and migrations. |
| Exact 61115 compiler source | reference/61115-compiler/ios/ in the source archive linked below. Use this snapshot for the first Mac compilation of 61115. |
| Mac compiler entry point | reference/61115-compiler/ios/build-bridge.macos.sh |
| IPA packaging entry point | outputs/ios-release-61115/package.py in the build-input archive |
| Runtime backend and resources | The packaged app retains the existing service addresses and resource configuration. |

Runtime service configuration comes from the prepared app's Info.plist and client bootstrap code. Historical metadata labels such as diagnostic-only remain in SaomdBridge.json.

The current Git checkout contains later local development changes in download and startup code. The release snapshot records the native source actually used for the existing 61115 IPA. Use the release snapshot for this compilation, then use the Git checkout when continuing feature development.

## 1. Get the two release inputs

Download these files through your signed-in private Google Drive account and keep their filenames in ~/Downloads.

| Input | Download |
| --- | --- |
| Exact source and supporting project tools | [SAOMD_Revive-61115-Mac-source.zip](https://drive.google.com/file/d/13pP_G1wR73DfpVuabD7jl9YIKADZgcrQ/view) |
| Prepared app, verification inputs, packaging script, and artwork | [SAOMD_Revive-61115-build-inputs.zip](https://drive.google.com/file/d/1xvUbgpvX-SYVi1YZw6ooB_xZv67BXl2N/view) |

The second archive includes the 61114 base IPA, the prepared 61113 hook-verification inputs, and the 61115 artwork. These are inputs used to assemble build 61115. The archive also includes the original release bridge, which the steps below replace with the freshly compiled Mac bridge.

Verify both downloaded files before extraction.

~~~bash
cd "$HOME/Downloads"
shasum -a 256 -c <<'SHA256'
754c2d6b3151184f5d65536c69b2336c04b39cd6b5f779e5051e70080c4a3375  SAOMD_Revive-61115-Mac-source.zip
171dd59a74f686ed7b92115c49f8d85599dfee57977a3f31aaa7ffafc9d775b3  SAOMD_Revive-61115-build-inputs.zip
SHA256
~~~

Both lines must report OK.

## 2. Prepare Xcode, Python, and a local build folder

Use a full Xcode installation with the iPhoneOS SDK. These commands should print the selected Xcode version and an iPhoneOS SDK path. If the SDK lookup fails, select the installed Xcode in Xcode Settings, Locations, Command Line Tools and repeat the check.

~~~bash
xcodebuild -version
xcrun --sdk iphoneos --show-sdk-path
~~~

Use standard CPython 3.11 through 3.14. The following commands use python3. If needed, replace it with the path to an installed interpreter of that version.

Run the remaining build blocks in the same Bash session. Start Bash in Terminal with the bash command if needed. Extract the two archives into a new local folder so their common SAOMD_Revive-61115 directory merges.

~~~bash
set -euo pipefail

python3 -I - <<'PY'
import platform
import sys
if (
    sys.implementation.name != "cpython"
    or not (3, 11) <= sys.version_info[:2] <= (3, 14)
    or getattr(sys, "abiflags", "")
    or platform.machine() not in {"arm64", "x86_64"}
):
    raise SystemExit("Select standard CPython 3.11–3.14 for arm64 or x86_64.")
print(sys.version)
print(platform.machine())
PY

build_parent=$(mktemp -d "$HOME/Downloads/SAOMD-61115-build.XXXXXXXX")
ditto -x -k "$HOME/Downloads/SAOMD_Revive-61115-Mac-source.zip" "$build_parent"
ditto -x -k "$HOME/Downloads/SAOMD_Revive-61115-build-inputs.zip" "$build_parent"
project="$build_parent/SAOMD_Revive-61115"
cd "$project"
printf 'Build folder: %s\n' "$project"

python3 -m venv .venv
.venv/bin/python -I -m pip --disable-pip-version-check install \
  --only-binary=:all: lief==0.17.0 capstone==5.0.9 unicorn==2.1.4
.venv/bin/python -I -m pip check
~~~

These pinned packages come from PyPI during setup. The compiler downloads and verifies Frida Gum 17.24.3 for iOS ARM64 during the next step. [LIEF](https://pypi.org/project/lief/0.17.0/), [Capstone](https://pypi.org/project/capstone/5.0.9/), [Unicorn](https://pypi.org/project/unicorn/2.1.4/), [Frida](https://github.com/frida/frida/releases/tag/17.24.3)

## 3. Compile the iPhone library

Run the native Mac entry point from the release snapshot.

~~~bash
cd "$project/reference/61115-compiler"
PATH="$project/.venv/bin:$PATH" \
  bash ios/build-bridge.macos.sh --device-only 2>&1 | tee "$project/mac-compile.log"
cd "$project"
~~~

The --device-only option compiles the ARM64 iPhone library and skips the separate synthetic macOS host test suite. It still performs source compilation and the bridge metadata checks. The build outputs are reference/61115-compiler/artifacts/ios-bridge/SaomdBridge.dylib and SaomdBridge.json.

A successful build exits with status zero and produces both files. Keep mac-compile.log when investigating an error. The historical outputs/ios-release-61115/build.sh records the original Windows/Linux build environment. The Mac entry point for these instructions is ios/build-bridge.macos.sh.

## 4. Package the freshly compiled bridge

Copy both the new library and its matching metadata into the packaging directory. Then run the packager with the virtual environment's interpreter.

~~~bash
cd "$project"
cp reference/61115-compiler/artifacts/ios-bridge/SaomdBridge.dylib \
   outputs/ios-release-61115/bridge-release/SaomdBridge.dylib
cp reference/61115-compiler/artifacts/ios-bridge/SaomdBridge.json \
   outputs/ios-release-61115/bridge-release/SaomdBridge.json

.venv/bin/python -I outputs/ios-release-61115/package.py \
  2>&1 | tee "$project/mac-package.log"
~~~

The packager validates the base IPA hash, checks all 159 required hook offsets, executes 318 ARM64 reader cases and 318 trampoline checks, and verifies the output ZIP and resource contents. It checks that the packaged game executable matches the prepared base and that the Underworld episode and portraits match their expected data.

It writes outputs/ios-release-61115/SAOMD_Revive.ipa, release.json, and bridge-verification.json. An assertion failure means this build has failed verification.

## 5. Verify the final IPA and report it

Run this after packaging. It checks the name and version inside the IPA, the retained bundle identity, the new bridge and its metadata, and the verification reports.

~~~bash
cd "$project"
.venv/bin/python -I - <<'PY'
from hashlib import sha256
import json
from pathlib import Path
import plistlib
from zipfile import ZipFile

project = Path.cwd()
out = project / "outputs/ios-release-61115"
compiled = project / "reference/61115-compiler/artifacts/ios-bridge"
ipa = out / "SAOMD_Revive.ipa"
release = json.loads((out / "release.json").read_text())
proof = json.loads((out / "bridge-verification.json").read_text())
metadata = json.loads((compiled / "SaomdBridge.json").read_text())
bridge = (compiled / "SaomdBridge.dylib").read_bytes()
digest = sha256(ipa.read_bytes()).hexdigest()

assert release["build"] == 61115
assert release["name"] == "SAOMD_Revive"
assert release["bytes"] == ipa.stat().st_size
assert release["sha256"] == digest
assert release["verified_graft_hooks"] == 159
assert release["verified_trampolines"] == 318
assert len(proof["cases"]) == 318
assert len(proof["trampoline_cases"]) == 318
assert metadata["sha256"] == proof["bridge_sha256"] == sha256(bridge).hexdigest()

with ZipFile(ipa) as archive:
    assert archive.testzip() is None
    plist_name = next(
        name for name in archive.namelist()
        if name.startswith("Payload/")
        and name.endswith(".app/Info.plist")
        and name.count("/") == 2
    )
    app_prefix = plist_name.removesuffix("Info.plist")
    info = plistlib.loads(archive.read(plist_name))
    assert info["CFBundleDisplayName"] == "SAOMD_Revive"
    assert info["CFBundleVersion"] == "61115"
    assert info["CFBundleIdentifier"] == "org.saomd.revival.private.startup3"
    assert info["SAOMDExternalResources"] is True
    assert not info.get("SAOMDExplicitAccountReset")
    assert archive.read(app_prefix + "Frameworks/SaomdBridge.dylib") == bridge

print("Verified unsigned IPA:", ipa.resolve())
print("Bytes:", ipa.stat().st_size)
print("SHA-256:", digest)
print("Packaged bridge matches the compiled bridge and its metadata.")
PY
~~~

Return the IPA's full path, bytes, SHA-256, compile status, package status, and the log paths to the user. The output is unsigned. Sign it through the user's existing iLoader setup for installation. Native Mac compilation and iPhone testing become verified only after their respective steps succeed on those devices.

The existing Windows-built reference IPA has SHA-256 a0b65bb62e2019e4eff4a85b1cd9d6ae09335884d55fc1ac5c8f35b660bf25d1 and size 36,878,438 bytes. A Mac toolchain can produce different library and ZIP bytes, so verify the new IPA against its own freshly generated metadata. [Reference SAOMD_Revive.ipa](https://drive.google.com/file/d/1OTAhYkwmjjXn2pS-7b8wSGJehOT710m0/view)

## Context for continuing the project

The [conversation index](handoff/saomd-conversation/README.md) links nine chronological sections. It includes the feature history, user requirements, screenshots, and previous device test results.

The current source branch contains the restored client and backend work. Its last Node test run passed 507 of 509 tests. Two mission catalog assertions expect 113 entries while the catalog contains 125. The exact release archive already passed packaging verification with the supplied release bridge, reproducing all 398 embedded IPA entries. The first native Mac compile and install still need to run.

The Underworld story in 61115 is **Echoes at the Ferry**, with 11 pages and the supplied Eugeo and Eydis artwork. The app downloads runtime resources through its existing services. Building this IPA is a local client operation. Deployment and event administration use the existing backend workflows.
