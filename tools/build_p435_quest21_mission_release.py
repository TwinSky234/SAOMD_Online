"""P4.35 BUILD-ONLY: replace the installed P4.34.1 read-only observer with
Quest 2-1 -> Mission release restoration logic.

Source must be exact installed P4.34.1 lineage:
- P4.33 libcocos unchanged.
- P4.20 base boot + exactly one P4.34.1 observer block.
- autonomous script-mode Gadget config unchanged.

Output changes only libsaomd_boot.js.so. The P4.34.1 observer is removed and
P4.35 is appended to the exact P4.20 base boot.
"""
import argparse, hashlib, json, zipfile
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]
LIB="lib/arm64-v8a/libcocos2dcpp.so"
BOOT="lib/arm64-v8a/libsaomd_boot.js.so"
GADGET="lib/arm64-v8a/libsaomd_gadget.so"
CONFIG="lib/arm64-v8a/libsaomd_gadget.config.so"
OLD_PROBE=ROOT/"client"/"p4341_quest_save_context_autoprobe.js"
NEW_AGENT=ROOT/"client"/"p435_quest21_mission_release.js"

P433_LIB_SHA="2c4a79131dc1846353c67a4cfa568e1870a11e373499f5c97c52bb9df3b17958"
P420_BOOT_SHA="f3117b3a4fc4708dbeb43fca2572b72d3f53111d0bbe01936b618b471a157a69"
GADGET_SHA="c87c53efc10a9b6f2f4259b7b962d403cac729d6ee6f6a83f679489f92671a3a"
CONFIG_SHA="130ab9bb72ab62fe821625880ffe2de891da878ccf2aefefe53f9396a2070005"
MANIFEST_SHA="0a4498c493d8efee472ab17706943fd9868a266500431735fb3f2d5955aa7074"
CONFIG_BYTES=b'{"interaction":{"type":"script","path":"libsaomd_boot.js.so","on_change":"ignore"}}'

OLD_BEGIN=b"\n\n/* === SAOMD P4.34.1 QUEST-SAVE CONTEXT PROBE BEGIN === */\n"
OLD_END=b"\n/* === SAOMD P4.34.1 QUEST-SAVE CONTEXT PROBE END === */\n"
NEW_BEGIN=b"\n\n/* === SAOMD P4.35 QUEST 2-1 MISSION RELEASE BEGIN === */\n"
NEW_END=b"\n/* === SAOMD P4.35 QUEST 2-1 MISSION RELEASE END === */\n"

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

def old_probe_bytes():
    data=OLD_PROBE.read_bytes()
    text=data.decode("utf-8")
    for token in ("SAOMD_P4341","quest-save-last-stage-id","release-gate-return"):
        if token not in text: raise ValueError("P4.34.1 source probe contract missing: "+token)
    return data

def new_agent_bytes():
    data=NEW_AGENT.read_bytes()
    text=data.decode("utf-8")
    required=[
        "SAOMD_P435","QUEST_21_STAGES","100200101","100200102",
        "postSaveClearState1","releaseSetter(1,true)",
        "releaseId_1","release-presence","release-persisted"
    ]
    for token in required:
        if token not in text: raise ValueError("P4.35 agent missing contract token: "+token)
    forbidden=[
        "fetch(","XMLHttpRequest","Authorization","Bearer ",
        "walletModified:true","ownershipModified:true","scoutModified:true",
        "questListModified:true"
    ]
    for token in forbidden:
        if token in text: raise ValueError("P4.35 agent contains forbidden token: "+token)
    return data

def strip_p4341(boot):
    if boot.count(OLD_BEGIN)!=1 or boot.count(OLD_END)!=1:
        raise ValueError("Source boot must contain exactly one P4.34.1 block")
    a=boot.index(OLD_BEGIN)
    b=boot.index(OLD_END,a)+len(OLD_END)
    embedded=boot[a+len(OLD_BEGIN):b-len(OLD_END)]
    if embedded!=old_probe_bytes():
        raise ValueError("Installed P4.34.1 embedded probe differs from repository source")
    base=boot[:a]+boot[b:]
    if sha(base)!=P420_BOOT_SHA:
        raise ValueError("Stripped source boot is not exact P4.20 base")
    if NEW_BEGIN in boot or NEW_END in boot:
        raise ValueError("P4.35 marker already present")
    return base

def expected_boot(source_boot):
    base=strip_p4341(source_boot)
    return base+NEW_BEGIN+new_agent_bytes()+NEW_END

def validate_source(path):
    infos,data=load(path)
    if sha(data[LIB])!=P433_LIB_SHA: raise ValueError("Installed libcocos is not exact P4.33")
    if sha(data[GADGET])!=GADGET_SHA: raise ValueError("Gadget binary changed")
    if sha(data[CONFIG])!=CONFIG_SHA or data[CONFIG]!=CONFIG_BYTES:
        raise ValueError("Gadget config is not exact autonomous script mode")
    if sha(data["AndroidManifest.xml"])!=MANIFEST_SHA: raise ValueError("Manifest changed")
    strip_p4341(data[BOOT])
    return infos,data

def verify(source,candidate,allow_signatures):
    _,old=load(source)
    expected=expected_boot(old[BOOT])
    with zipfile.ZipFile(candidate) as z:
        if z.testzip() is not None: raise ValueError("Candidate ZIP integrity failure")
        names=z.namelist()
        if len(names)!=len(set(names)): raise ValueError("Duplicate candidate ZIP member")
        if z.read(BOOT)!=expected: raise ValueError("Candidate boot is not exact P4.20 + P4.35")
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
        "scope":"p435-quest21-mission-release-arm64",
        "sourceArm64Sha256":sha(Path(source).read_bytes()),
        "sourceLibcocosSha256":P433_LIB_SHA,
        "strippedBaseBootSha256":P420_BOOT_SHA,
        "oldProbeSha256":sha(old_probe_bytes()),
        "newAgentSha256":sha(new_agent_bytes()),
        "patchedBootSha256":sha(expected),
        "gadgetConfigSha256":CONFIG_SHA,
        "gadgetConfigMode":"script",
        "candidateSha256":sha(Path(candidate).read_bytes()),
        "payloadVerified":True,
        "changedPayloadMembers":[BOOT],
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
