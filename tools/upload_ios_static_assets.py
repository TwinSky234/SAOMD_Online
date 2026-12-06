"""One-time static-resource copy into a NEW app-support directory over USB.

Never opens native saves, credentials, databases or formation files. Existing
bundle assets and existing app data are not deleted or moved. Resumable by size;
the thin app cryptographically verifies each resource before first use.
"""
import argparse
import asyncio
import hashlib
import json
import re
from pathlib import Path, PurePosixPath
import time
import zipfile

PIN = 'c901e381b815b93f37b60a19f26a8ef5798c23bcd5676a33b3679d8571b8b4ea'
ROOT = '/Library/Application Support/SAOMDResources/ios-v8-en-1'
PREFIX = 'Payload/QAGL.app/'
BUNDLE_PATTERN = r'org\.saomd\.revival\.private\.startup3(?:\.[A-Z0-9]{10})?'


def read_manifest(path):
    raw = Path(path).read_bytes()
    if hashlib.sha256(raw).hexdigest() != PIN:
        raise ValueError('Resource manifest does not match the compiled resource version')
    m = json.loads(raw)
    for row in m['files']:
        p = PurePosixPath(row['path'])
        if p.is_absolute() or '..' in p.parts or not row['path'].startswith('en/') or '\\' in row['path']:
            raise ValueError('Unsafe static resource path')
    return m


async def transfer(ipa, manifest, report_path, *, serial, model, bundle, build):
    from pymobiledevice3.lockdown import create_using_usbmux
    from pymobiledevice3.services.house_arrest import HouseArrestService
    from pymobiledevice3.exceptions import AfcFileNotFoundError
    from pymobiledevice3.services.installation_proxy import InstallationProxyService
    if not serial or not model or not re.fullmatch(BUNDLE_PATTERN, bundle) or not build.isdigit():
        raise ValueError('An exact verified device, app and build are required')
    m = read_manifest(manifest)
    c = await create_using_usbmux(serial=serial, autopair=False, connection_type='USB', usbmux_address='127.0.0.1:27015')
    if c.all_values.get('ProductType') != model:
        await c.close()
        raise ValueError('The connected device does not match the verified target model')
    services = []
    try:
        async with InstallationProxyService(c) as installation:
            installed = await installation.get_apps(application_type='User', bundle_identifiers=[bundle])
            if str(installed.get(bundle, {}).get('CFBundleVersion')) != build:
                raise ValueError('The target app or installed build changed')
        for _ in range(3):
            services.append(await HouseArrestService.create(c, bundle))
        a = services[0]
        info = await a.get_device_info()
        required = m['total_bytes'] + 256 * 1024 * 1024
        free = int(info['FSFreeBytes'])
        if free < required:
            raise ValueError(f'Not enough free device storage: {free:,} bytes available; {required:,} bytes required. No resource files were written.')
        for path in ['/Library/Application Support/SAOMDResources', ROOT]:
            try:
                s = await a.stat(path)
                if s['st_ifmt'] != 'S_IFDIR':
                    raise ValueError('Resource destination is not a normal directory')
            except AfcFileNotFoundError:
                await a.makedirs(path)
        dirs = sorted({str(PurePosixPath(r['path']).parent) for r in m['files']})
        for n, d in enumerate(dirs):
            path = ROOT + '/' + d
            try:
                s = await a.stat(path)
                if s['st_ifmt'] != 'S_IFDIR':
                    raise ValueError('Resource subdirectory is not a normal directory')
            except AfcFileNotFoundError:
                await a.makedirs(path)
            if n % 500 == 0:
                print('Preparing static resource directories:', n, '/', len(dirs), flush=True)
        queue = asyncio.Queue()
        for row in m['files']:
            queue.put_nowait(row)
        count = copied = samples = 0
        last = time.monotonic()

        async def worker(service):
            nonlocal count, copied, samples, last
            with zipfile.ZipFile(ipa) as source:
                while not queue.empty():
                    row = queue.get_nowait()
                    dest = ROOT + '/' + row['path']
                    exists = False
                    try:
                        s = await service.stat(dest)
                        if s['st_ifmt'] != 'S_IFREG':
                            raise ValueError('Static resource destination is not a regular file')
                        exists = s['st_size'] == row['bytes']
                        if not exists:
                            raise ValueError('Existing resource has an unexpected size; refusing to overwrite it')
                    except AfcFileNotFoundError:
                        pass
                    if not exists:
                        data = source.read(PREFIX + row['path'])
                        if len(data) != row['bytes'] or hashlib.sha256(data).hexdigest() != row['sha256']:
                            raise ValueError('Original static resource verification failed')
                        partial = dest + '.saomd-part'
                        try:
                            previous = await service.stat(partial)
                            if previous['st_ifmt'] != 'S_IFREG':
                                raise ValueError('Partial resource is not a regular file')
                        except AfcFileNotFoundError:
                            pass
                        await service.set_file_contents(partial, data)
                        if (await service.stat(partial))['st_size'] != row['bytes']:
                            raise ValueError('Incomplete static resource write')
                        await service.rename(partial, dest)
                        copied += len(data)
                    if int(row['sha256'][:8], 16) % 1000 == 0:
                        observed = await service.get_file_contents(dest)
                        if hashlib.sha256(observed).hexdigest() != row['sha256']:
                            raise ValueError('Static resource readback sample failed')
                        samples += 1
                    count += 1
                    if count % 1000 == 0 or time.monotonic() - last >= 20:
                        print('Static resources ready:', count, '/', len(m['files']), '; copied MB:', copied // 1000000, flush=True)
                        last = time.monotonic()
        tasks = [asyncio.create_task(worker(s)) for s in services]
        try:
            await asyncio.gather(*tasks)
        except BaseException:
            for t in tasks:
                t.cancel()
            await asyncio.gather(*tasks, return_exceptions=True)
            raise
        if count != len(m['files']):
            raise ValueError('Incomplete resource inventory')
        receipt = dict(manifest_sha256=PIN, files=count, bytes=m['total_bytes'])
        encoded = json.dumps(receipt, sort_keys=True).encode()
        await a.set_file_contents(ROOT + '/complete.json', encoded)
        if await a.get_file_contents(ROOT + '/complete.json') != encoded:
            raise ValueError('Resource completion receipt readback failed')
        report = dict(receipt, scope='one-time-static-resource-copy', bundle=bundle, model=model, build=build,
                      copied_bytes=copied, readback_samples=samples, complete=True,
                      content_hash_checked_on_use=True, account_or_formation_changed=False)
        Path(report_path).write_text(json.dumps(report, indent=2) + '\n')
        print(json.dumps(report, indent=2), flush=True)
    finally:
        for s in services:
            await s.close()
        await c.close()


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--ipa', required=True, type=Path)
    p.add_argument('--manifest', required=True, type=Path)
    p.add_argument('--report', required=True, type=Path)
    p.add_argument('--serial', required=True)
    p.add_argument('--model', required=True)
    p.add_argument('--bundle', required=True)
    p.add_argument('--build', required=True)
    a = p.parse_args()
    asyncio.run(transfer(a.ipa, a.manifest, a.report, serial=a.serial, model=a.model, bundle=a.bundle, build=a.build))
