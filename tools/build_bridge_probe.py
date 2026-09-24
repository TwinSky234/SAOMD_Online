"""Build UNSIGNED, diagnostic-only base/ARM64 split copies for build 555.

No installation, signing, original file modification, or scout/backend write.
Requires the pinned official Apktool JAR and decompressed Frida Gadget below.
"""
import argparse
import hashlib
import json
import re
import secrets
import shutil
import subprocess
import tempfile
import zipfile
from pathlib import Path
APK_SHA256 = '3bca0af7d4ef762ca7059a4acabd41add75501cf466a3e7ce3c1d8a68ec633e8'

BASE_SHA256 = 'e90c6c402fa118aade0c9979044169562a3786704c0735da469558e4a6bf02ab'
APKTOOL_SHA256 = 'dbf930b076c6b9be08d57c449cacefc3bdd6b71ebd59b3066fc0e1f5b14f9423'
GADGET_SHA256 = 'c87c53efc10a9b6f2f4259b7b962d403cac729d6ee6f6a83f679489f92671a3a'
LIBRARY = 'lib/arm64-v8a/libcocos2dcpp.so'
CALL = '    invoke-static {}, Lorg/cocos2dx/lib/SaomdBridgeProbe;->load()V'
LOADER = '''.class public final Lorg/cocos2dx/lib/SaomdBridgeProbe;
.super Ljava/lang/Object;

.method public static load()V
    .locals 2
    :try_start
    const-string v0, "saomd_gadget"
    invoke-static {v0}, Ljava/lang/System;->loadLibrary(Ljava/lang/String;)V
    :try_end
    .catch Ljava/lang/Throwable; {:try_start .. :try_end} :failed
    return-void
    :failed
    move-exception v0
    const-string v0, "SAOMD_BRIDGE"
    const-string v1, "Diagnostic Gadget failed to load; offline client continues"
    invoke-static {v0, v1}, Landroid/util/Log;->e(Ljava/lang/String;Ljava/lang/String;)I
    return-void
.end method
'''


def digest(path):
    with open(path, 'rb') as f:
        return hashlib.file_digest(f, 'sha256').hexdigest()


def patch_loader(source):
    if 'SaomdBridgeProbe' in source:
        raise ValueError('Loader already patched')
    matches = list(re.finditer(r'(?ms)^\.method[^\n]* onLoadNativeLibraries\(\)V\s*\n.*?^\.end method', source))
    if len(matches) != 1:
        raise ValueError('Expected exactly one native-library loader')
    method = matches[0]
    body = method.group()
    calls = list(re.finditer(r'(?m)^\s*invoke-static \{v0\}, Ljava/lang/System;->loadLibrary\(Ljava/lang/String;\)V[^\S\n]*$', body))
    if len(calls) != 1:
        raise ValueError('Unexpected native-library load instruction')
    at = method.start() + calls[0].end()
    return source[:at] + '\n' + CALL + source[at:]


def add_gadget(source, target, gadget, token):
    config = {'interaction': {'type': 'listen', 'address': '127.0.0.1',
              'port': 27042, 'on_port_conflict': 'fail', 'on_load': 'wait', 'token': token}}
    with zipfile.ZipFile(source) as src, zipfile.ZipFile(target, 'x') as dst:
        names = src.namelist()
        if len(names) != len(set(names)) or any('saomd_gadget' in n for n in names):
            raise ValueError('Duplicate ZIP names or an existing Gadget')
        for item in src.infolist():
            if item.filename.upper().startswith('META-INF/'):
                continue  # Original APK signatures are invalid for this copy.
            dst.writestr(item, src.read(item.filename))
        dst.write(gadget, 'lib/arm64-v8a/libsaomd_gadget.so', compress_type=zipfile.ZIP_DEFLATED)
        dst.writestr('lib/arm64-v8a/libsaomd_gadget.config.so', json.dumps(config))
    with zipfile.ZipFile(source) as src, zipfile.ZipFile(target) as dst:
        if src.read(LIBRARY) != dst.read(LIBRARY):
            raise ValueError('Original game native library changed')
        if dst.testzip() is not None:
            raise ValueError('Invalid output ZIP')


def build(base, arm64, apktool, gadget, output):
    for path, expected in [(base, BASE_SHA256), (arm64, APK_SHA256),
                           (apktool, APKTOOL_SHA256), (gadget, GADGET_SHA256)]:
        if digest(path) != expected:
            raise ValueError(f'Input fingerprint mismatch: {Path(path).name}')
    output = Path(output).resolve()
    if output.exists():
        raise ValueError('Output must be a new directory')
    token = secrets.token_urlsafe(32)
    with tempfile.TemporaryDirectory() as temporary:
        work = Path(temporary)
        decoded = work / 'base'
        subprocess.run(['java', '-jar', str(Path(apktool).resolve()), 'd', '--no-res',
                        str(Path(base).resolve()), '-o', str(decoded)], check=True)
        activity = decoded / 'smali/org/cocos2dx/lib/Cocos2dxActivity.smali'
        activity.write_text(patch_loader(activity.read_text()))
        (activity.parent / 'SaomdBridgeProbe.smali').write_text(LOADER)
        staged = work / 'result'
        staged.mkdir()
        subprocess.run(['java', '-jar', str(Path(apktool).resolve()), 'b', str(decoded),
                        '-o', str(staged / 'base-bridge-unsigned.apk')], check=True)
        add_gadget(arm64, staged / 'arm64-bridge-unsigned.apk', gadget, token)
        (staged / 'gadget-token.txt').write_text(token + '\n')
        (staged / 'gadget-token.txt').chmod(0o600)
        report = {'scope': 'unsigned-diagnostic-bridge', 'build': 555,
                  'device_verified': False, 'scout_enabled': False, 'frida_version': '17.18.0',
                  'files': {p.name: digest(p) for p in staged.glob('*.apk')}}
        (staged / 'build-report.json').write_text(json.dumps(report, indent=2) + '\n')
        output.parent.mkdir(parents=True, exist_ok=True)
        shutil.copytree(staged, output)
    return report


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    for name in ['base', 'arm64', 'apktool', 'gadget', 'output']:
        p.add_argument('--' + name, required=True, type=Path)
    args = p.parse_args()
    print(json.dumps(build(**vars(args)), indent=2))
