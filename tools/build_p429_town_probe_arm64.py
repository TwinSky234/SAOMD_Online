"""P4.29 BUILD-ONLY: append the read-only Town probe to exact P4.20 ARM64.

Only lib/arm64-v8a/libsaomd_boot.js.so may change. libcocos2dcpp,
Frida Gadget, Gadget config and binary AndroidManifest remain byte-identical.
The current signed P4.20 APK is an input; output is UNSIGNED and cannot be
installed until the guarded Windows preparation/signing flow validates it.
"""
import argparse, hashlib, json, zipfile
from pathlib import Path

SOURCE_ARM64_SHA256="c0b72d4102cbe94f50932e6af3a3a08f4bf1e4888801aa4566662baeb6f51fca"
SOURCE_BOOT_SHA256="f3117b3a4fc4708dbeb43fca2572b72d3f53111d0bbe01936b618b471a157a69"
BOOT="lib/arm64-v8a/libsaomd_boot.js.so"
EXPECTED_PAYLOAD={
 "AndroidManifest.xml":"0a4498c493d8efee472ab17706943fd9868a266500431735fb3f2d5955aa7074",
 "lib/arm64-v8a/libcocos2dcpp.so":"71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952",
 "lib/arm64-v8a/libsaomd_gadget.so":"c87c53efc10a9b6f2f4259b7b962d403cac729d6ee6f6a83f679489f92671a3a",
 "lib/arm64-v8a/libsaomd_gadget.config.so":"130ab9bb72ab62fe821625880ffe2de891da878ccf2aefefe53f9396a2070005",
 BOOT:SOURCE_BOOT_SHA256,
}
PROBE_MARKERS=(
 "SAOMDP429TownProbe","SAOMD_TOWN_P429",
 "town-shop-visibility-check","town-mission-visibility-check",
 "town-mission-followup-check","town-banner-widget-init",
 "readOnly:true",
)
FORBIDDEN_PROBE=(
 "retval.replace","Interceptor.replace","Memory.patchCode",
 "this.context",".writePointer(", ".writeU32(", ".writeS32(",
 "confirmedDrawFromNative","/v1/gacha/draw",
)

def sha_bytes(data): return hashlib.sha256(data).hexdigest()
def sha_file(path): return sha_bytes(Path(path).read_bytes())

def signature_entry(name):
    if not name.startswith("META-INF/"): return False
    u=name.upper()
    return u=="META-INF/MANIFEST.MF" or u.endswith((".SF",".RSA",".DSA",".EC"))

def read_probe(path):
    data=Path(path).read_bytes()
    if not data or b"\x00" in data:
        raise ValueError("P4.29 probe source missing/corrupt")
    try: text=data.decode("utf-8")
    except UnicodeDecodeError as exc: raise ValueError("P4.29 probe must be UTF-8") from exc
    missing=[m for m in PROBE_MARKERS if m not in text]
    if missing: raise ValueError("P4.29 probe missing marker(s): "+", ".join(missing))
    bad=[m for m in FORBIDDEN_PROBE if m in text]
    if bad: raise ValueError("P4.29 probe contains mutation/charge primitive: "+", ".join(bad))
    return data

def expected_boot(source_boot,probe):
    return source_boot+b"\n\n/* --- P4.29 READ-ONLY TOWN PROBE APPEND --- */\n"+probe+b"\n"

def source_members(source):
    with zipfile.ZipFile(source) as z:
        infos=z.infolist()
        names=[x.filename for x in infos]
        if len(names)!=len(set(names)) or names.count(BOOT)!=1:
            raise ValueError("Unexpected P4.20 ARM64 ZIP layout")
        members={i.filename:z.read(i) for i in infos}
    return infos,members

