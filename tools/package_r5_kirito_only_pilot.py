"""Build ONE tiny K1 source overlay ZIP; never bundle APK/ELF/signing keys."""
from __future__ import annotations

import hashlib
import json
from pathlib import Path
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

from tools.build_r5_kirito_only_pilot import verify_agent

ROOT = Path(__file__).resolve().parents[1]
MEMBERS = (
    "client/r5_kirito_only_dummy_bootstrap_pilot.js",
    "tools/build_r5_kirito_only_pilot.py",
    "tests/test_r5_kirito_only_dummy_bootstrap_pilot.test.cjs",
    "tests/test_build_r5_kirito_only_pilot.py",
    "docs/R5_R18_KIRITO_ONLY_NATIVE_BOOT_TEST.md",
    "README-R5-K1-KiritoOnly-Test.txt",
)
OUT = ROOT / "downloads" / "SAOMD-R5-K1-KiritoOnly-Test-SOURCE.zip"


def main():
    if OUT.exists():
        raise ValueError("refusing to overwrite previous source package")
    source = (ROOT / MEMBERS[0]).read_bytes()
    pilot_sha = verify_agent(source)
    records = {}
    OUT.parent.mkdir(parents=True, exist_ok=True)
    with ZipFile(OUT, "x", compression=ZIP_DEFLATED) as archive:
        for member in MEMBERS:
            if member.endswith((".apk", ".so", ".bin", ".jar")):
                raise ValueError("NO Android/native/signing binary permitted")
            data = (ROOT / member).read_bytes()
            if not data:
                raise ValueError("empty K1 source member")
            records[member] = {
                "sha256": hashlib.sha256(data).hexdigest(), "size": len(data)
            }
            metadata = ZipInfo(member, date_time=(2026, 9, 29, 0, 0, 0))
            metadata.compress_type = ZIP_DEFLATED
            archive.writestr(metadata, data)
        manifest = {
            "scope": "R5 K1 ONLY one original Kirito boot-source pilot",
            "build": 555, "starterMasterId": 11001,
            "originalCatalogueChanged": False,
            "nativeGameElfIncluded": False, "signedApkIncluded": False,
            "signingKeyIncluded": False, "credentialIncluded": False,
            "sourcePilotSha256": pilot_sha,
            "requiresSeparateBuildAndExplicitInstallApproval": True,
            "members": records,
        }
        metadata = ZipInfo("r5-k1-source-manifest.json", date_time=(2026, 9, 29, 0, 0, 0))
        metadata.compress_type = ZIP_DEFLATED
        archive.writestr(metadata, json.dumps(manifest, indent=2) + "\n")
    with ZipFile(OUT) as archive:
        if archive.testzip() is not None or set(archive.namelist()) != (
            set(MEMBERS) | {"r5-k1-source-manifest.json"}
        ):
            raise ValueError("K1 package ZIP CRC/member mismatch")
        for name, entry in records.items():
            if hashlib.sha256(archive.read(name)).hexdigest() != entry["sha256"]:
                raise ValueError("K1 source roundtrip changed: " + name)
    print("PASS: isolated R5 K1 source-only ZIP; previous v0.5a/R4.4 unchanged")
    print(OUT, "SHA256", hashlib.sha256(OUT.read_bytes()).hexdigest())


if __name__ == "__main__":
    main()
