"""Package the thin iOS update with the original title and download assets."""
import argparse
from copy import copy
from hashlib import sha256
from ipaddress import IPv4Address, IPv4Network
import json
from pathlib import Path
import plistlib
import re
import struct
from urllib.parse import urlsplit
from zipfile import ZIP_DEFLATED, ZipFile

from prepare_ios_external_assets import APP_DISPLAY_NAME, PREFIX
from verify_ios_graft_reader import check

PRIOR_SHA = '1706a8cb02a134c048bcbed4f21ccffbe745b23cbd5fa0d0811c379e0e7cca5e'
BOOT_FOLDERS = ('en/ui/title/', 'en/images/title/', 'en/ui/download/', 'en/ui/tips/',
                'en/ui/support/', 'en/ui/policy/', 'en/ui/common_atlas_s/', 'en/data/preload_')
BOOT_FILES = {
    'en/data/define.bin', 'en/data/title.bin', 'en/data/title_mask_color.bin',
    'en/data/ui_file.bin', 'en/data/ui_text.bin', 'en/data/asset_hash.bin', 'en/data/tips_download.bin',
    'en/movie/sao_link_start.mp4', 'en/sound/sao5_36_title_01.ogg',
    'en/fonts/DFP-KaKouGothic-W5.ttf', 'en/fonts/SAOFont-Regular_v1.ttf',
    'en/fonts/SAOFont-Medium_v1.ttf', 'en/fonts/progress_bar_number.fnt', 'en/fonts/progress_bar_number.png',
    'en/ui/common/common_list_small_s.csb', 'en/ui/common/common_pager_s.csb',
    'en/ui/common/common_s.plist', 'en/ui/common/common_s.png',
    'en/ui/common/common_popup_s.csb', 'en/ui/common/common_popup_s.plist', 'en/ui/common/common_popup_s.png',
    'en/ui/common/common_popup_message_s.csb', 'en/ui/common/common_popup_small_s.csb',
    'en/ui/common/common_maintenance_s.csb',
    'en/ui/common/common_popup_webview.csb',
    'en/ui/common/common_language_setting_s.csb', 'en/ui/common/common_select_box.csb',
}
STARTUP_OVERLAY_FILES = {
    'ui/name_input/name_input_s.csb',
    'ui/name_input/name_input_s.plist',
    'ui/name_input/name_input_s.png',
    'images/lottery/image_lottery_tutorial_4005_s.png',
}
TRANSFER_PATCHES = (
    (0x69900C, 0x52800001, 0x52800021),
    (0x2FCE6C, 0xF9473100, 0xF9471900),
    (0x6FE424, 0x97F44EA6, 0x940000DD),
    (0x1650C0, 0xF9473100, 0xF9472900),
    (0x10A9A4, 0x52800201, 0x52800281),
)
# The archived Character Story titles use the actual character level. Retain
# the native owned-roster and story-condition checks on all four entry paths.
CHARACTER_STORY_PATCHES = (
    (0x62018, 0x910A4280, 0x9101C280),
    (0x1136B0, 0x910A4280, 0x9101C280),
    (0x114B1C, 0x910A4296, 0x9101C296),
    (0x115D78, 0x910A4340, 0x9101C340),
)


def patched_binary(source, target, menu_restoration=False):
    data = bytearray(source.read_bytes())
    patches = TRANSFER_PATCHES + (CHARACTER_STORY_PATCHES if menu_restoration else ())
    for offset, expected, value in patches:
        if struct.unpack_from('<I', data, offset)[0] != expected:
            raise ValueError(f'Unexpected original instruction at {offset:#x}')
        struct.pack_into('<I', data, offset, value)
    target.write_bytes(data)
    return bytes(data)


def configure(info, origin, base_sha, lan, test_number, build_number):
    url = urlsplit(origin)
    if not url.hostname or url.username or url.password or url.query or url.fragment:
        raise ValueError('Invalid asset server URL')
    if lan:
        address = IPv4Address(url.hostname)
        private = ('10.0.0.0/8', '172.16.0.0/12', '192.168.0.0/16')
        if url.scheme != 'http' or not any(address in IPv4Network(net) for net in private):
            raise ValueError('Local tests require a private IPv4 server')
        info['SAOMDResourceLANTest'] = True
        info['NSLocalNetworkUsageDescription'] = 'Download SAOMD game resources from your computer for this test.'
        ats = info.setdefault('NSAppTransportSecurity', {})
        ats['NSAllowsLocalNetworking'] = True
        ats.setdefault('NSExceptionDomains', {})[url.hostname] = {'NSExceptionAllowsInsecureHTTPLoads': True}
    elif url.scheme != 'https':
        raise ValueError('Production downloads require HTTPS')
    info.update(CFBundleVersion=str(build_number), CFBundleDisplayName=APP_DISPLAY_NAME, CFBundleName=APP_DISPLAY_NAME,
                SAOMDResourceOrigin=origin, SAOMDResourceBaseIndexSHA=base_sha)


