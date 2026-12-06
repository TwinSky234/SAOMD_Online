"""R5 K1 test-only ARM64 signed build: ONE original Kirito in DummyDriver.

BUILD/REVIEW ONLY. Replaces exactly the embedded R4.4 Frida JavaScript in the
SIGNED (user-local) R4.4 ARM64 split. All other native/assets/split members are
preserved byte-for-byte. No adb, device, backend, game save or install action.

Run inside the previously working Windows Bridge-Test folder, which already
contains tools.build_standalone_boot (pinned signer hash) and
tools.build_standalone_v03_delta (signer_fingerprint verifier).
"""
from __future__ import annotations

import argparse
import hashlib
import json
import shutil
import subprocess
import zipfile
from pathlib import Path

BASE_SHA = "9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b"
R44_ARM_SHA = "538f2a792e7119919928d305c7a928401bcf5eceb53b2212dadbbd5dc4f3a3a1"
R44_EMBEDDED_AGENT_SHA = "9ec608fa1fa1d0460c70cf0ea6ff039fa7b009ff873adecbf8af21f9fe827866"
ORIGINAL_GAME_SHA = "71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952"
CERT_SHA = "1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953"
BASE_NAME = "split-00-aligned-debugSigned-aligned-debugSigned.apk"
ARM_NAME = "split-01-aligned-debugSigned-aligned-debugSigned.apk"
PILOT = Path("client/r5_kirito_only_dummy_bootstrap_pilot.js")
SCOPE = "r5-k1-one-original-kirito-dummydriver-original-lookup-return-test"


def sha(value: bytes | Path) -> str:
    if isinstance(value, Path):
        h = hashlib.sha256()
        with value.open("rb") as reader:
            for piece in iter(lambda: reader.read(1 << 20), b""):
                h.update(piece)
        return h.hexdigest()
    return hashlib.sha256(value).hexdigest()


def verify_agent(script: bytes) -> str:
    markers = (
        b"const VERSION='r5-p43-authenticated-original-owned-boot'",
        b"masterLookup:0x00b31cf4,sourceReturn:0x012be108",
        b"const SIZE=40330480,STARTER=11001,EXPECTED_SOURCE_ROWS=954",
        b"this.sourceMaster=scopedOriginalMasterLookup(base,args,this.returnAddress)",
        b"authenticated-original-boot-plan-ready",
        b"this.callerSp.add(0x74).writeS32(row.localId)",
        b"fallback:'proven-kirito-only'",
        b"shared-original-character-vector-read",
        b"gameApiVectorDirectlyModified:false",
    )
    banned = (
        b"Interceptor.replace(", b"Memory.patchCode(", b"Memory.protect(",
        b".writePointer(", b".writeU32(", b".writeByteArray(",
        b"pm uninstall", b"pm clear", b"adb install", b"/v1/gacha/draw",
        b"Authorization:", b"Bearer ",
    )
    if any(value not in script for value in markers) or any(value in script for value in banned) or (
        script.count(b"retval.replace(ptr(0));") != 2 or
        script.count(b"Interceptor.attach(") != 3 or
        script.count(b".writeS32(") != 1
    ):
        raise ValueError("R5 authenticated original-boot source altered/out of scope")
    return sha(script)


def find_old_script(apk: zipfile.ZipFile, script_path: str) -> str:
    """Use the *original signed builder's* exact Gadget script member, not .js.

    The embedded Frida script does not have to have a .js ZIP member suffix.
    The entire prior APK was already SHA-pinned by verify_previous; we ALSO
    compare the actual member content against the exact reviewed R4.4 agent.
    """
    names = apk.namelist()
    if len(set(names)) != len(names) or apk.testzip() is not None:
        raise ValueError("old signed R4.4 ARM64 has duplicate or damaged ZIP members")
    if not isinstance(script_path, str) or not script_path or (
        script_path not in names or script_path.upper().startswith("META-INF/")
    ):
        raise ValueError("the original signed builder's SCRIPT_PATH is absent or invalid")
    actual = sha(apk.read(script_path))
    if actual != R44_EMBEDDED_AGENT_SHA:
        raise ValueError(
            "R4.4 agent at original SCRIPT_PATH does not match the reviewed source: "
            f"actual SHA256 {actual}; expected SHA256 {R44_EMBEDDED_AGENT_SHA}"
        )
    return script_path


