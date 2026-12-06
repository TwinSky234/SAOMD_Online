"""P4.35.2 BUILD-ONLY fingerprint repair.

P4.35.1 corrected the DD48A4 guard but retained a second typo at FC4FC0.
Device P4.35.1 rejected before installing hooks:
  expected f657bda9f44f01a9f44f02a9fd830091
  actual   f657bda9f44f01a9fd7b02a9fd830091

P4.35.2 accepts only exact installed P4.35.1, strips that block back to exact
P4.20 boot, and appends the corrected P4.35.2 agent. Only boot JS may differ.
"""
import argparse, hashlib, json, zipfile
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]
LIB="lib/arm64-v8a/libcocos2dcpp.so"
BOOT="lib/arm64-v8a/libsaomd_boot.js.so"
GADGET="lib/arm64-v8a/libsaomd_gadget.so"
CONFIG="lib/arm64-v8a/libsaomd_gadget.config.so"
OLD_AGENT=ROOT/"client"/"p4351_quest21_mission_release.js"
NEW_AGENT=ROOT/"client"/"p4352_quest21_mission_release.js"

P433_LIB_SHA="2c4a79131dc1846353c67a4cfa568e1870a11e373499f5c97c52bb9df3b17958"
P420_BOOT_SHA="f3117b3a4fc4708dbeb43fca2572b72d3f53111d0bbe01936b618b471a157a69"
GADGET_SHA="c87c53efc10a9b6f2f4259b7b962d403cac729d6ee6f6a83f679489f92671a3a"
CONFIG_SHA="130ab9bb72ab62fe821625880ffe2de891da878ccf2aefefe53f9396a2070005"
MANIFEST_SHA="0a4498c493d8efee472ab17706943fd9868a266500431735fb3f2d5955aa7074"
CONFIG_BYTES=b'{"interaction":{"type":"script","path":"libsaomd_boot.js.so","on_change":"ignore"}}'

OLD_BEGIN=b"\n\n/* === SAOMD P4.35.1 QUEST 2-1 MISSION RELEASE BEGIN === */\n"
OLD_END=b"\n/* === SAOMD P4.35.1 QUEST 2-1 MISSION RELEASE END === */\n"
NEW_BEGIN=b"\n\n/* === SAOMD P4.35.2 QUEST 2-1 MISSION RELEASE BEGIN === */\n"
NEW_END=b"\n/* === SAOMD P4.35.2 QUEST 2-1 MISSION RELEASE END === */\n"

BAD_FC4FC0=b"[0xfc4fc0,'f657bda9f44f01a9f44f02a9fd830091']"
GOOD_FC4FC0=b"[0xfc4fc0,'f657bda9f44f01a9fd7b02a9fd830091']"
GOOD_DD48A4=b"[0xdd48a4,'f657bda9f44f01a9fd7b02a9fd830091']"

def sha(data): return hashlib.sha256(data).hexdigest()

def sigentry(name):
    if not name.startswith("META-INF/"): return False
    u=name.upper()
    return u=="META-INF/MANIFEST.MF" or u.endswith((".SF",".RSA",".DSA",".EC"))

def load(path):
    with zipfile.ZipFile(path) as z:
        infos=z.infolist(); names=[i.filename for i in infos]
        if len(names)!=len(set(names)): raise ValueError("Duplicate ZIP member")
        for name in (LIB,BOOT,GADGET,CONFIG,"AndroidManifest.xml"):
            if names.count(name)!=1: raise ValueError("Unexpected ARM64 split layout: "+name)
        data={i.filename:z.read(i) for i in infos}
    return infos,data

def old_agent_bytes():
    data=OLD_AGENT.read_bytes()
    if BAD_FC4FC0 not in data or GOOD_FC4FC0 in data:
        raise ValueError("Repository P4.35.1 source does not contain the rejected FC4FC0 guard")
    if GOOD_DD48A4 not in data or b"SAOMD_P4351" not in data:
        raise ValueError("Repository P4.35.1 source contract mismatch")
    return data

def new_agent_bytes():
    data=NEW_AGENT.read_bytes()
    if GOOD_FC4FC0 not in data or BAD_FC4FC0 in data:
        raise ValueError("P4.35.2 corrected FC4FC0 guard missing")
    for token in (
        GOOD_DD48A4,b"SAOMD_P4352",b"releaseSetter(1,true)",
        b"100200101",b"100200102",b"fingerprint-audit-pass"
    ):
        if token not in data: raise ValueError("P4.35.2 contract token missing: "+token.decode())
    return data

