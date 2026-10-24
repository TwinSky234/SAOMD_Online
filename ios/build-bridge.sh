#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p artifacts/ios-bridge vendor/ios-gum
curl --fail --location --silent --show-error \
  https://github.com/frida/frida/releases/download/17.24.3/frida-gum-devkit-17.24.3-ios-arm64.tar.xz \
  -o vendor/ios-gum/devkit.tar.xz
echo '5d1b4c9aad03a059e6154bbc773a612e5baff3f868e9263be6dd2af1b6761115  vendor/ios-gum/devkit.tar.xz' | shasum -a 256 -c -
tar -xJf vendor/ios-gum/devkit.tar.xz -C vendor/ios-gum
sdk="$(xcrun --sdk iphoneos --show-sdk-path)"
xcrun clang -arch arm64 -isysroot "$sdk" -miphoneos-version-min=15.0 \
  -dynamiclib -fobjc-arc -fblocks -O2 -DGUM_STATIC \
  -Ivendor/ios-gum ios/bridge.m vendor/ios-gum/libfrida-gum.a \
  -framework Foundation -lresolv -ldl -lm -liconv -lpthread \
  -Wl,-install_name,@executable_path/Frameworks/SaomdBridge.dylib \
  -o artifacts/ios-bridge/SaomdBridge.dylib
codesign --remove-signature artifacts/ios-bridge/SaomdBridge.dylib
otool -L artifacts/ios-bridge/SaomdBridge.dylib > artifacts/ios-bridge/dependencies.txt
python3 - <<'PY'
import hashlib,json,pathlib,struct
p=pathlib.Path('artifacts/ios-bridge/SaomdBridge.dylib'); data=p.read_bytes()
assert struct.unpack_from('<II',data)==(0xfeedfacf,0x100000c)
report={'mode':'diagnostic-only','frida_version':'17.24.3','sha256':hashlib.sha256(data).hexdigest(),'bytes':len(data),'hook_offsets':['0x32a320','0x140858'],'on_device_verified':False,'online_features_enabled':False,'network_access':False,'save_writes':False}
p.with_suffix('.json').write_text(json.dumps(report,indent=2)+'\n')
PY
