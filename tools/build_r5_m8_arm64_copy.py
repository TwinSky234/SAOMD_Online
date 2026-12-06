"""BUILD-ONLY: prepare M8 ARM64 from the exact Android-proven R5 split.

The only payload member this tool may replace is:
  lib/arm64-v8a/libsaomd_boot.js.so

The original libcocos2dcpp, Frida Gadget 17.18, Gadget config and binary
AndroidManifest must remain byte-identical. Existing signatures are removed
because repacking invalidates them. Output is deliberately UNSIGNED and must
not be installed until the paired BASE is separately assembled, both APKs are
signed with the pinned signer/certificate, and the user's installed split set
passes the one-install preflight.
"""
import argparse
import hashlib
import json
import zipfile
from pathlib import Path

ORIGINAL_R5_ARM64_SHA256="e7145e9efb828477f6e88f9e08d3ce2ba7b54c9725a5baff922b9d1ea25a68ab"
K1_SOURCE_SHA256="9e249ea1d9de05f687241ee8d45e9d3212383b650e2fd6fbd5796ce9497f0a34"
BOOT="lib/arm64-v8a/libsaomd_boot.js.so"
EXPECTED_PAYLOAD={
    "AndroidManifest.xml":"0a4498c493d8efee472ab17706943fd9868a266500431735fb3f2d5955aa7074",
    "lib/arm64-v8a/libcocos2dcpp.so":"71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952",
    "lib/arm64-v8a/libsaomd_gadget.so":"c87c53efc10a9b6f2f4259b7b962d403cac729d6ee6f6a83f679489f92671a3a",
    "lib/arm64-v8a/libsaomd_gadget.config.so":"130ab9bb72ab62fe821625880ffe2de891da878ccf2aefefe53f9396a2070005",
    BOOT:"173ecf66a80711ef27724ebf8d7b3c1717b67eb2e6574a558c53d17f449a18c6",
}

def sha(data):
    return hashlib.sha256(data).hexdigest()

def signature_entry(name):
    if not name.startswith("META-INF/"):
        return False
    upper=name.upper()
    return upper=="META-INF/MANIFEST.MF" or upper.endswith((".SF",".RSA",".DSA",".EC"))

def validate_agent(agent,k1_source):
    if not agent or agent.startswith("📦".encode("utf-8")):
        raise ValueError("M8 boot agent must be raw Frida JavaScript, never VFS")
    if sha(k1_source)!=K1_SOURCE_SHA256 or not agent.startswith(k1_source):
        raise ValueError("Pinned Android-proven K1 byte prefix changed")
    text=agent.decode("utf-8")
    required=(
        "SAOMDM8ScoutInstaller",
        "SAOMDR5RegisteredScoutMode=true",
        "requestAsync('init'",
        "requestAsync('draw'",
        "acknowledgeAfterOriginalNativeReadbackAsync",
        "Gateway.submitAckAsync(",
        "SAOMDR5ScoutNativeReadbackConsumer",
        "one-time-extra-dex-with-live-catalogue",
        "original-scout-default-list-installed-server-charged-switch",
    )
    missing=[marker for marker in required if marker not in text]
    if missing:
        raise ValueError("M8 raw agent missing reviewed marker(s): "+", ".join(missing))
    forbidden=("SAOMDPrivateBackendToken","merge-local","frida-compiled-vfs-entry.mjs")
    hit=[marker for marker in forbidden if marker in text]
    if hit:
        raise ValueError("M8 raw agent contains forbidden legacy/secret marker: "+", ".join(hit))

def prepare_copy(original_arm64,new_agent,k1_source,destination,*,test_fixture=False):
    original_arm64=Path(original_arm64)
    new_agent=Path(new_agent)
    k1_source=Path(k1_source)
    destination=Path(destination)
    if destination.exists():
        raise ValueError("Output already exists. Never overwrite an APK/candidate")
    raw=original_arm64.read_bytes()
    if not test_fixture and sha(raw)!=ORIGINAL_R5_ARM64_SHA256:
        raise ValueError("Android-proven R5 ARM64 SHA mismatch")
    agent=new_agent.read_bytes()
    k1=k1_source.read_bytes()
    validate_agent(agent,k1)
    with zipfile.ZipFile(original_arm64) as source:
        infos=source.infolist()
        names=[info.filename for info in infos]
        if len(names)!=len(set(names)) or names.count(BOOT)!=1:
            raise ValueError("Unexpected ARM64 ZIP layout or duplicate boot agent")
        original_members={info.filename:sha(source.read(info)) for info in infos}
        if not test_fixture:
            for name,expected in EXPECTED_PAYLOAD.items():
                if name not in original_members or original_members[name]!=expected:
                    raise ValueError("Pinned R5 ARM64 payload changed: "+name)
        with zipfile.ZipFile(destination,mode="x") as target:
            for info in infos:
                if signature_entry(info.filename):
                    continue
                payload=agent if info.filename==BOOT else source.read(info)
                target.writestr(info,payload)
    with zipfile.ZipFile(destination) as check:
        if check.testzip() is not None:
            raise ValueError("Unsigned M8 ARM64 ZIP integrity failure")
        names=set(check.namelist())
        if BOOT not in names or check.read(BOOT)!=agent:
            raise ValueError("M8 raw boot agent was not written exactly")
        for name,old_hash in original_members.items():
            if signature_entry(name):
                if name in names:
                    raise ValueError("Stale original V1 signature retained")
            elif name==BOOT:
                continue
            elif name not in names or sha(check.read(name))!=old_hash:
                raise ValueError("Non-boot ARM64 member mutated: "+name)
        expected_count=len(original_members)-sum(signature_entry(n) for n in original_members)
        if len(names)!=expected_count:
            raise ValueError("Unexpected unsigned ARM64 member count")
    return {
        "scope":"m8-build-only-android-proven-r5-arm64-boot-replacement",
        "inputAndroidProvenR5Arm64Sha256":sha(raw),
        "inputBootAgentSha256":original_members[BOOT],
        "newM8RawAgentSha256":sha(agent),
        "newUnsignedArm64Sha256":sha(destination.read_bytes()),
        "preservedAndroidManifestByteIdentical":True,
        "preservedLibcocos2dcppByteIdentical":True,
        "preservedFridaGadgetByteIdentical":True,
        "preservedGadgetConfigByteIdentical":True,
        "replacedOnlyBootAgentPayload":True,
        "offline952Imported":False,
        "signed":False,
        "installable":False,
        "deviceTouched":False,
    }

if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--original-r5-arm64",required=True)
    parser.add_argument("--new-m8-agent",required=True)
    parser.add_argument("--k1-source",default="client/r5_kirito_only_dummy_bootstrap_pilot.js")
    parser.add_argument("--output-unsigned-arm64",required=True)
    parser.add_argument("--report",required=True)
    args=parser.parse_args()
    destination=Path(args.output_unsigned_arm64)
    report=Path(args.report)
    if report.exists():
        parser.error("Report exists; do not overwrite")
    result=prepare_copy(args.original_r5_arm64,args.new_m8_agent,args.k1_source,destination)
    report.write_text(json.dumps(result,indent=2)+"\n",encoding="utf-8")
    print(json.dumps(result,indent=2))
