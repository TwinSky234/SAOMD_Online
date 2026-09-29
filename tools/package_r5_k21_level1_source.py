"""K2.1 source-only ZIP WITH precompiled standalone Frida17 Java bridge.

CI prepares a single autonomous GumJS agent using the official Java bridge.
User should not need npm to sign this agent. No APK, ELF, signer, credential,
backend HTTP client, offline-952 inventory or private account data is shipped.
"""
from __future__ import annotations
import hashlib
import json
import subprocess
import tempfile
from pathlib import Path
from zipfile import ZipFile,ZipInfo,ZIP_DEFLATED
from tools.build_r5_k21_level1_pilot import (
    WORKING_K1_AGENT_SHA,WORKING_K1_ARM_SHA,sha,integrated_source,
)
from tools.frida_bundle_guard import validate_frida_entrypoint

ROOT=Path(__file__).resolve().parents[1]
STAGE=ROOT/"downloads"/"k21-stage"
OUT=ROOT/"downloads"/"SAOMD-R5-K21-Frida17-ProtectedLevel1-FIX-SOURCE.zip"
FILES=(
 "client/r5_authenticated_snapshot_contract.mjs",
 "client/r5_original_v05a_bridge_source.js",
 "client/r5_kirito_only_dummy_bootstrap_pilot.js",
 "client/r5_k2_verified_starter_gate.mjs",
 "client/r5_k2_native_starter_level_source.js",
 "tools/build_r5_k2_integrated_source.mjs",
 "tools/build_r5_k21_source.mjs",
 "tools/build_r5_k21_level1_pilot.py",
 "tools/frida_bundle_guard.py",
 "tools/build_r5_k2_level1_pilot.py",
 "tests/test_r5_k2_verified_starter_gate.test.mjs",
 "tests/test_r5_k2_native_level_mock.test.cjs",
 "docs/R5_R21_K2_LV70_REAL_DEVICE_FAILURE_K21_PLAN.md",
 "README-R5-K21-Frida17-Level1-FIX-SOURCE.txt",
)
DEST_COMPILED="client/r5_k21_compiled_agent.js"
DEST_MANIFEST="client/r5_k21_compile_manifest.json"


