#!/bin/bash
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
python=${SAOMD_PYTHON:-python3}

if [[ $(uname -s) != Darwin ]]; then
  printf 'This build requires macOS and the Xcode iPhoneOS SDK.\n' >&2
  exit 1
fi
xcrun --sdk iphoneos --show-sdk-path
"$python" -I - <<'PY'
import platform
import sys

if (
    sys.implementation.name != "cpython"
    or not (3, 11) <= sys.version_info[:2] <= (3, 14)
    or getattr(sys, "abiflags", "")
    or platform.machine() not in {"arm64", "x86_64"}
):
    sys.exit("Select standard CPython 3.11–3.14 with SAOMD_PYTHON.")
PY
"$python" -I "$root/tools/verify_ios_61115_inputs.py"

mkdir -p "$root/artifacts"
build=$(mktemp -d "$root/artifacts/ios-61115-macos.XXXXXXXX")
printf 'Build directory: %s\n' "$build"
cp -R "$root/ios/release-reference/61115/ios" "$build/ios"

"$python" -I -m venv "$build/.venv"
venv_python="$build/.venv/bin/python3"
"$venv_python" -I -m pip --disable-pip-version-check install \
  --only-binary=:all: lief==0.17.0 capstone==5.0.9 unicorn==2.1.4
"$venv_python" -I -m pip check

PATH="$build/.venv/bin:$PATH" \
  bash "$build/ios/build-bridge.macos.sh" --device-only \
  2>&1 | tee "$build/compile.log"

"$venv_python" -I "$root/tools/package_ios_61115.py" \
  --bridge-dir "$build/artifacts/ios-bridge" \
  --output-dir "$build/package" \
  2>&1 | tee "$build/package.log"
printf 'Verified unsigned IPA: %s\n' "$build/package/SAOMD_Revive.ipa"
