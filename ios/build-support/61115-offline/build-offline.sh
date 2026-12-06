#!/bin/bash
set -euo pipefail

bundle=$(cd "$(dirname "$0")" && pwd)

verify_bundle() {
  (cd "$bundle" && shasum -a 256 -c SHA256SUMS)
}

if [[ ${1:-} == --verify-only && $# -eq 1 ]]; then
  verify_bundle
  exit 0
fi

if [[ $# -ne 1 ]]; then
  printf 'Usage: bash %s /path/to/SAOMD_Revive-61115\n' "$0" >&2
  printf 'Verify bundle only with --verify-only.\n' >&2
  exit 2
fi

verify_bundle
if [[ $(uname -s) != Darwin ]]; then
  printf 'Compiling the bridge requires macOS with the Xcode iPhoneOS SDK.\n' >&2
  exit 1
fi
xcrun --sdk iphoneos --show-sdk-path > /dev/null

handoff=$(cd "$1" && pwd)
source="$handoff/reference/61115-compiler"
worktree=work/SAOMD_iOS-equipment-selling
release=outputs/ios-release-61115
(
  cd "$handoff"
  shasum -a 256 -c --quiet "$bundle/HANDOFF-PINS.sha256"
)

python=${SAOMD_PYTHON:-python3}
"$python" -I - <<'PY'
import platform
import sys

if (sys.implementation.name != "cpython"
    or not (3, 11) <= sys.version_info[:2] <= (3, 14)
    or getattr(sys, "abiflags", "") != ""
    or platform.machine() not in {"arm64", "x86_64"}):
    sys.exit("Use standard Mac CPython 3.11–3.14 for arm64 or x86_64. Set SAOMD_PYTHON to its path if needed.")
PY

scratch=$(mktemp -d "${TMPDIR:-/tmp}/saomd-61115-offline.XXXXXXXX")
printf 'Build directory: %s\n' "$scratch"
mkdir -p "$scratch/compiler" "$scratch/outputs" "$scratch/$worktree/ios/data"
ditto "$source/ios" "$scratch/compiler/ios"
ditto "$handoff/$worktree/tools" "$scratch/$worktree/tools"
ditto "$handoff/$worktree/ios/data/underworld" "$scratch/$worktree/ios/data/underworld"
for input in ios-release-61113 ios-release-61114 ios-release-61115; do
  ditto "$handoff/outputs/$input" "$scratch/outputs/$input"
done
cp "$bundle/build-bridge-offline.sh" "$scratch/compiler/ios/build-bridge-offline.sh"

"$python" -I -m venv "$scratch/.venv"
venv_python="$scratch/.venv/bin/python3"
PIP_CONFIG_FILE=/dev/null "$venv_python" -I -m pip --isolated --disable-pip-version-check install \
  --no-index --find-links "$bundle/wheelhouse" --no-cache-dir --only-binary=:all: \
  --require-hashes -r "$bundle/requirements-macos.txt"
"$venv_python" -I -m pip --disable-pip-version-check check

SAOMD_FRIDA_ARCHIVE="$bundle/frida/frida-gum-devkit-17.24.3-ios-arm64.tar.xz" \
  PATH="$scratch/.venv/bin:$PATH" \
  bash "$scratch/compiler/ios/build-bridge-offline.sh" --device-only

cp "$scratch/compiler/artifacts/ios-bridge/SaomdBridge.dylib" \
   "$scratch/compiler/artifacts/ios-bridge/SaomdBridge.json" "$scratch/$release/bridge-release/"
"$venv_python" -I "$scratch/$release/package.py"
printf 'Verified unsigned IPA: %s\n' "$scratch/$release/SAOMD_Revive.ipa"