def package():
    if OUT.exists():
        raise ValueError("Refusing to overwrite an existing K2.1 source ZIP")
    original=(STAGE/"entry.js").read_bytes()
    compiled=(STAGE/"compiled.js").read_bytes()
    candidate=subprocess.run(
        ["node","--input-type=module","-e",
         "import {buildK21Entrypoint} from './tools/build_r5_k21_source.mjs';"
         "process.stdout.write(buildK21Entrypoint().source);"],
        cwd=ROOT,check=True,capture_output=True,
    ).stdout
    if candidate!=original or sha(ROOT/"client/r5_kirito_only_dummy_bootstrap_pilot.js")!=WORKING_K1_AGENT_SHA:
        raise ValueError("Frida17 agent source not generated from unchanged working K1")
    if b"import Java from 'frida-java-bridge';" not in original:
        raise ValueError("Frida17 Java bridge import absent in build source")
    if not 100000<=len(compiled)<=2000000 or compiled[:100].startswith(b"import Java from"):
        raise ValueError("compiled standalone Java agent missing or invalid")
    # frida-compile v16+ emits Frida GumJS VFS "📦" format, NOT an ordinary
    # single Node.js script. node --check is INVALID on a legitimate compiled
    # Frida bundle; Frida's script loader understands the VFS header/segments.
    if not compiled.startswith("📦\n".encode("utf8")) or (
        b"frida-java-bridge" not in compiled[:65536]
    ):
        raise ValueError("K2.1 is not a Frida-compiled Java-bridge module bundle")
    executable_entry=validate_frida_entrypoint(compiled)
    manifest=dict(
      gumjs_executable_entry=executable_entry,
      scope="r5-k21-explicit-compiled-frida17-java-bridge",
      source_repo_branch="codex/personal-backend",target_android_build=555,
      historical_k2_predecessor_sha256="e6a6544e42d040b5c675efcef4b3bb96aff57387cb4dff65395f790e24f5403e",
      original_working_k1_signed_arm_sha256=WORKING_K1_ARM_SHA,
      working_original_k1_script_sha256=WORKING_K1_AGENT_SHA,
      original_uncompiled_source_sha256=sha(original),
      compiled_agent_sha256=sha(compiled),
      compiled_agent_byte_count=len(compiled),
      frida_java_bridge_version="7.0.13",
      frida_compile_version="16.4.1",
      compiled_java_bridge_bundled=True,
      old_k2_native_duplicate_getter_pin_removed=True,
      previous_k1_source_byte_pinned=True,
      requires_original_v05a_owned_profile_auth=True,
      no_guessed_native_level1=True,
      stat_recompute_uses_original_protected_setter=True,
      signed_apk_included=False,native_elf_included=False,
      java_bridge_source_dependency_bundled_as_compiled_js=True,
      installer_included=False,backend_written=False,
      android_k21_tested=False,
      separate_user_install_authorisation_required=True,
      file_manifest={}
    )
    OUT.parent.mkdir(exist_ok=True,parents=True)
    with ZipFile(OUT,"x",compression=ZIP_DEFLATED) as archive:
      for member in FILES:
        data=(ROOT/member).read_bytes()
        if not data or len(data)>300000 or member.endswith((".apk",".so",".jar",".key")):
            raise ValueError("invalid source-only ZIP member "+member)
        manifest["file_manifest"][member]=sha(data)
        info=ZipInfo(member,date_time=(2026,9,29,0,0,0));info.compress_type=ZIP_DEFLATED
        archive.writestr(info,data)
      info=ZipInfo(DEST_COMPILED,date_time=(2026,9,29,0,0,0));info.compress_type=ZIP_DEFLATED
      archive.writestr(info,compiled)
      info=ZipInfo(DEST_MANIFEST,date_time=(2026,9,29,0,0,0));info.compress_type=ZIP_DEFLATED
      archive.writestr(info,json.dumps(manifest,indent=2)+"\n")
    with ZipFile(OUT) as check:
        if check.testzip() is not None or check.read(DEST_COMPILED)!=compiled:
            raise ValueError("compiled K2.1 agent ZIP CRC/bytes invalid")
        if json.loads(check.read(DEST_MANIFEST))!=manifest:
            raise ValueError("compiled K2.1 agent manifest changed in ZIP")
        for name,digest in manifest["file_manifest"].items():
            if sha(check.read(name))!=digest:raise ValueError("ZIP original source byte drift "+name)
        # End-to-end validate exactly what Windows receives, not the GitHub
        # working tree. Catch a malformed Windows review/build-only helper
        # BEFORE publishing the source ZIP. No signed APK/device involved.
        with tempfile.TemporaryDirectory(prefix="saomd-k21-extracted-review-") as td:
            check.extractall(td)
            rebuilt=integrated_source(Path(td))
            if rebuilt!=compiled:
                raise ValueError("K2.1 extracted SOURCE ZIP failed Windows compiled-agent review")
    print("PASS: K2.1 freshly extracted source ZIP builds and validates exact compiled standalone agent")
    print("PASS: original working K1 script SHA "+WORKING_K1_AGENT_SHA)
    print("PASS: original precompile Frida17 module SHA "+manifest["original_uncompiled_source_sha256"])
    print("PASS: standalone compiled Frida17 bridge SHA "+manifest["compiled_agent_sha256"])
    print("PASS: ZIP CRC and all source/compiled agent/manifest hashes")
    print("PASS: SOURCE ONLY, NO APK/INSTALLER/KEYS/BACKEND WRITE.")
    print(str(OUT)+" SHA256 "+sha(OUT))


if __name__=="__main__":
    package()
