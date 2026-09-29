"""K2 staging tests: one K1 agent member changes; original native is untouched."""
from __future__ import annotations
import hashlib
from pathlib import Path
from zipfile import ZipFile

import pytest
from tools import build_r5_k2_level1_pilot as k2

ROOT=Path(__file__).resolve().parents[1]


def test_full_k2_bundle_is_deterministic_k1_pinned_and_original_verified():
    a=k2.integrated_source(ROOT)
    b=k2.integrated_source(ROOT)
    assert a==b
    assert b"const VERSION='r5-k1-one-original-kirito-boot-source-pilot'" in a
    assert b"function validateR5Snapshot(" in a
    assert b"function resolveK2SingleStarter(" in a
    assert b"originalLevelSet(character,authorisation.level);" in a
    assert b"nativeSaveModified:false" not in a or b"gameApiVectorDirectlyModified:false" in a
    assert hashlib.sha256(a).hexdigest()==k2.sha(a)
    assert b"Interceptor.replace(" not in a


def test_only_original_embedded_k1_gadget_script_changes_in_staged_split(tmp_path,monkeypatch):
    previous=tmp_path/"K1-old.apk"
    staged=tmp_path/"K2-stage.apk"
    source=k2.integrated_source(ROOT)
    script="lib/arm64-v8a/libsaomd_boot.js.so"
    k1_script=(ROOT/"client/r5_kirito_only_dummy_bootstrap_pilot.js").read_bytes()
    fake_native=b"original-build555-game"
    members={
        script:k1_script,
        "lib/arm64-v8a/libcocos2dcpp.so":fake_native,
        "lib/arm64-v8a/libfrida-gadget.so":b"gadget-not-changed",
        "assets/frida-gadget.config":b"config-not-changed",
        "AndroidManifest.xml":b"manifest-not-changed",
    }
    assert k2.sha(k1_script)==k2.WORKING_K1_AGENT_SHA
    monkeypatch.setattr(k2,"ORIGINAL_GAME_SHA",k2.sha(fake_native))
    with ZipFile(previous,"w") as archive:
        for name,data in members.items():archive.writestr(name,data)
        archive.writestr("META-INF/CERT.SF",b"old signature metadata")
    with ZipFile(previous) as archive:
        assert k2.find_original_member(archive,script)==script
        with pytest.raises(ValueError,match="SCRIPT_PATH"):
            k2.find_original_member(archive,script+".js")
    k2.stage_one_script(previous,staged,script,source)
    with ZipFile(staged) as archive:
        assert archive.testzip() is None
        assert "META-INF/CERT.SF" not in archive.namelist()
        assert archive.read(script)==source
        for name,data in members.items():
            if name!=script:assert archive.read(name)==data


def test_only_actual_working_k1_sha_accepted_before_any_signer_or_device(tmp_path):
    v05a=tmp_path/k2.BASE_NAME
    signed_k1=tmp_path/k2.ARM_NAME
    bundle=tmp_path/"bridge"
    v05a.write_bytes(b"wrong signed v0.5a")
    signed_k1.write_bytes(b"wrong prior K1")
    with pytest.raises(ValueError,match="exact proven installed K1"):
        k2.verify_previous(v05a,signed_k1,bundle,ROOT)


def test_no_install_backend_token_account_writes_or_rollbacks_in_builder():
    src=(ROOT/"tools/build_r5_k2_level1_pilot.py").read_text()
    # The builder explicitly lists forbidden markers in its source validator:
    # their occurrence as rejection strings is not an executed call.
    assert "install-multiple" not in src
    assert "adb -s" not in src
    assert 'subprocess.run(["adb"' not in src
    assert "GenUI." not in src
    assert "WORKING_K1_ARM_SHA" in src
    assert "new_explicit_one_install_authorisation_required=True" in src
    assert "if_verification_not_ready_keep_original_native_level70=True" in src
    assert "actually_installed=False" in src
