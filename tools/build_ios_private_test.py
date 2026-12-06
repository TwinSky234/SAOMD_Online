"""Package an isolated private first-launch test IPA locally.

Never uploads the IPA or reads/writes player accounts. Requires LIEF in Python.
The output must be re-signed by the owner's sideloading tool; device testing is
required. Cold-resume recovery and live co-op remain unverified.
"""
from __future__ import annotations
import argparse
import copy
import hashlib
import json
from pathlib import Path
import plistlib
import re
import struct
import subprocess
import zipfile
from normalize_ios_graft import normalize
from prepare_ios_photon_hooks import HOOKS as PRIVATE_HOOKS
from prepare_ios_external_assets import APP_DISPLAY_NAME

ARM64_SHA = '30e8c558f98cb9aa59d932324c10f21e8349ecc051e716edbc0d7820f7dd1d3e'
FAT_SHA = '3073798751e1d3e66a7797e3c41318f2f76dc7bab037bec4bcfca6208df89b6d'
PREFIX = 'Payload/QAGL.app/'
HOOKS = sorted(PRIVATE_HOOKS.values())
DEPENDENCY = '@executable_path/Frameworks/SaomdBridge.dylib'
IDENTIFIER = 'org.saomd.revival.private.startup3'


def thin_arm64(raw):
    if raw[:4] != bytes.fromhex('cafebabe'):
        raise ValueError('Unexpected original IPA executable format')
    for i in range(struct.unpack_from('>I', raw, 4)[0]):
        cpu, _, off, length, _ = struct.unpack_from('>5I', raw, 8 + i * 20)
        if cpu == 0x100000c:
            return raw[off:off + length]
    raise ValueError('No ARM64 slice')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ['ipa', 'grafter', 'bridge', 'bridge_manifest', 'work_dir', 'out']:
        parser.add_argument('--' + name.replace('_', '-'), dest=name, required=True, type=Path)
    parser.add_argument('--scout-art-manifest', type=Path)
    parser.add_argument('--external-assets-manifest', type=Path)
    parser.add_argument('--verified-cache-report', type=Path)
    parser.add_argument('--display-name', help=argparse.SUPPRESS)  # Retain old build-script arguments.
    parser.add_argument('--candidate-name', default='SAOMD-iOS-private-test-22-thin')
    parser.add_argument('--build-version', default='60926')
    parser.add_argument('--reset-owner')
    parser.add_argument('--reset-fingerprint')
    args = parser.parse_args()
    if args.reset_owner or args.reset_fingerprint:
        assert args.reset_owner and re.fullmatch(r'[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}',args.reset_owner)
        assert args.reset_fingerprint and re.fullmatch(r'[a-f0-9]{64}',args.reset_fingerprint)
    if not re.fullmatch(r'[0-9]{1,9}',args.build_version):
        raise ValueError('Build version must contain digits only')
    if not re.fullmatch(r'[A-Za-z0-9_-]{1,100}',args.candidate_name):
        raise ValueError('Invalid candidate label')
    external = None
    if args.external_assets_manifest or args.verified_cache_report:
        if not args.external_assets_manifest or not args.verified_cache_report:
            raise ValueError('Thin builds require both the pinned manifest and completed phone-copy report')
        raw = args.external_assets_manifest.read_bytes()
        assert hashlib.sha256(raw).hexdigest() == 'c901e381b815b93f37b60a19f26a8ef5798c23bcd5676a33b3679d8571b8b4ea'
        external = json.loads(raw)
        receipt = json.loads(args.verified_cache_report.read_text())
        assert receipt['complete'] is True and receipt['account_or_formation_changed'] is False
        assert receipt['manifest_sha256'] == hashlib.sha256(raw).hexdigest()
        assert receipt['files'] == len(external['files']) and receipt['bytes'] == external['total_bytes']
        assert receipt['bundle'].startswith(IDENTIFIER + '.')
    import lief
    if args.out.exists():
        raise ValueError('Output already exists; choose a new name')
    if args.out.resolve() == args.ipa.resolve():
        raise ValueError('Original IPA must remain unchanged')
    args.work_dir.mkdir(parents=True, exist_ok=True)
    bridge = args.bridge.read_bytes()
    bridge_manifest = json.loads(args.bridge_manifest.read_text(encoding='utf-8-sig'))
    assert hashlib.sha256(bridge).hexdigest() == bridge_manifest['sha256'], 'Bridge hash mismatch'
    capability = bridge_manifest['private_online_bootstrap']
    assert capability['capability_version'] == 1
    assert IDENTIFIER in capability['accepted_private_bundle_identifiers']
    assert capability['iloader_team_suffix_supported'] is True
    assert capability['private_bundle_auto_enable'] is True
    assert capability['required_hook_offsets'] == [hex(x) for x in HOOKS]
    assert len(bridge) == bridge_manifest['bytes']
    fragment = Path(__file__).resolve().parents[1] / 'ios/PrivateOnlineInfo.plist'
    assert hashlib.sha256(fragment.read_bytes()).hexdigest() == capability['info_fragment_sha256']
    with zipfile.ZipFile(args.ipa) as source:
        original = source.read(PREFIX + 'QAGL')
        assert hashlib.sha256(original).hexdigest() == FAT_SHA, 'Wrong source executable'
        arm64 = thin_arm64(original)
        assert hashlib.sha256(arm64).hexdigest() == ARM64_SHA
        original_path = args.work_dir / 'QAGL-original-arm64'
        original_path.write_bytes(arm64)
        parsed = lief.MachO.parse(str(original_path)).at(0)
        old_sections = {(s.segment_name, s.name): (s.virtual_address, bytes(s.content)) for s in parsed.sections}
        parsed.remove_signature()
        parsed.add_library(DEPENDENCY)
        working = args.work_dir / 'QAGL-prepared'
        parsed.write(str(working))
        prepared = lief.MachO.parse(str(working)).at(0)
        # AOT offsets are valid only if adding the loader command moved no original
        # section in virtual memory and changed no original code/data contents.
        for s in prepared.sections:
            key = (s.segment_name, s.name)
            if key in old_sections:
                assert (s.virtual_address, bytes(s.content)) == old_sections[key], key
        subprocess.run([str(args.grafter.resolve()), str(working.resolve()), *map(hex, HOOKS)], check=True)
        (args.work_dir / 'QAGL-grafted-windows24').write_bytes(working.read_bytes())
        patched, normalization = normalize(working.read_bytes(), HOOKS)
        working.write_bytes(patched)
        result = lief.MachO.parse(str(working)).at(0)
        assert any(x.name == DEPENDENCY for x in result.libraries)
        grafted_segments = [s for s in result.segments if s.name.startswith('__FRIDA')]
        assert grafted_segments, 'No grafted trampolines found'
        assert not result.has_code_signature, 'Candidate must be re-signed from scratch'
        text = next(s for s in result.segments if s.name == '__TEXT')
        for offset in HOOKS:
            file_offset = offset - (text.virtual_address - result.imagebase) + text.file_offset
            insn = struct.unpack_from('<I', patched, file_offset)[0]
            assert insn & 0xfc000000 == 0x14000000, f'Hook {offset:#x} is not a direct AOT branch'
            displacement = insn & 0x3ffffff
            if displacement & (1 << 25):
                displacement -= 1 << 26
            target = result.imagebase + offset + displacement * 4
            assert any(s.virtual_address <= target < s.virtual_address + s.virtual_size
                       for s in grafted_segments), 'Hook branch does not reach a grafted trampoline'
        for key, (address, expected_section) in old_sections.items():
            actual = bytearray(result.get_content_from_virtual_address(address, len(expected_section))) if expected_section else bytearray()
            for offset in HOOKS:
                position = result.imagebase + offset - address
                if 0 <= position <= len(actual) - 4:
                    actual[position:position + 4] = expected_section[position:position + 4]
            assert actual == expected_section, key
        info = plistlib.loads(source.read(PREFIX + 'Info.plist'))
        info.update(plistlib.loads(fragment.read_bytes()))
        info.update(CFBundleIdentifier=IDENTIFIER, CFBundleDisplayName=APP_DISPLAY_NAME, CFBundleName=APP_DISPLAY_NAME,
                    CFBundleVersion=args.build_version, MinimumOSVersion='15.0',
                    UIFileSharingEnabled=True, LSSupportsOpeningDocumentsInPlace=True)
        info.pop('CFBundleURLTypes', None)
        if args.reset_owner:
            info['SAOMDExplicitAccountReset']={'owner':args.reset_owner,'fingerprint':args.reset_fingerprint}
        manifest = dict(candidate=args.candidate_name, mode='private-owned-profile-resume-test',
                        original_arm64_sha256=ARM64_SHA, executable_sha256=hashlib.sha256(patched).hexdigest(),
                        bridge_sha256=bridge_manifest['sha256'], bundle=IDENTIFIER,
                        hook_offsets=[hex(x) for x in HOOKS], signed=False,
                        device_verified=False, private_online_auto_activation=True, live_coop_verified=False, full_same_owner_resume=False,
                        account_created=False, resource_files_preserved=0)
        manifest['graft_abi_normalization'] = normalization
        manifest['original_sections_preserved_except_hook_words'] = True
        manifest['source_commit'] = bridge_manifest.get('source_commit', 'see-build-evidence')
        manifest['limitations'] = ['Same-owner roster resume needs physical-device validation; quest/transaction receipts are separate', 'Live two-device co-op not verified', 'Other Android features are not all active']
        replacements = {'QAGL': patched, 'Info.plist': plistlib.dumps(info),
                        'Frameworks/SaomdBridge.dylib': bridge,
                        'FRIDA-LICENSE.txt': (Path(__file__).resolve().parents[1] / 'ios/FRIDA-LICENSE.txt').read_bytes()}
        artwork = Path(__file__).resolve().parents[1] / 'ios/data/10011_weapon_top_s.png'
        replacements[artwork.name] = artwork.read_bytes()
        if args.scout_art_manifest:
            art = json.loads(args.scout_art_manifest.read_bytes())
            assert art['schema'] == 1 and art['version'] == 'ios-scout-art-1' and len(art['files']) <= 2048
            replacements['SAOMDScoutArt.json'] = args.scout_art_manifest.read_bytes()
        if external:
            info['SAOMDExternalResources'] = True
            replacements['Info.plist'] = plistlib.dumps(info)
            replacements['SAOMDAssetManifest.json'] = raw
            manifest['external_resources'] = dict(version=external['version'], files=len(external['files']),
                bytes=external['total_bytes'], manifest_sha256=hashlib.sha256(raw).hexdigest(), phone_copy_complete=True,
                hashes_verified_on_use=True, account_or_formation_changed=False)
        args.out.parent.mkdir(parents=True, exist_ok=True)
        with zipfile.ZipFile(args.out, 'w', compression=zipfile.ZIP_DEFLATED, compresslevel=1, allowZip64=True) as output:
            expected = {}
            for n, entry in enumerate(source.infolist()):
                relative = entry.filename[len(PREFIX):] if entry.filename.startswith(PREFIX) else None
                if '/_CodeSignature/' in entry.filename or relative == 'embedded.mobileprovision':
                    continue
                if external and relative is not None and relative.startswith('en/') and relative != 'en/':
                    continue
                if relative in replacements:
                    output.writestr(copy.copy(entry), replacements.pop(relative))
                    continue
                item = copy.copy(entry)
                item._compresslevel = 1
                with source.open(entry) as reader, output.open(item, 'w') as writer:
                    while chunk := reader.read(1024 * 1024):
                        writer.write(chunk)
                expected[entry.filename] = (entry.CRC, entry.file_size)
                if n % 5000 == 0:
                    print(f'Preserving original resources: {n}/{len(source.infolist())}', flush=True)
            for name, data in replacements.items():
                output.writestr(PREFIX + name, data)
        with zipfile.ZipFile(args.out) as output:
            assert output.testzip() is None, 'IPA ZIP checksum failure'
            for name, identity in expected.items():
                item = output.getinfo(name)
                assert (item.CRC, item.file_size) == identity, name
            assert plistlib.loads(output.read(PREFIX + 'Info.plist'))['CFBundleIdentifier'] == IDENTIFIER
            assert output.read(PREFIX + 'QAGL') == patched
            assert output.read(PREFIX + 'Frameworks/SaomdBridge.dylib') == bridge
            assert output.read(PREFIX + artwork.name) == artwork.read_bytes()
        manifest['resource_files_preserved'] = len(expected)
        digest = hashlib.sha256()
        with args.out.open('rb') as stream:
            while chunk := stream.read(1024 * 1024):
                digest.update(chunk)
        manifest.update(ipa_sha256=digest.hexdigest(), ipa_bytes=args.out.stat().st_size,
                        zip_integrity_verified=True, frida_license_included=True)
        args.out.with_suffix('.json').write_text(json.dumps(manifest, indent=2) + '\n')
        print(json.dumps(manifest, indent=2))


if __name__ == '__main__':
    main()