def build(args):
    if sha256(args.previous.read_bytes()).hexdigest() != PRIOR_SHA:
        raise ValueError('Expected the verified Test 152 IPA')
    graft = json.loads((args.graft / 'hook-preparation.json').read_bytes())
    metadata = json.loads(args.bridge.with_suffix('.json').read_bytes())
    offsets = metadata['private_online_bootstrap']['required_hook_offsets']
    assert len(offsets) == len(set(offsets)) and offsets and set(offsets) == set(graft['hooks'].values())
    binary = args.graft / 'QAGL-photon-hooks-darwin20'
    assert sha256(binary.read_bytes()).hexdigest() == graft['prepared_sha256']
    work = args.out.parent
    raw = work / 'QAGL-resource-graft-raw'
    patched_binary(args.graft / 'QAGL-grafted-windows24', raw, bool(args.restored_menus))
    executable = patched_binary(binary, work / 'QAGL-resource-graft-normalized', bool(args.restored_menus))
    proof = check(args.bridge, raw, [int(offset, 16) for offset in offsets])
    assert len(proof['trampoline_cases']) == 2 * len(offsets)
    assert sha256(executable).hexdigest() == proof['normalized_graft_sha256']
    bridge = args.bridge.read_bytes()
    assert sha256(bridge).hexdigest() == metadata['sha256'] == proof['bridge_sha256']
    release = args.base_index.read_bytes()
    with ZipFile(args.previous) as previous, ZipFile(args.original) as original:
        info = plistlib.loads(previous.read(PREFIX + 'Info.plist'))
        assert info['CFBundleVersion'] == '61057' and info['SAOMDExternalResources']
        assert 'SAOMDExplicitAccountReset' not in info
        configure(info, args.origin, sha256(release).hexdigest(), args.lan, args.test_number, args.build_number)
        if args.entry_policy:
            info['SAOMDEntryPolicy'] = True
        replacements = {PREFIX + 'Info.plist': plistlib.dumps(info), PREFIX + 'QAGL': executable,
                        PREFIX + 'Frameworks/SaomdBridge.dylib': bridge}
        inventory = previous.read(PREFIX + 'SAOMDAssetManifest.json')
        assert json.loads(release)['base_manifest_sha256'] == sha256(inventory).hexdigest()
        rows = {row['path']: row for row in json.loads(inventory)['files']}
        old_names = set(previous.namelist())
        files = BOOT_FILES | {name for name in rows if name.startswith(BOOT_FOLDERS)}
        additions = {}
        for name in sorted(files):
            entry = PREFIX + name
            if entry in old_names:
                continue
            original_data = original.read(entry)
            assert len(original_data) == rows[name]['bytes'] and sha256(original_data).hexdigest() == rows[name]['sha256']
            additions[entry] = original_data
        if args.startup_overlay:
            pin_file = Path(__file__).resolve().parents[1] / 'ios/backend/SAOStartupResourcePins.inc'
            pins = {path: (digest, int(size)) for path, digest, size in re.findall(
                r'@"path":@"([^"]+)",@"sha256":@"([a-f0-9]{64})",@"bytes":@(\d+)', pin_file.read_text())}
            for name in sorted(STARTUP_OVERLAY_FILES):
                data = (args.startup_overlay / name).read_bytes()
                entry = PREFIX + 'en/' + name
                assert (sha256(data).hexdigest(), len(data)) == pins[name]
                assert entry not in old_names and entry not in additions
                additions[entry] = data
        if args.restored_menus:
            from build_ios_restored_menu_assets import RESTORED_MENU_FILES, build as restore_menu_assets
            asset_directory = work / 'restored-menu-assets'
            restore_menu_assets(args.original, asset_directory)
            for name in RESTORED_MENU_FILES:
                entry = PREFIX + name
                assert entry not in old_names and entry not in additions
                additions[entry] = (asset_directory / name).read_bytes()
        with ZipFile(args.out, 'x') as updated:
            for entry in previous.infolist():
                content = replacements[entry.filename] if entry.filename in replacements else previous.read(entry)
                updated.writestr(copy(entry), content)
            for name, data in additions.items():
                updated.writestr(name, data, compress_type=ZIP_DEFLATED)
        with ZipFile(args.out) as updated:
            assert updated.testzip() is None
            assert set(updated.namelist()) == old_names | additions.keys()
            for name in old_names:
                assert updated.read(name) == (replacements[name] if name in replacements else previous.read(name))
            for name, data in additions.items():
                assert updated.read(name) == data
    return dict(build=args.build_number, bytes=args.out.stat().st_size, sha256=sha256(args.out.read_bytes()).hexdigest(),
                bootstrap_assets_added=len(additions), signed_hook_paths=len(proof['trampoline_cases']),
                origin=args.origin, lan_test=args.lan, physical_gameplay_verified=False)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    for parameter in ('previous', 'original', 'bridge', 'graft', 'base-index', 'out'):
        parser.add_argument('--' + parameter, type=Path, required=True)
    parser.add_argument('--origin', required=True)
    parser.add_argument('--startup-overlay', type=Path)
    parser.add_argument('--entry-policy', action='store_true')
    parser.add_argument('--restored-menus', action='store_true')
    parser.add_argument('--lan', action='store_true')
    parser.add_argument('--test-number', type=int, default=153)
    parser.add_argument('--build-number', type=int, default=61058)
    args = parser.parse_args()
    if args.test_number <= 152 or args.build_number <= 61057:
        parser.error('Use a release and build number newer than Test 152')
    result = build(args)
    args.out.with_suffix('.json').write_text(json.dumps(result, indent=2) + '\n')
    print(json.dumps(result, indent=2))
