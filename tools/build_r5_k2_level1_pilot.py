"""R5 K2 new-account genuine protected-native Kirito Level1: REVIEW/BUILD ONLY.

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

BASE_SHA="9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b"
WORKING_K1_ARM_SHA="af6a24925b07c5b9f96c2b15cf68b87bddb06333576176c3015ca329762f5413"
WORKING_K1_AGENT_SHA="91ccd660c27e89780e3fa53aa6b401c2e98c488cbb2ea2d96e19b5488bf335e0"
CURRENT_K1_SOURCE_SHA="2dd7f867cc67b9de86215cbc9eaede5ff789607e4979bad80845289ddefd1603"
ORIGINAL_GAME_SHA="71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952"
CERT_SHA="1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953"
BASE_NAME="split-00-aligned-debugSigned-aligned-debugSigned.apk"
ARM_NAME="split-01-aligned-debugSigned-aligned-debugSigned.apk"
SCOPE="r5-k2-original-kirito-genuine-protected-level1-verified-v05a-profile"
BUNDLE_JS="tools/build_r5_k2_integrated_source.mjs"


def sha(data: bytes | Path)->str:
    h=hashlib.sha256()
    if isinstance(data,Path):
        with data.open("rb") as f:
            for chunk in iter(lambda:f.read(1024*1024),b""):h.update(chunk)
    else:h.update(data)
    return h.hexdigest()


def integrated_source(root: Path)->bytes:
    """Assemble in memory: review-only must not create a build or output file."""
    source_cmd=(
        "import {buildK2Source} from './"+BUNDLE_JS+"';"
        "process.stdout.write(buildK2Source().source);"
    )
    result=subprocess.run(
        ["node","--input-type=module","-e",source_cmd],
        cwd=root,check=True,capture_output=True
    )
    data=result.stdout
    markers=(
        b"r5-p43-authenticated-original-owned-boot",
        b"globalThis.SAOMDR5OriginalVerifierBridge=",
        b"function validateR5Snapshot(",
        b"function resolveK2SingleStarter(",
        b"globalThis.SAOMDR5K2StarterLevel=",
        b"originalLevelSet(character,authorisation.level);",
        b"originalProtectedSetterOnly:true",
        b"originalMasterLookupRva:'0xb31cf4'",
        b"readyForUserApkInstall:false"
    )
    if not 10000<=len(data)<=160000 or any(m not in data for m in markers):
        raise ValueError("K2 integrated original K1/v0.5a/protected setter source incomplete")
    forbidden=(b"Interceptor.replace(",b"Memory.patchCode(",b"Memory.protect(",
               b"pm uninstall",b"pm clear",b"/v1/gacha/draw",b"Bearer ")
    if any(v in data for v in forbidden):
        raise ValueError("K2 assembled source has unexpected native/account mutation")
    subprocess.run(["node","--check","-"],input=data,check=True,capture_output=True)
    return data


def find_original_member(apk: zipfile.ZipFile, script_path: str)->str:
    names=apk.namelist()
    if len(names)!=len(set(names)) or apk.testzip() is not None:
        raise ValueError("working signed K1 predecessor ZIP corrupt or ambiguous")
    # Gadget's source is a .js.so member, not a filename ending in .js.
    if not script_path or script_path not in names or script_path.upper().startswith("META-INF/"):
        raise ValueError("original signer SCRIPT_PATH not present in exact working K1")
    if sha(apk.read(script_path)) not in (WORKING_K1_AGENT_SHA,CURRENT_K1_SOURCE_SHA):
        raise ValueError("working/current K1 embedded native pilot source SHA mismatch")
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
        (output/"r5-k2-protected-kirito-level1-build-report.json").write_text(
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
    print("PASS: byte-pinned actual working K1 bootstrap unchanged inside integrated K2.")
    print("PASS: original v0.5a same-thread profile bridge + native protected Level setter K2 source SHA256 "+context["source_sha256"])
    if a.review_only:
        print("PASS: REVIEW ONLY; NO APK created/installed, ADB, backend, Scout or save operations.")
        return 0
    report=build_only(context,a.installed_k1_arm64.resolve(),a.output.resolve())
    print(json.dumps(report,indent=2))
    print("PASS: K2 ONE SIGNED ARM64 CANDIDATE BUILD ONLY; NO INSTALLATION.")
    return 0


if __name__=="__main__":
    raise SystemExit(main())
