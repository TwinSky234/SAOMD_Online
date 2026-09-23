"""Collect read-only SAOMD/Android ABI details through BlueStacks ADB."""
import argparse
import json
import os
import re
import shutil
import subprocess
from pathlib import Path

PACKAGE = 'com.bandainamcoent.saomdeu'
PROPERTIES = ['ro.build.version.release', 'ro.build.version.sdk', 'ro.product.cpu.abi',
              'ro.product.cpu.abilist', 'ro.product.cpu.abilist32', 'ro.product.cpu.abilist64',
              'ro.dalvik.vm.native.bridge']


def installed_details(dump):
    patterns = {
        'version_code': r'\bversionCode=(\d+)',
        'version_name': r'\bversionName=([^\s]+)',
        'primary_cpu_abi': r'\bprimaryCpuAbi=([^\s]+)',
        'secondary_cpu_abi': r'\bsecondaryCpuAbi=([^\s]+)',
        'native_library_dir': r'\blegacyNativeLibraryDir=([^\s]+)',
        'splits': r'\bsplits=\[([^\]]*)\]',
    }
    return {key: (match.group(1) if (match := re.search(pattern, dump)) else None)
            for key, pattern in patterns.items()}


def choose_device(devices, requested=None):
    available = [line.split()[0] for line in devices.splitlines()
                 if len(line.split()) >= 2 and line.split()[1] == 'device']
    if requested:
        if requested not in available:
            raise ValueError('Requested emulator is not connected/authorized in ADB.')
        return requested
    if len(available) != 1:
        raise ValueError('Expected one connected emulator; use --serial to select the intended instance.')
    return available[0]


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--adb', help='Path to HD-Adb.exe or adb')
    p.add_argument('--serial', help='Select one already-connected ADB device')
    p.add_argument('--connect', help='Optional local endpoint shown by BlueStacks, e.g. 127.0.0.1:5555')
    p.add_argument('--output', type=Path, default=Path('bluestacks-saomd-info.json'))
    a = p.parse_args()
    if a.output.exists():
        p.error('Output exists; choose a different --output filename.')
    if a.connect and not re.fullmatch(r'127\.0\.0\.1:([1-9][0-9]{0,4})', a.connect):
        p.error('--connect must be the loopback address shown by BlueStacks.')
    if a.connect and int(a.connect.rsplit(':', 1)[1]) > 65535:
        p.error('Invalid local port.')
    candidates = [a.adb] if a.adb else [str(Path(os.environ.get('ProgramFiles', r'C:\Program Files')) / 'BlueStacks_nxt' / 'HD-Adb.exe'), shutil.which('adb')]
    executable = next((x for x in candidates if x and Path(x).is_file()), None)
    if not executable:
        p.error('ADB not found. Pass --adb with the path to BlueStacks HD-Adb.exe.')
    def run(*args):
        result = subprocess.run([executable, *args], capture_output=True, text=True, timeout=20, check=False)
        if result.returncode:
            raise RuntimeError('ADB command failed: ' + ' '.join(args[:3]))
        return result.stdout.strip()
    try:
        if a.connect:
            run('connect', a.connect)
        serial = choose_device(run('devices'), a.serial or a.connect)
        def shell(*args):
            return run('-s', serial, 'shell', *args)
        paths = shell('pm', 'path', PACKAGE).splitlines()
        if not any(x.startswith('package:') for x in paths):
            raise ValueError('SAOMD is not installed under the expected package ID in this instance.')
        report = {
            'format': 'saomd-bluestacks-info-v1', 'package': PACKAGE,
            'android': {name: shell('getprop', name) for name in PROPERTIES},
            'installed': installed_details(shell('dumpsys', 'package', PACKAGE)),
            'installed_apk_names': [x.rsplit('/', 1)[-1] for x in paths if x.startswith('package:')],
            'scope': 'Read-only metadata. No app install, root, clear, uninstall or save-data access.',
        }
        with a.output.open('x', encoding='utf-8') as output:
            json.dump(report, output, indent=2); output.write('\n')
        print(f'Saved {a.output}. Send this small JSON file back for client integration.')
    except (ValueError, RuntimeError, subprocess.TimeoutExpired) as error:
        p.exit(1, str(error) + '\n')


if __name__ == '__main__':
    main()