def strip_old(boot):
    if boot.count(OLD_BEGIN)!=1 or boot.count(OLD_END)!=1:
        raise ValueError("Source boot must contain exactly one P4.35.1 block")
    a=boot.index(OLD_BEGIN)
    b=boot.index(OLD_END,a)+len(OLD_END)
    embedded=boot[a+len(OLD_BEGIN):b-len(OLD_END)]
    if embedded!=old_agent_bytes():
        raise ValueError("Installed P4.35.1 block differs from exact repository source")
    base=boot[:a]+boot[b:]
    if sha(base)!=P420_BOOT_SHA:
        raise ValueError("Stripped source boot is not exact P4.20 base")
    if NEW_BEGIN in boot or NEW_END in boot:
        raise ValueError("P4.35.2 marker already present")
    return base

def expected_boot(source_boot):
    return strip_old(source_boot)+NEW_BEGIN+new_agent_bytes()+NEW_END

def validate_source(path):
    infos,data=load(path)
    if sha(data[LIB])!=P433_LIB_SHA: raise ValueError("Installed libcocos is not exact P4.33")
    if sha(data[GADGET])!=GADGET_SHA: raise ValueError("Gadget binary changed")
    if sha(data[CONFIG])!=CONFIG_SHA or data[CONFIG]!=CONFIG_BYTES:
        raise ValueError("Gadget config is not exact autonomous script mode")
    if sha(data["AndroidManifest.xml"])!=MANIFEST_SHA: raise ValueError("Manifest changed")
    strip_old(data[BOOT])
    return infos,data

def verify(source,candidate,allow_signatures):
    _,old=load(source)
    expected=expected_boot(old[BOOT])
    with zipfile.ZipFile(candidate) as z:
        if z.testzip() is not None: raise ValueError("Candidate ZIP integrity failure")
        names=z.namelist()
        if len(names)!=len(set(names)): raise ValueError("Duplicate candidate ZIP member")
        if z.read(BOOT)!=expected: raise ValueError("Candidate boot is not exact P4.20 + P4.35.2")
        if sha(z.read(LIB))!=P433_LIB_SHA: raise ValueError("Candidate changed P4.33 libcocos")
        if z.read(CONFIG)!=CONFIG_BYTES or sha(z.read(CONFIG))!=CONFIG_SHA:
            raise ValueError("Candidate changed Gadget config")
        if sha(z.read(GADGET))!=GADGET_SHA: raise ValueError("Candidate changed Gadget")
        if sha(z.read("AndroidManifest.xml"))!=MANIFEST_SHA: raise ValueError("Candidate changed manifest")
        for name,value in old.items():
            if sigentry(name) or name==BOOT: continue
            if name not in names or z.read(name)!=value:
                raise ValueError("Non-boot payload changed: "+name)
        if not allow_signatures and any(sigentry(n) for n in names):
            raise ValueError("Unsigned candidate retained signature metadata")
    return {
        "scope":"p4352-quest21-mission-release-repair-arm64",
        "sourceArm64Sha256":sha(Path(source).read_bytes()),
        "sourceLibcocosSha256":P433_LIB_SHA,
        "strippedBaseBootSha256":P420_BOOT_SHA,
        "oldRejectedAgentSha256":sha(old_agent_bytes()),
        "correctedAgentSha256":sha(new_agent_bytes()),
        "patchedBootSha256":sha(expected),
        "gadgetConfigSha256":CONFIG_SHA,
        "gadgetConfigMode":"script",
        "candidateSha256":sha(Path(candidate).read_bytes()),
        "payloadVerified":True,
        "changedPayloadMembers":[BOOT],
        "correctedFingerprintRva":"0xFC4FC0",
        "correctedExpectedBytes":"f657bda9f44f01a9fd7b02a9fd830091",
        "libcocosChanged":False,
        "gadgetChanged":False,
        "gadgetConfigChanged":False,
        "manifestChanged":False,
        "backendWritten":False,
        "walletModified":False,
        "ownershipModified":False,
        "scoutModified":False,
        "questListModified":False,
        "nativeLocalStorageMayWriteRelease1OnProvenClear":True,
    }

def build(source,out):
    out=Path(out)
    if out.exists(): raise ValueError("Output exists; refusing overwrite")
    infos,data=validate_source(source)
    patched=expected_boot(data[BOOT])
    with zipfile.ZipFile(source) as zin,zipfile.ZipFile(out,"x") as zout:
        for info in infos:
            if sigentry(info.filename): continue
            payload=patched if info.filename==BOOT else zin.read(info)
            zout.writestr(info,payload)
    return verify(source,out,False)

if __name__=="__main__":
    p=argparse.ArgumentParser()
    p.add_argument("--source-arm64",required=True)
    p.add_argument("--output-unsigned")
    p.add_argument("--verify-candidate")
    p.add_argument("--report")
    a=p.parse_args()
    if bool(a.output_unsigned)==bool(a.verify_candidate):
        p.error("Specify exactly one build/verify mode")
    result=build(a.source_arm64,a.output_unsigned) if a.output_unsigned else verify(a.source_arm64,a.verify_candidate,True)
    if a.report:
        Path(a.report).write_text(json.dumps(result,indent=2)+"\n",encoding="utf-8")
    print(json.dumps(result,indent=2))
