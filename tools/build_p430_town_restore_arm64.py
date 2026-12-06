"""P4.30 BUILD-ONLY: append exact scoped Town restoration to installed P4.29 ARM64.

Only lib/arm64-v8a/libsaomd_boot.js.so may change. The source must contain the
exact proven P4.20 boot prefix plus the current P4.29 read-only probe suffix.
Original libcocos2dcpp, Frida Gadget/config and AndroidManifest are immutable.
"""
import argparse, hashlib, json, zipfile
from pathlib import Path

P420_BOOT_SHA256="f3117b3a4fc4708dbeb43fca2572b72d3f53111d0bbe01936b618b471a157a69"
BOOT="lib/arm64-v8a/libsaomd_boot.js.so"
EXPECTED_PAYLOAD={
 "AndroidManifest.xml":"0a4498c493d8efee472ab17706943fd9868a266500431735fb3f2d5955aa7074",
 "lib/arm64-v8a/libcocos2dcpp.so":"71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952",
 "lib/arm64-v8a/libsaomd_gadget.so":"c87c53efc10a9b6f2f4259b7b962d403cac729d6ee6f6a83f679489f92671a3a",
 "lib/arm64-v8a/libsaomd_gadget.config.so":"130ab9bb72ab62fe821625880ffe2de891da878ccf2aefefe53f9396a2070005",
}
P429_MARK=b"\n\n/* --- P4.29 READ-ONLY TOWN PROBE APPEND --- */\n"
P430_MARK=b"\n\n/* --- P4.30 SCOPED ORIGINAL TOWN RESTORATION APPEND --- */\n"
REQUIRED=(
 "SAOMDP430TownRestore","SAOMD_TOWN_P430",
 "town-feature-gate-restored","town-shop-node-restored",
 "town-offline-announce-hidden","town-mission-node-restored",
 "town-promo-original-vector-injected","town-promo-image-routed",
 "CALL.townMissionGate","CALL.menuShopGate",
)
FORBIDDEN=(
 "Interceptor.replace","Memory.patchCode",
 "confirmedDrawFromNative","/v1/gacha/draw",
 "delete from saomd","Clear Data","pm clear",
)

def sha(data): return hashlib.sha256(data).hexdigest()
def signature_entry(name):
    if not name.startswith("META-INF/"): return False
    u=name.upper()
    return u=="META-INF/MANIFEST.MF" or u.endswith((".SF",".RSA",".DSA",".EC"))

def read_source(path):
    data=Path(path).read_bytes()
    if not data or b"\x00" in data: raise ValueError("P4.30 JS missing/corrupt")
    text=data.decode("utf-8")
    missing=[x for x in REQUIRED if x not in text]
    if missing: raise ValueError("P4.30 JS missing markers: "+", ".join(missing))
    bad=[x for x in FORBIDDEN if x in text]
    if bad: raise ValueError("P4.30 JS contains forbidden primitive: "+", ".join(bad))
    # Exact scoped mutations must remain visible in review.
    for exact in ("0xfd389c","0xfd5120","0xfd5374","0xfd547c",
                  "0x12397e0","0x1239858","0x1239944"):
        if exact not in text: raise ValueError("Missing scoped Town callsite "+exact)
    return data

def members(path):
    with zipfile.ZipFile(path) as z:
        infos=z.infolist(); names=[i.filename for i in infos]
        if len(names)!=len(set(names)) or names.count(BOOT)!=1:
            raise ValueError("Unexpected ARM64 ZIP layout")
        return infos,{i.filename:z.read(i) for i in infos}