def validate_source(source, *, test_fixture=False):
    source=Path(source)
    raw=source.read_bytes()
    if not test_fixture and sha_bytes(raw)!=SOURCE_ARM64_SHA256:
        raise ValueError("Installed/source ARM64 is not exact P4.20 predecessor")
    infos,members=source_members(source)
    if not test_fixture:
        for name,expected in EXPECTED_PAYLOAD.items():
            if name not in members or sha_bytes(members[name])!=expected:
                raise ValueError("Pinned P4.20 payload changed: "+name)
    return infos,members,raw

def build(source,probe,output,*,test_fixture=False):
    source=Path(source); output=Path(output)
    if output.exists(): raise ValueError("Output exists; refusing overwrite")
    probe_bytes=read_probe(probe)
    infos,members,raw=validate_source(source,test_fixture=test_fixture)
    new_boot=expected_boot(members[BOOT],probe_bytes)
    with zipfile.ZipFile(source) as zin, zipfile.ZipFile(output,"x") as zout:
        for info in infos:
            if signature_entry(info.filename): continue
            payload=new_boot if info.filename==BOOT else zin.read(info)
            zout.writestr(info,payload)
    verify_unsigned(source,probe,output,test_fixture=test_fixture)
    return {
      "scope":"p429-readonly-town-probe-arm64-build-only",
      "sourceArm64Sha256":sha_bytes(raw),
      "sourceBootSha256":sha_bytes(members[BOOT]),
      "probeSha256":sha_bytes(probe_bytes),
      "newBootSha256":sha_bytes(new_boot),
      "unsignedArm64Sha256":sha_file(output),
      "replacedOnlyBootAgentPayload":True,
      "libcocos2dcppByteIdentical":True,
      "fridaGadgetByteIdentical":True,
      "androidManifestByteIdentical":True,
      "readOnlyProbe":True,"signed":False,"installed":False,
    }

def verify_payload(source,probe,candidate,*,allow_signatures,test_fixture=False):
    _,members,_=validate_source(source,test_fixture=test_fixture)
    probe_bytes=read_probe(probe)
    exp_boot=expected_boot(members[BOOT],probe_bytes)
    with zipfile.ZipFile(candidate) as z:
        if z.testzip() is not None: raise ValueError("Candidate ZIP integrity failure")
        names=z.namelist()
        if len(names)!=len(set(names)): raise ValueError("Duplicate candidate ZIP member")
        if BOOT not in names or z.read(BOOT)!=exp_boot:
            raise ValueError("Candidate boot agent is not exact P4.20 + P4.29 probe")
        for name,old in members.items():
            if signature_entry(name): continue
            if name==BOOT: continue
            if name not in names or z.read(name)!=old:
                raise ValueError("Non-boot ARM64 payload changed: "+name)
        if not allow_signatures and any(signature_entry(n) for n in names):
            raise ValueError("Unsigned candidate retained signature metadata")
    return {
      "candidateSha256":sha_file(candidate),
      "probeSha256":sha_bytes(probe_bytes),
      "expectedBootSha256":sha_bytes(exp_boot),
      "signedCandidateAllowed":allow_signatures,
      "payloadVerified":True,
    }

def verify_unsigned(source,probe,candidate,*,test_fixture=False):
    return verify_payload(source,probe,candidate,allow_signatures=False,test_fixture=test_fixture)

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--source-arm64",required=True)
    p.add_argument("--probe",default="client/p429_town_probe.js")
    p.add_argument("--output-unsigned-arm64")
    p.add_argument("--verify-candidate")
    p.add_argument("--report")
    a=p.parse_args()
    if bool(a.output_unsigned_arm64)==bool(a.verify_candidate):
        p.error("Specify exactly one of --output-unsigned-arm64 or --verify-candidate")
    if a.output_unsigned_arm64:
        result=build(a.source_arm64,a.probe,a.output_unsigned_arm64)
    else:
        result=verify_payload(a.source_arm64,a.probe,a.verify_candidate,allow_signatures=True)
    if a.report:
        rp=Path(a.report)
        if rp.exists(): p.error("Report exists; refusing overwrite")
        rp.write_text(json.dumps(result,indent=2)+"\n",encoding="utf-8")
    print(json.dumps(result,indent=2))
