import zipfile
from pathlib import Path

import pytest

from tools import build_r5_kirito_only_pilot as k1


def pilot_bytes():
    return Path("client/r5_kirito_only_dummy_bootstrap_pilot.js").read_bytes()


def test_exact_scoped_one_kirito_agent_is_accepted_source_only():
    agent = pilot_bytes()
    assert len(k1.verify_agent(agent)) == 64
    assert b"retval.replace(ptr(0));" in agent
    assert b"0x012be108" in agent
    assert b"0x00b31cf4" in agent
    assert b"0x012bec44" in agent


@pytest.mark.parametrize("mutation", [
    b"Interceptor.replace(", b"Memory.patchCode(",
    b".writePointer(", b".writeByteArray(",
    b"/v1/gacha/draw", b"Authorization: ",
])
def test_disallow_arbitrary_game_patch_and_account_write_scope(mutation):
    with pytest.raises(ValueError):
        k1.verify_agent(pilot_bytes() + mutation)


def test_only_prior_agent_changes_in_staged_zip_and_signature_recreated_later(tmp_path, monkeypatch):
    old = tmp_path / "old.apk"
    new = tmp_path / "staged.apk"
    script = "assets/standalone/r44.js"
    members = {
        script: b"prior pinned R4.4 agent simulated",
        "lib/arm64-v8a/libcocos2dcpp.so": b"original-game",
        "lib/arm64-v8a/libfrida-gadget.so": b"original-gadget",
        "assets/frida-gadget.config": b"original-config",
        "AndroidManifest.xml": b"manifest",
    }
    with zipfile.ZipFile(old, "w") as z:
        for name, value in members.items():
            z.writestr(name, value)
        z.writestr("META-INF/CERT.RSA", b"prior signer metadata")
    # The real builder checks the actual R44 exact script SHA against the
    # authenticated signed prior APK. This fixture tests only ZIP preservation.
    monkeypatch.setattr(k1, "find_old_script", lambda _z: script)
    k1.stage_one_script(old, new, script, pilot_bytes())
    with zipfile.ZipFile(new) as z:
        assert z.testzip() is None
        assert "META-INF/CERT.RSA" not in z.namelist()
        for name, data in members.items():
            assert z.read(name) == (pilot_bytes() if name == script else data)


def test_builder_has_no_automatic_install_or_adb_actions():
    source = Path("tools/build_r5_kirito_only_pilot.py").read_text()
    assert "install-multiple" not in source
    assert "adb -s" not in source
    assert "subprocess.run([\"adb\"" not in source
    assert "separate_explicit_install_approval_required" in source
    assert "actually_installed" in source
    assert "R44_ARM_SHA" in source
