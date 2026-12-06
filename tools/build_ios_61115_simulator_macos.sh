#!/bin/bash
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
python=${SAOMD_PYTHON:-python3}

if [[ $(uname -s) != Darwin || $(uname -m) != arm64 ]]; then
  printf 'This experiment requires native Apple silicon macOS and full Xcode.\n' >&2
  exit 1
fi
printf 'Experimental SAOMD_Revive 61115 Simulator preparation.\n'
printf 'A successful preparation does not verify launch or full gameplay.\n'
xcodebuild -version
xcrun --find vtool
sdk_path=$(xcrun --sdk iphonesimulator --show-sdk-path)
sdk_version=$(xcrun --sdk iphonesimulator --show-sdk-version)
printf 'Simulator SDK: %s (%s)\n' "$sdk_version" "$sdk_path"
"$python" -I - "$sdk_version" <<'PY'
import platform
import re
import sys

if (
    sys.implementation.name != "cpython"
    or not (3, 11) <= sys.version_info[:2] <= (3, 14)
    or getattr(sys, "abiflags", "")
    or platform.machine() != "arm64"
):
    sys.exit("Select native ARM64 standard CPython 3.11–3.14 with SAOMD_PYTHON.")
if not re.fullmatch(r"\d+\.\d+(?:\.\d+)?", sys.argv[1]):
    sys.exit("Xcode returned an unexpected Simulator SDK version.")
PY
if [[ ! -f "$root/tools/ios_61115_simulator_app.py" ]]; then
  printf 'The Simulator preparation helper is missing from this checkout.\n' >&2
  exit 1
fi
"$python" -I "$root/tools/verify_ios_61115_inputs.py"

mkdir -p "$root/artifacts"
build=$(mktemp -d "$root/artifacts/simulator-61115.XXXXXXXX")
printf 'Experiment directory: %s\n' "$build"
cp -R "$root/ios/release-reference/61115/ios" "$build/ios"

# Derive a Simulator compiler only inside the fresh experiment directory.
# Exact counts make a changed upstream release snapshot fail explicitly.
"$python" -I - "$build/ios/build-bridge.macos.sh" <<'PY' \
  | tee "$build/compiler-derivation.log"
from pathlib import Path
import hashlib
import sys

path = Path(sys.argv[1])
original = path.read_bytes()
source = original.decode("utf-8")
replacements = (
    (
        "https://github.com/frida/frida/releases/download/17.24.3/frida-gum-devkit-17.24.3-ios-arm64.tar.xz",
        "https://github.com/frida/frida/releases/download/17.24.3/frida-gum-devkit-17.24.3-ios-arm64-simulator.tar.xz",
        1,
    ),
    (
        "5d1b4c9aad03a059e6154bbc773a612e5baff3f868e9263be6dd2af1b6761115",
        "cd09cd38534f016f2672865d24f55d500329267b2ca9efd2e7db402f6108f750",
        1,
    ),
    ("xcrun --sdk iphoneos --show-sdk-path", "xcrun --sdk iphonesimulator --show-sdk-path", 1),
    ("-miphoneos-version-min=15.0", "-target arm64-apple-ios15.0-simulator", 15),
)
for before, after, expected in replacements:
    count = source.count(before)
    if count != expected:
        sys.exit(f"Compiler derivation refused: expected {expected} copies of {before!r}, found {count}.")
    source = source.replace(before, after)
    print(f"Replaced {count}: {before}")
if "iphoneos" in source or "-miphoneos-version-min" in source:
    sys.exit("Compiler derivation left an unexpected iPhone device target.")
derived = source.encode("utf-8")
path.write_bytes(derived)
print("Original compiler SHA-256:", hashlib.sha256(original).hexdigest())
print("Derived Simulator compiler SHA-256:", hashlib.sha256(derived).hexdigest())
PY

"$python" -I -m venv "$build/.venv"
venv_python="$build/.venv/bin/python3"
"$venv_python" -I -m pip --disable-pip-version-check install \
  --only-binary=:all: lief==0.17.0 capstone==5.0.9 unicorn==2.1.4 \
  2>&1 | tee "$build/dependencies.log"
"$venv_python" -I -m pip check

# --device-only is the existing compiler's switch to skip its macOS host tests.
# The derived compiler above targets Simulator for every ARM64 compile/link.
PATH="$build/.venv/bin:$PATH" \
  bash "$build/ios/build-bridge.macos.sh" --device-only \
  2>&1 | tee "$build/compile.log"

printf 'Creating an intermediate IPA for structural checks only.\n'
printf 'Use the final Simulator .app below for the manual experiment.\n'
"$venv_python" -I "$root/tools/package_ios_61115.py" \
  --bridge-dir "$build/artifacts/ios-bridge" \
  --output-dir "$build/intermediate-package" \
  2>&1 | tee "$build/package.log"