def validate_source(path,p429_probe):
    raw=Path(path).read_bytes(); infos,data=members(path)
    for name,expected in EXPECTED_PAYLOAD.items():
        if name not in data or sha(data[name])!=expected:
            raise ValueError("Immutable P4.29 ARM64 payload changed: "+name)
    probe=Path(p429_probe).read_bytes()
    suffix=P429_MARK+probe+b"\n"
    boot=data[BOOT]
    if not boot.endswith(suffix):
        raise ValueError("Installed ARM64 does not contain exact current P4.29 probe suffix")
    prefix=boot[:-len(suffix)]
    if sha(prefix)!=P420_BOOT_SHA256:
        raise ValueError("Installed P4.29 boot prefix is not exact P4.20")
    return raw,infos,data,boot,probe

def expected_boot(source_boot,restore):
    return source_boot+P430_MARK+restore+b"\n"

def verify_payload(source,p429_probe,restore,candidate,allow_signatures):
    _,_,old,source_boot,_=validate_source(source,p429_probe)
    restore_bytes=read_source(restore)
    expected=expected_boot(source_boot,restore_bytes)
    with zipfile.ZipFile(candidate) as z:
        if z.testzip() is not None: raise ValueError("Candidate ZIP integrity failure")
        names=z.namelist()
        if len(names)!=len(set(names)): raise ValueError("Duplicate candidate ZIP entry")
        if BOOT not in names or z.read(BOOT)!=expected:
            raise ValueError("P4.30 candidate boot payload mismatch")
        for name,value in old.items():
            if signature_entry(name): continue
            if name==BOOT: continue
            if name not in names or z.read(name)!=value:
                raise ValueError("Non-boot ARM64 payload changed: "+name)
        if not allow_signatures and any(signature_entry(n) for n in names):
            raise ValueError("Unsigned build retained signature metadata")
    return {
      "scope":"p430-scoped-original-town-restore-arm64",
      "sourceArm64Sha256":sha(Path(source).read_bytes()),
      "sourceBootSha256":sha(source_boot),
      "p430SourceSha256":sha(restore_bytes),
      "newBootSha256":sha(expected),
      "candidateSha256":sha(Path(candidate).read_bytes()),
      "payloadVerified":True,
      "replacedOnlyBootAgentPayload":True,
      "libcocos2dcppByteIdentical":True,
      "gadgetByteIdentical":True,
      "manifestByteIdentical":True,
      "globalReleaseGateOverride":False,
      "overlayUiAdded":False,
      "walletSaveOwnershipWritesAdded":False,
    }

def build(source,p429_probe,restore,out):
    out=Path(out)
    if out.exists(): raise ValueError("Output exists; refusing overwrite")
    raw,infos,old,source_boot,_=validate_source(source,p429_probe)
    restore_bytes=read_source(restore)
    new_boot=expected_boot(source_boot,restore_bytes)
    with zipfile.ZipFile(source) as zin,zipfile.ZipFile(out,"x") as zout:
        for info in infos:
            if signature_entry(info.filename): continue
            payload=new_boot if info.filename==BOOT else zin.read(info)
            zout.writestr(info,payload)
    result=verify_payload(source,p429_probe,restore,out,False)
    result["sourceArm64Sha256"]=sha(raw)
    return result

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--source-arm64",required=True)
    p.add_argument("--p429-probe",default="client/p429_town_probe.js")
    p.add_argument("--p430-restore",default="client/p430_town_restore.js")
    p.add_argument("--output-unsigned-arm64")
    p.add_argument("--verify-candidate")
    p.add_argument("--report")
    a=p.parse_args()
    if bool(a.output_unsigned_arm64)==bool(a.verify_candidate):
        p.error("Specify exactly one output/verify mode")
    if a.output_unsigned_arm64:
        result=build(a.source_arm64,a.p429_probe,a.p430_restore,a.output_unsigned_arm64)
    else:
        result=verify_payload(a.source_arm64,a.p429_probe,a.p430_restore,
                              a.verify_candidate,True)
    if a.report:
        rp=Path(a.report)
        if rp.exists(): p.error("Report exists; refusing overwrite")
        rp.write_text(json.dumps(result,indent=2)+"\n",encoding="utf-8")
    print(json.dumps(result,indent=2))
