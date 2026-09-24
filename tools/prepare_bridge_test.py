"""Prepare a signed diagnostic split set from the user's local build-555 APKs.

Never installs, uninstalls, or modifies input APKs. Requires Python 3.11+ and Java.
The result still has empty offline scout handlers; this tests native access only.
"""
import argparse
import json
import lzma
import shutil
import subprocess
import urllib.request
from pathlib import Path
from .build_bridge_probe import build, digest, BASE_SHA256, APK_SHA256, APKTOOL_SHA256, GADGET_SHA256

SIGNER_SHA256 = 'e1299fd6fcf4da527dd53735b56127e8ea922a321128123b9c32d619bba1d835'
PACKS = {
    'de8eab4cd6887b7601ac1bd0dab20dd72be94e2c1e2f828397e8be787892c9ee',
    '350c2757c6ca3f790023a74ef6d17f50a56a700c29e2b40744585f592a412104',
    'b84ef6c10201fba2a560ece6d0df5711ed708ae5ef3532142608f4f9585e3157',
}


def download(url, target, expected):
    with urllib.request.urlopen(url, timeout=120) as response, target.open('xb') as output:
        shutil.copyfileobj(response, output)
    if digest(target) != expected:
        target.unlink()
        raise ValueError('Downloaded tool fingerprint mismatch')


def prepare(apks, output):
    apks, output = Path(apks).resolve(), Path(output).resolve()
    if output.exists():
        raise ValueError('Choose a new output directory')
    sources = sorted(apks.glob('*.apk'))
    print('Checking original APK fingerprints, including all three asset packs...', flush=True)
    indexed = {}
    for p in sources:
        h = digest(p)
        if h in indexed:
            raise ValueError('Duplicate input APK; keep one copy of each split')
        indexed[h] = p
    if not ({BASE_SHA256, APK_SHA256} | PACKS) <= indexed.keys():
        raise ValueError('Folder must include the supplied base, ARM64 split, and all three complete asset-pack APKs')
    # Copies plus signed output require roughly twice the complete input set.
    output.parent.mkdir(parents=True, exist_ok=True)
    if shutil.disk_usage(output.parent).free < 2 * sum(p.stat().st_size for p in sources) + 1024**3:
        raise ValueError('Insufficient free space for copied and signed APKs')
    subprocess.run(['java', '-version'], check=True)
    output.mkdir()
    deps = output / 'dependencies'; deps.mkdir()
    download('https://github.com/iBotPeaches/Apktool/releases/download/v3.0.3/apktool_3.0.3.jar',
             deps / 'apktool.jar', APKTOOL_SHA256)
    download('https://github.com/frida/frida/releases/download/17.18.0/frida-gadget-17.18.0-android-arm64.so.xz',
             deps / 'gadget.so.xz', 'c176650121a70b4345ce3d47c422df295fc8d931fb14f75887dddc0230c79e81')
    (deps / 'gadget.so').write_bytes(lzma.decompress((deps / 'gadget.so.xz').read_bytes()))
    if digest(deps / 'gadget.so') != GADGET_SHA256:
        raise ValueError('Decompressed Gadget fingerprint mismatch')
    download('https://github.com/patrickfav/uber-apk-signer/releases/download/v1.3.0/uber-apk-signer-1.3.0.jar',
             deps / 'signer.jar', SIGNER_SHA256)
    build(indexed[BASE_SHA256], indexed[APK_SHA256], deps / 'apktool.jar',
          deps / 'gadget.so', output / 'bridge')
    stage = output / 'staged'; stage.mkdir()
    for number, p in enumerate(sources):
        replacement = {indexed[BASE_SHA256]: output / 'bridge/base-bridge-unsigned.apk',
                       indexed[APK_SHA256]: output / 'bridge/arm64-bridge-unsigned.apk'}.get(p, p)
        shutil.copyfile(replacement, stage / f'split-{number:02d}.apk')
    subprocess.run(['java', '-jar', str(deps / 'signer.jar'), '--apks', str(stage),
                    '--out', str(output / 'signed'), '--allowResign'], check=True)
    signed = sorted((output / 'signed').glob('*.apk'))
    if len(signed) != len(sources):
        raise ValueError('Signed split set is incomplete')
    report = {'scope': 'signed-diagnostic-split-set', 'scout_enabled': False,
              'device_verified': False, 'frida_version': '17.18.0',
              'files': {p.name: digest(p) for p in signed}}
    (output / 'test-bundle.json').write_text(json.dumps(report, indent=2) + '\n')
    print('Diagnostic split set prepared. Install only in an empty test instance; scout is not enabled.', flush=True)


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--apks', required=True, type=Path)
    p.add_argument('--output', required=True, type=Path)
    prepare(**vars(p.parse_args()))
