"""Install a prepared diagnostic bundle only when SAOMD is absent on the target.

No uninstall, replacement (-r), data reset, or downgrade is performed.
"""
import argparse
import json
import os
import subprocess
from pathlib import Path
from .build_bridge_probe import digest

PACKAGE = 'com.bandainamcoent.saomdeu'


def install(bundle, serial, adb):
    bundle = Path(bundle)
    report = json.loads((bundle / 'test-bundle.json').read_text())
    if report.get('scope') != 'signed-diagnostic-split-set' or report.get('scout_enabled') is not False:
        raise ValueError('Expected the diagnostic split-set manifest')
    files = report.get('files')
    if type(files) is not dict or len(files) < 5:
        raise ValueError('Incomplete split set')
    paths = []
    for name, expected in files.items():
        if '/' in name or '\\' in name or not name.endswith('.apk') or Path(name).name != name:
            raise ValueError('Invalid APK filename')
        path = bundle / 'signed' / name
        if digest(path) != expected:
            raise ValueError('APK fingerprint mismatch')
        paths.append(str(path.resolve()))
    def run(*args):
        return subprocess.run([str(adb), '-s', serial, *args], check=True, capture_output=True, text=True)
    run('get-state')
    installed = run('shell', 'pm', 'list', 'packages', PACKAGE).stdout.strip()
    if installed:
        raise ValueError('SAOMD is already installed or package status is unexpected. Use a fresh test instance. Nothing was changed.')
    result = run('install-multiple', *paths)
    if 'Success' not in result.stdout.splitlines():
        raise RuntimeError('Installation did not report Success: ' + result.stdout + result.stderr)
    print('Diagnostic client installed. Use Connect-BridgeProbe.ps1 to capture native access; scout is not enabled.')


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--bundle', type=Path, required=True)
    p.add_argument('--serial', required=True, help='ADB serial of an empty test instance; no default')
    p.add_argument('--adb', default=str(Path(os.environ.get('ProgramFiles', 'C:/Program Files')) / 'BlueStacks_nxt/HD-Adb.exe'))
    install(**vars(p.parse_args()))
