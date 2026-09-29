"""R5 K2.1: working K1 + Frida17-compiled Java bridge + protected native Level1: REVIEW/BUILD ONLY.

Input is exact signed, ACTUALLY ANDROID-TESTED K1 ARM64; preserve signed
v0.5a BASE and all other signed native/config/archive entries. K2 embeds a
deterministic source bundle retaining byte-for-byte K1 bootstrap and adding
the exact original v0.5a verified owned-profile bridge/native Level writer.

This file has no ADB, installation, game saves, bearer credentials, backend
actions, Scout, or arbitrary native memory writes.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import shutil
import subprocess
import zipfile
from pathlib import Path
from tools.frida_bundle_guard import validate_frida_entrypoint

BASE_SHA="9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b"
WORKING_K1_ARM_SHA="af6a24925b07c5b9f96c2b15cf68b87bddb06333576176c3015ca329762f5413"
WORKING_K1_AGENT_SHA="9e249ea1d9de05f687241ee8d45e9d3212383b650e2fd6fbd5796ce9497f0a34"
ORIGINAL_GAME_SHA="71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952"
CERT_SHA="1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953"
BASE_NAME="split-00-aligned-debugSigned-aligned-debugSigned.apk"
ARM_NAME="split-01-aligned-debugSigned-aligned-debugSigned.apk"
SCOPE="r5-k21-frida17-compiled-v05a-bridge-protected-kirito-level1"
BUNDLE_JS="tools/build_r5_k2_integrated_source.mjs"


def sha(data: bytes | Path)->str:
    h=hashlib.sha256()
    if isinstance(data,Path):
        with data.open("rb") as f:
            for chunk in iter(lambda:f.read(1024*1024),b""):h.update(chunk)
    else:h.update(data)
    return h.hexdigest()


def integrated_source(root: Path)->bytes:
    """Source-attested Frida17 Java bridge, precompiled in independent CI.

    K1 original code stays SHA-pinned by build_r5_k2_integrated_source.mjs.
    Only frida-compile output may be embedded in standalone Gadget: plain
    Frida17 scripts do NOT expose Java as a built-in global.
    No node_modules/npm/network is required on the user's Windows PC.
    """
    proc=subprocess.run(
        ["node","--input-type=module","-e",
         "import {buildK21Entrypoint} from './tools/build_r5_k21_source.mjs';"
         "process.stdout.write(buildK21Entrypoint().source);"],
        cwd=root,check=True,capture_output=True
    )
    original=proc.stdout
    if len(original)<10000 or (
        b"import Java from 'frida-java-bridge';" not in original or
        b"const VERSION='r5-k1-one-original-kirito-boot-source-pilot'" not in original or
        b"function resolveK2SingleStarter(" not in original or
        b"originalLevelSet(character,authorisation.level);" not in original
    ):
        raise ValueError("K2.1 original K1 + explicit Java bridge source mismatch")
    entry=root/"client"/"r5_k21_compiled_agent.js"
    manifest=root/"client"/"r5_k21_compile_manifest.json"
    if not entry.is_file() or not manifest.is_file():
        raise ValueError("K2.1 compiled Frida17 Java agent+manifest missing; extract verified SOURCE ZIP first")
    info=json.loads(manifest.read_text(encoding="utf8"))
    compiled=entry.read_bytes()
    if info.get("scope")!="r5-k21-explicit-compiled-frida17-java-bridge" or (
        info.get("original_uncompiled_source_sha256")!=sha(original) or
        info.get("frida_java_bridge_version")!="7.0.13" or
        info.get("frida_compile_version")!="16.4.1" or
        info.get("compiled_agent_sha256")!=sha(compiled) or
        info.get("working_original_k1_script_sha256")!=WORKING_K1_AGENT_SHA or
        info.get("compiled_java_bridge_bundled") is not True
    ):
        raise ValueError("K2.1 compiled Java agent does not match exact reviewed original source")
    # Frida's VFS can LEGITIMATELY retain resolved module import text in
    # individual bundled segments even though the Java bridge's module
    # contents are also embedded. Do not mistake a nested import marker
    # for an unresolved raw top-level script: inspect the 📦 header instead.
    if not 100000 <= len(compiled) <= 2000000:
        raise ValueError("K2.1 compiled Frida agent unexpectedly sized")
    # Valid standalone Frida-compile output starts with its VFS header
    # "📦". It is not a normal JS file, so NEVER pass to node --check.
    if not compiled.startswith("📦\n".encode("utf8")) or (
        b"frida-java-bridge" not in compiled[:65536]
    ):
        raise ValueError("K2.1 signed source missing Frida17 compiled bridge VFS header")
    # The OFFICIAL trusted frida-java-bridge dependency itself uses internal
    # Memory.patchCode / Interceptor.replace to interface with ART. These
    # strings MUST NOT be banned in the compiled dependency. Our OWN source
    # is independently denied such operations by buildK2Source() and the
    # K2.1 entrypoint assembler before the compiler can pull dependencies in.
    if any(s in compiled for s in (b"pm clear",b"/v1/gacha/draw")):
        raise ValueError("K2.1 compiled agent has unexpected game/account operation")
    validate_frida_entrypoint(compiled)
    return compiled

def find_original_member(apk: zipfile.ZipFile, script_path: str)->str:
    names=apk.namelist()
    if len(names)!=len(set(names)) or apk.testzip() is not None:
        raise ValueError("working signed K1 predecessor ZIP corrupt or ambiguous")
    # Gadget's source is a .js.so member, not a filename ending in .js.
    if not script_path or script_path not in names or script_path.upper().startswith("META-INF/"):
        raise ValueError("original signer SCRIPT_PATH not present in exact working K1")
    if sha(apk.read(script_path))!=WORKING_K1_AGENT_SHA:
        raise ValueError("working K1 embedded native pilot source SHA mismatch")
    native="lib/arm64-v8a/libcocos2dcpp.so"
    if native not in names or sha(apk.read(native))!=ORIGINAL_GAME_SHA:
        raise ValueError("original game ELF missing/changed in working K1 predecessor")
    return script_path


def verify_previous(base:Path,k1:Path,bundle:Path,root:Path)->dict:
    if base.name!=BASE_NAME or k1.name!=ARM_NAME or sha(base)!=BASE_SHA or sha(k1)!=WORKING_K1_ARM_SHA:
        raise ValueError("signed BASE/K1 predecessor does not match exact proven installed K1")
    try:
        from tools.build_standalone_boot import SIGNER_SHA256,SCRIPT_PATH
        from tools.build_standalone_v03_delta import signer_fingerprint
    except (ImportError,ModuleNotFoundError) as exc:
        raise ValueError("extract K2 over existing Windows SAOMD-BlueStacks-Bridge-Test helper folder") from exc
    if signer_fingerprint(base)!=CERT_SHA or signer_fingerprint(k1)!=CERT_SHA:
        raise ValueError("previous installed signing certificate differs")
    signer=bundle/"dependencies"/"signer.jar"
    if not signer.is_file() or sha(signer)!=SIGNER_SHA256:
        raise ValueError("previously pinned signer.jar missing or differs")
    with zipfile.ZipFile(k1) as archive:
        script=find_original_member(archive,SCRIPT_PATH)
    source=integrated_source(root)
    return dict(script=script,source=source,source_sha256=sha(source),
                signer=signer,fingerprint=signer_fingerprint)


def stage_one_script(previous:Path,output:Path,script:str,source:bytes)->None:
    if output.exists():raise ValueError("refusing to overwrite existing staged K2 split")
    if not isinstance(source,bytes) or len(source)<10000:
        raise ValueError("invalid K2 source")
    with zipfile.ZipFile(previous) as before,zipfile.ZipFile(
        output,"x",compression=zipfile.ZIP_DEFLATED
    ) as after:
        if find_original_member(before,script)!=script:
            raise ValueError("original working K1 Gadget script moved")
        for info in before.infolist():
            if info.filename.upper().startswith("META-INF/"):continue
            after.writestr(info,source if info.filename==script else before.read(info.filename))
    with zipfile.ZipFile(previous) as before,zipfile.ZipFile(output) as after:
        if after.testzip() is not None or after.read(script)!=source:
            raise ValueError("K2 staging ZIP script CRC mismatch")
        names={n for n in before.namelist() if not n.upper().startswith("META-INF/")}
        if set(after.namelist())!=names:
            raise ValueError("unexpected staged K2 non-signature member set")
        for name in names-{script}:
            if before.read(name)!=after.read(name):
                raise ValueError("K2 altered original native/config/manifest member: "+name)


def build_only(context:dict,k1:Path,output:Path)->dict:
    if output.exists() or not output.parent.is_dir():
        raise ValueError("K2 requires a NEW output directory under an existing parent")
    if shutil.disk_usage(output.parent).free<384*1024*1024:
        raise ValueError("reserve 384MiB for single signed split")
    subprocess.run(["java","-version"],check=True,capture_output=True)
    output.mkdir()
    stage=output/"staged";signed=output/"signed";stage.mkdir()
    try:
        stage_one_script(k1,stage/"split-01-aligned-debugSigned.apk",
                         context["script"],context["source"])
        subprocess.run(["java","-jar",str(context["signer"]),
                        "--apks",str(stage),"--out",str(signed),"--allowResign"],
                       check=True,capture_output=True)
        outputs=sorted(signed.glob("*.apk"))
        if len(outputs)!=1 or outputs[0].name!=ARM_NAME:
            raise ValueError("signer produced unexpected number/name of APK splits")
        candidate=outputs[0]
        if context["fingerprint"](candidate)!=CERT_SHA:
            raise ValueError("signed K2 certificate does not match working K1")
        with zipfile.ZipFile(k1) as before,zipfile.ZipFile(candidate) as after:
            if after.testzip() is not None or after.read(context["script"])!=context["source"]:
                raise ValueError("signed K2 has wrong source/ZIP")
            names={n for n in before.namelist() if not n.upper().startswith("META-INF/")}
            if {n for n in after.namelist() if not n.upper().startswith("META-INF/")}!=names:
                raise ValueError("unexpected signed K2 payload members")
            for name in names-{context["script"]}:
                if before.read(name)!=after.read(name):
                    raise ValueError("signed K2 changed original game/Gadget/config/manifest: "+name)
        report=dict(scope=SCOPE,build=555,target_serial_for_later_review="127.0.0.1:5595",
                    signed_working_v05a_base_sha256=BASE_SHA,
                    actual_installed_previous_k1_arm64_sha256=WORKING_K1_ARM_SHA,
                    previous_k1_embedded_script_sha256=WORKING_K1_AGENT_SHA,
                    candidate_k2_signed_arm64_sha256=sha(candidate),
                    candidate_k2_embedded_script_sha256=context["source_sha256"],
                    signing_certificate_sha256=CERT_SHA,original_native_elf_sha256=ORIGINAL_GAME_SHA,
                    changed_nonsignature_member=context["script"],
                    original_k1_native_bootstrap_preserved=True,
                    explicit_frida17_java_bridge_compiled=True,
                    original_k1_getter_previously_intercepted_must_not_be_rechecked=True,
                    v05a_original_same_thread_verifier_required=True,
                    only_original_one_star_kirito_master_id=11001,
                    native_protected_setter_rva="0xc6f510",
                    native_level_readback_rva="0xb2d224",
                    late_original_member_selection_fallback_rva="0x11ac684",
                    if_verification_not_ready_keep_original_native_level70=True,
                    if_not_new_account_or_progressed_no_level_override=True,
                    original_character_catalogue_changed=False,scout_enabled=False,
                    charged_draws_enabled=False,backend_written=False,
                    android_apk_signed_build_only=True,actually_installed=False,
                    android_k2_gameplay_verified=False,
                    fresh_readonly_installed_k1_preflight_required=True,
                    new_explicit_one_install_authorisation_required=True)
        (output/"r5-k21-frida17-bridge-level1-build-report.json").write_text(
            json.dumps(report,indent=2)+"\n",encoding="utf8"
        )
        return report
    finally:shutil.rmtree(stage,ignore_errors=True)


def main(argv=None)->int:
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--v05a-base",required=True,type=Path)
    p.add_argument("--installed-k1-arm64",required=True,type=Path)
    p.add_argument("--bundle",required=True,type=Path)
    p.add_argument("--output",type=Path)
    mode=p.add_mutually_exclusive_group(required=True)
    mode.add_argument("--review-only",action="store_true")
    mode.add_argument("--build-only",action="store_true")
    a=p.parse_args(argv)
    if a.build_only and a.output is None:p.error("--build-only requires NEW --output")
    if a.review_only and a.output is not None:p.error("--review-only cannot make output")
    root=Path(__file__).resolve().parents[1]
    context=verify_previous(a.v05a_base.resolve(),a.installed_k1_arm64.resolve(),
                            a.bundle.resolve(),root)
    print("PASS: exact signed already-Android-tested K1 ARM64, original v0.5a BASE, original game library and certificate.")
    print("PASS: original K1 bootstrap source SHA pinned inside compiled K2.1; Frida17 Java bridge bundled.")
    print("PASS: compiled Frida17 original v0.5a same-thread profile bridge + native protected Level setter K2.1 agent SHA256 "+context["source_sha256"])
    if a.review_only:
        print("PASS: REVIEW ONLY; NO APK created/installed, ADB, backend, Scout or save operations.")
        return 0
    report=build_only(context,a.installed_k1_arm64.resolve(),a.output.resolve())
    print(json.dumps(report,indent=2))
    print("PASS: K2.1 ONE SIGNED ARM64 CANDIDATE BUILD ONLY; NO INSTALLATION.")
    return 0


if __name__=="__main__":
    raise SystemExit(main())
