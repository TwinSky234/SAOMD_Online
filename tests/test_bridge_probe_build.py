import zipfile
import pytest
from tools.build_bridge_probe import patch_loader, add_gadget, LIBRARY, CALL


SOURCE = '''.class public Lorg/cocos2dx/lib/Cocos2dxActivity;
.method public onLoadNativeLibraries()V
    .locals 3
    invoke-static {v0}, Ljava/lang/System;->loadLibrary(Ljava/lang/String;)V
    return-void
.end method
'''


def test_only_target_loader_is_patched_once():
    source = SOURCE + SOURCE.replace('onLoadNativeLibraries', 'unrelatedMethod')
    patched = patch_loader(source)
    assert patched.count(CALL) == 1
    assert patched.endswith(SOURCE.replace('onLoadNativeLibraries', 'unrelatedMethod'))
    with pytest.raises(ValueError): patch_loader(patched)
    with pytest.raises(ValueError): patch_loader(SOURCE + SOURCE)
    with pytest.raises(ValueError): patch_loader(SOURCE.replace('{v0}', '{v1}'))


def test_native_payload_preserved_and_old_signatures_removed(tmp_path):
    source, target, gadget = [tmp_path / x for x in ['input.apk', 'output.apk', 'gadget.so']]
    gadget.write_bytes(b'test gadget')
    with zipfile.ZipFile(source, 'w') as z:
        z.writestr(LIBRARY, b'original native code')
        z.writestr('AndroidManifest.xml', b'original manifest')
        z.writestr('META-INF/CERT.RSA', b'old signature')
    add_gadget(source, target, gadget, 'test-token')
    with zipfile.ZipFile(target) as z:
        assert z.read(LIBRARY) == b'original native code'
        assert z.read('AndroidManifest.xml') == b'original manifest'
        assert 'META-INF/CERT.RSA' not in z.namelist()
        assert b'127.0.0.1' in z.read('lib/arm64-v8a/libsaomd_gadget.config.so')
        assert b'test-token' in z.read('lib/arm64-v8a/libsaomd_gadget.config.so')
    with pytest.raises(FileExistsError): add_gadget(source, target, gadget, 'test-token')


def test_installer_refuses_existing_game_before_install(tmp_path, monkeypatch):
    import json
    from types import SimpleNamespace
    from tools.build_bridge_probe import digest
    from tools.install_bridge_test import install
    signed = tmp_path / 'signed'; signed.mkdir()
    files = {}
    for n in range(5):
        p = signed / f'split-{n}.apk'; p.write_bytes(bytes([n]))
        files[p.name] = digest(p)
    (tmp_path / 'test-bundle.json').write_text(json.dumps({
        'scope': 'signed-diagnostic-split-set', 'scout_enabled': False, 'files': files}))
    calls = []
    def run(args, **kwargs):
        calls.append(args)
        return SimpleNamespace(stdout='device\n' if args[-1] == 'get-state' else
                               'package:com.bandainamcoent.saomdeu\n')
    monkeypatch.setattr('subprocess.run', run)
    with pytest.raises(ValueError, match='already installed'): install(tmp_path, 'test-device', 'adb')
    assert len(calls) == 2
    assert all('install-multiple' not in c for c in calls)


def test_installer_rejects_corruption_before_contacting_device(tmp_path, monkeypatch):
    import json
    from tools.install_bridge_test import install
    signed = tmp_path / 'signed'; signed.mkdir()
    for n in range(5): (signed / f'{n}.apk').write_bytes(b'corrupt')
    (tmp_path / 'test-bundle.json').write_text(json.dumps({
        'scope': 'signed-diagnostic-split-set', 'scout_enabled': False,
        'files': {f'{n}.apk': '0'*64 for n in range(5)}}))
    monkeypatch.setattr('subprocess.run', lambda *a, **k: pytest.fail('Must not contact device'))
    with pytest.raises(ValueError, match='fingerprint'): install(tmp_path, 'test-device', 'adb')