def verify_previous(v05a: Path, r44: Path, bundle: Path, pilot: Path):
    if v05a.name != BASE_NAME or r44.name != ARM_NAME:
        raise ValueError("only exact signed base/arm64 filenames are accepted")
    if sha(v05a) != BASE_SHA or sha(r44) != R44_ARM_SHA:
        raise ValueError("exact previously working signed v0.5a BASE/R4.4 ARM64 hash mismatch")
    try:
        from tools.build_standalone_boot import SIGNER_SHA256, SCRIPT_PATH
        from tools.build_standalone_v03_delta import signer_fingerprint
    except (ImportError, ModuleNotFoundError) as exc:
        raise ValueError("extract this source into your EXISTING Bridge-Test project (old pinned helpers required)") from exc
    if signer_fingerprint(v05a) != CERT_SHA or signer_fingerprint(r44) != CERT_SHA:
        raise ValueError("signed predecessor certificate mismatch")
    signer = bundle / "dependencies" / "signer.jar"
    if not signer.is_file() or sha(signer) != SIGNER_SHA256:
        raise ValueError("original pinned signer.jar missing or changed")
    source = pilot.read_bytes()
    agent_hash = verify_agent(source)
    subprocess.run(["node", "--check", str(pilot)], check=True, capture_output=True)
    with zipfile.ZipFile(r44) as archive:
        script_member = find_old_script(archive, SCRIPT_PATH)
        native_members = [n for n in archive.namelist()
                          if n == "lib/arm64-v8a/libcocos2dcpp.so"]
        if len(native_members) != 1 or sha(archive.read(native_members[0])) != ORIGINAL_GAME_SHA:
            raise ValueError("old signed R4.4 original game ELF missing/mismatched")
    return {
        "previous_script_member": script_member,
        "reviewed_script_path": SCRIPT_PATH,
        "agent_sha256": agent_hash,
        "new_agent": source,
        "signer": signer,
        "fingerprint": signer_fingerprint,
    }


def stage_one_script(previous: Path, dest: Path, script_name: str, agent: bytes):
    """No signature reuse. Exclude old META-INF, signer will apply original key."""
    if dest.exists():
        raise ValueError("refusing to overwrite an existing staged APK")
    verify_agent(agent)
    with zipfile.ZipFile(previous) as original, zipfile.ZipFile(
        dest, "x", compression=zipfile.ZIP_DEFLATED
    ) as staged:
        if find_old_script(original, script_name) != script_name:
            raise ValueError("previous original embedded agent path changed")
        for item in original.infolist():
            if item.filename.upper().startswith("META-INF/"):
                continue
            staged.writestr(item, agent if item.filename == script_name else
                            original.read(item.filename))
    with zipfile.ZipFile(previous) as original, zipfile.ZipFile(dest) as staged:
        if staged.testzip() is not None or staged.read(script_name) != agent:
            raise ValueError("staged candidate script roundtrip failed")
        previous_files = {n for n in original.namelist()
                          if not n.upper().startswith("META-INF/")}
        if set(staged.namelist()) != previous_files:
            raise ValueError("staged APK changed non-signature ZIP entry set")
        for name in previous_files - {script_name}:
            if original.read(name) != staged.read(name):
                raise ValueError("unexpected change to original signed ARM64 asset " + name)