"$venv_python" -I "$root/tools/ios_61115_simulator_app.py" prepare \
  --ipa "$build/intermediate-package/SAOMD_Revive.ipa" \
  --output-dir "$build/app" \
  2>&1 | tee "$build/prepare.log"
manifest="$build/app/app-manifest.json"

# Write NUL-delimited paths before starting a shell loop. A manifest parsing
# failure therefore stops preparation instead of silently producing no paths.
"$venv_python" -I - "$manifest" "$build" <<'PY'
import json
import os
from pathlib import Path
import plistlib
import sys

manifest = json.loads(Path(sys.argv[1]).read_text())
build = Path(sys.argv[2]).resolve(strict=True)
app = Path(manifest["app_path"])
executable = Path(manifest["executable_path"])
if not app.is_absolute() or not executable.is_absolute():
    sys.exit("Preparation manifest must contain absolute app and executable paths.")
app = app.resolve(strict=True)
executable = executable.resolve(strict=True)
app.relative_to(build / "app")
executable.relative_to(app)
if manifest["minimum_os_version"] != "15.0":
    sys.exit("Unexpected experiment minimum OS version.")
images = []
for image in manifest["native_images"]:
    relative = Path(image["path"])
    if relative.is_absolute() or ".." in relative.parts:
        sys.exit("Native image path escaped the copied app.")
    path = (app / relative).resolve(strict=True)
    path.relative_to(app)
    if not path.is_file() or type(image["needs_conversion"]) is not bool:
        sys.exit("Invalid native image entry in preparation manifest.")
    images.append((path, image["needs_conversion"]))
if not images or len({path for path, _ in images}) != len(images):
    sys.exit("Missing or duplicate native images in preparation manifest.")
images.sort(key=lambda entry: (-len(entry[0].parts), str(entry[0])))
def write_paths(name, values):
    (build / name).write_bytes(b"".join(os.fsencode(value) + b"\0" for value in values))
write_paths("app-path.bin", [app])
write_paths("executable-path.bin", [executable])
write_paths("native-paths.bin", [path for path, _ in images])
write_paths("conversion-paths.bin", [path for path, needed in images if needed])
with (app / "Info.plist").open("rb") as stream:
    bundle_id = plistlib.load(stream)["CFBundleIdentifier"]
if not isinstance(bundle_id, str) or not bundle_id or "\0" in bundle_id:
    sys.exit("Invalid app bundle identifier.")
write_paths("bundle-id.bin", [bundle_id])
PY

while IFS= read -r -d '' native; do
  converted=$(mktemp "$build/native-conversion.XXXXXXXX")
  xcrun vtool -arch arm64 -set-build-version 7 15.0 "$sdk_version" \
    -replace -output "$converted" "$native"
  "$venv_python" -I - "$native" "$converted" <<'PY'
import os
import stat
import sys

os.chmod(sys.argv[2], stat.S_IMODE(os.stat(sys.argv[1]).st_mode))
os.replace(sys.argv[2], sys.argv[1])
PY
  xcrun vtool -arch arm64 -show-build "$native"
done < "$build/conversion-paths.bin" 2>&1 | tee "$build/conversion.log"

IFS= read -r -d '' app_path < "$build/app-path.bin"
IFS= read -r -d '' executable_path < "$build/executable-path.bin"
IFS= read -r -d '' bundle_id < "$build/bundle-id.bin"
{
  while IFS= read -r -d '' native; do
    /usr/bin/codesign --force --sign - "$native"
  done < "$build/native-paths.bin"
  /usr/bin/codesign --force --sign - "$app_path"
  /usr/bin/codesign --verify --deep --strict "$app_path"
} 2>&1 | tee "$build/signing.log"
"$venv_python" -I "$root/tools/ios_61115_simulator_app.py" verify \
  --manifest "$manifest" \
  2>&1 | tee "$build/verification.log"

printf '\nStructurally verified experimental Simulator app: %s\n' "$app_path"
printf 'Executable: %s\nManifest: %s\nLogs: %s\n' "$executable_path" "$manifest" "$build"
printf 'Launch and full gameplay remain unverified. No Simulator was installed or launched.\n'
printf '\nChoose and boot a Simulator using Xcode, then set SIMULATOR_UDID to its identifier.\n'
printf 'List available devices:\n  xcrun simctl list devices available\n'
printf 'Manual install:\n  xcrun simctl install "$SIMULATOR_UDID" %q\n' "$app_path"
printf 'Manual launch with console output:\n  xcrun simctl launch --console "$SIMULATOR_UDID" %q\n' "$bundle_id"
