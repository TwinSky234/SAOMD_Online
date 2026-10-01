"""R5 K2 source-only overlay: no original APK, ELF, signer or credentials."""
from __future__ import annotations
import hashlib
import json
from pathlib import Path
from zipfile import ZIP_DEFLATED,ZipInfo,ZipFile
from tools.build_r5_k2_level1_pilot import (integrated_source,WORKING_K1_AGENT_SHA,
    CURRENT_K1_SOURCE_SHA,WORKING_K1_ARM_SHA)

ROOT=Path(__file__).resolve().parents[1]
MEMBERS=(
 "client/r5_authenticated_snapshot_contract.mjs",
 "client/r5_original_v05a_bridge_source.js",
 "client/r5_kirito_only_dummy_bootstrap_pilot.js",
 "client/r5_k2_verified_starter_gate.mjs",
 "client/r5_k2_native_starter_level_source.js",
 "tools/build_r5_k2_integrated_source.mjs",
 "tools/build_r5_k2_level1_pilot.py",
 "tests/test_r5_k2_verified_starter_gate.test.mjs",
 "tests/test_r5_k2_native_level_mock.test.cjs",
 "tests/test_build_r5_k2_level1_pilot.py",
 "docs/R5_R20_K2_ORIGINAL_NATIVE_LEVEL1_AUTH_SOURCE.md",
 "README-R5-K2-OriginalNative-Level1-SOURCE.txt"
)
OUT=ROOT/"downloads"/"SAOMD-R5-K2-OriginalNative-Level1-SOURCE.zip"


def main():
    if OUT.exists():
        raise ValueError("K2 ZIP output already exists: refuse overwrite")
    source=integrated_source(ROOT)
    K1=(ROOT/"client/r5_kirito_only_dummy_bootstrap_pilot.js").read_bytes()
    if hashlib.sha256(K1).hexdigest()!=CURRENT_K1_SOURCE_SHA:
        raise ValueError("current K1 source SHA drift")
    report=dict(
       scope="r5-k2-native-protected-new-account-starter-level1-source-only",
       original_android_k1_pass=True,
       original_installed_k1_arm64_sha256=WORKING_K1_ARM_SHA,
       original_installed_k1_script_sha256=WORKING_K1_AGENT_SHA,
       current_k1_source_sha256=CURRENT_K1_SOURCE_SHA,
       new_k2_combined_source_sha256=hashlib.sha256(source).hexdigest(),
       same_thread_original_v05a_auth_required=True,
       if_unverified_keep_original_lv70=True,
       master_character_bin_changed=False,
       original_native_game_elf_included=False,
       signed_apk_included=False,
       signing_material_included=False,
       backend_token_included=False,
       game_modified=False,
       ready_for_user_install=False,
       source_files={}
    )
    OUT.parent.mkdir(parents=True,exist_ok=True)
    with ZipFile(OUT,"x",compression=ZIP_DEFLATED) as archive:
        for member in MEMBERS:
            if member.endswith((".bin",".so",".apk",".jar",".key",".p12")):
                raise ValueError("unexpected binary/secrets in K2 source-only overlay")
            data=(ROOT/member).read_bytes()
            if not data or len(data)>200000:
                raise ValueError("missing/oversized source member "+member)
            report["source_files"][member]=dict(
              sha256=hashlib.sha256(data).hexdigest(),size=len(data))
            info=ZipInfo(member,date_time=(2026,9,29,0,0,0))
            info.compress_type=ZIP_DEFLATED
            archive.writestr(info,data)
        metadata=ZipInfo("r5-k2-source-only-manifest.json",date_time=(2026,9,29,0,0,0))
        metadata.compress_type=ZIP_DEFLATED
        archive.writestr(metadata,json.dumps(report,indent=2)+"\n")
    with ZipFile(OUT) as check:
        if check.testzip() is not None or set(check.namelist())!=(
            set(MEMBERS)|{"r5-k2-source-only-manifest.json"}):
            raise ValueError("K2 ZIP integrity or file membership mismatch")
        for name,record in report["source_files"].items():
            if hashlib.sha256(check.read(name)).hexdigest()!=record["sha256"]:
                raise ValueError("source ZIP data changed for "+name)
    print("PASS: K2 reviewed integrated source SHA "+report["new_k2_combined_source_sha256"])
    print("PASS: K2 current K1 source SHA and all ZIP CRC/member bytes match")
    print("PASS: NO APK/ELF/signing key/account credential/ADB/installation included")
    print(str(OUT)+" SHA256 "+hashlib.sha256(OUT.read_bytes()).hexdigest())


if __name__=="__main__":
    main()