def build_only(ctx: dict, previous: Path, dest_dir: Path):
    if dest_dir.exists() or not dest_dir.parent.is_dir():
        raise ValueError("choose a NEW empty build destination under an existing parent")
    if shutil.disk_usage(dest_dir.parent).free < 384 * 1024 * 1024:
        raise ValueError("reserve 384MiB free for one signed ARM64 build")
    subprocess.run(["java", "-version"], check=True, capture_output=True)
    dest_dir.mkdir()
    staged = dest_dir / "staged"
    signed = dest_dir / "signed"
    staged.mkdir()
    try:
        output = staged / "split-01-aligned-debugSigned.apk"
        stage_one_script(previous, output, ctx["previous_script_member"], ctx["new_agent"])
        subprocess.run(["java", "-jar", str(ctx["signer"]), "--apks", str(staged),
                        "--out", str(signed), "--allowResign"],
                       check=True, capture_output=True)
        outputs = sorted(signed.glob("*.apk"))
        if len(outputs) != 1 or outputs[0].name != ARM_NAME:
            raise ValueError("signer did not yield ONE expected ARM64 split")
        result = outputs[0]
        if ctx["fingerprint"](result) != CERT_SHA:
            raise ValueError("new candidate differs from installed signing identity")
        with zipfile.ZipFile(previous) as old, zipfile.ZipFile(result) as new:
            if new.testzip() is not None or new.read(ctx["previous_script_member"]) != ctx["new_agent"]:
                raise ValueError("signed output damaged or test agent absent")
            before = {n for n in old.namelist() if not n.upper().startswith("META-INF/")}
            after = {n for n in new.namelist() if not n.upper().startswith("META-INF/")}
            if after != before:
                raise ValueError("new signed ARM64 has changed non-signature member names")
            for name in before - {ctx["previous_script_member"]}:
                if old.read(name) != new.read(name):
                    raise ValueError("original native/Gadget/config/manifest unexpectedly changed: " + name)
        report = {
            "scope": SCOPE, "build": 555, "package": "com.bandainamcoent.saomdeu",
            "target_device_serial_for_later_separate_review": "127.0.0.1:5595",
            "previous_signed_base_sha256": BASE_SHA,
            "previous_signed_r44_arm64_sha256": R44_ARM_SHA,
            "signed_test_arm64_sha256": sha(result),
            "signing_certificate_sha256": CERT_SHA,
            "original_elf_sha256": ORIGINAL_GAME_SHA,
            "embedded_pilot_script_sha256": ctx["agent_sha256"],
            "embedded_member": ctx["previous_script_member"],
            "only_intended_changed_payload": "previous Frida script replaced by scoped Kirito-only DummyDriver lookup pilot",
            "starter_master_id": 11001,
            "first_stage_keeps_original_dummy_level_70": True,
            "scout_enabled": False, "charged_draws_enabled": False,
            "backend_contacted": False, "native_save_directly_edited_by_builder": False,
            "original_master_catalogue_changed": False,
            "original_game_elf_changed": False,
            "signed_build_only": True, "actually_installed": False,
            "device_verified": False, "separate_explicit_install_approval_required": True,
            "expected_ui_test": ["Town", "Party", "Member Selection", "Character Detail"],
        }
        (dest_dir / "r5-k1-kirito-only-build-report.json").write_text(
            json.dumps(report, indent=2) + "\n", encoding="utf-8"
        )
        return report
    finally:
        shutil.rmtree(staged, ignore_errors=True)


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--v05a-base", required=True, type=Path)
    p.add_argument("--r44-arm64", required=True, type=Path)
    p.add_argument("--bundle", required=True, type=Path)
    p.add_argument("--output", type=Path)
    modes = p.add_mutually_exclusive_group(required=True)
    modes.add_argument("--review-only", action="store_true")
    modes.add_argument("--build-only", action="store_true")
    a = p.parse_args(argv)
    if a.build_only and a.output is None:
        p.error("--build-only needs a NEW --output directory")
    if a.review_only and a.output is not None:
        p.error("--review-only must not write an output")
    pilot = Path(__file__).resolve().parents[1] / PILOT
    ctx = verify_previous(a.v05a_base.resolve(), a.r44_arm64.resolve(),
                          a.bundle.resolve(), pilot)
    print("PASS: exact pinned signed v0.5a BASE + actual R4.4 ARM64, original native game, Gadget container and same signing certificate.")
    print("PASS: old embedded script uniquely found:", ctx["previous_script_member"])
    print("PASS: R5 K1 scoped source validated:", ctx["agent_sha256"])
    if a.review_only:
        print("PASS: REVIEW ONLY; NO signed candidate, ADB/install, backend/game/save/roster action.")
        return 0
    report = build_only(ctx, a.r44_arm64.resolve(), a.output.resolve())
    print(json.dumps(report, indent=2))
    print("PASS: ONE signed K1 ARM64 test candidate ONLY; NO INSTALL performed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
