"""P4.35.2 CRASH RECOVERY -> exact stable P4.34.1 autonomous observer.

P4.35.2 device log passed all byte guards but crashed before probe-ready.
The only new native execution between fingerprint-audit-pass and probe-ready is
the startup persisted-release read path. Recover first; do not keep launching
the crashing build.

Source must contain exact P4.35.2 block. Output strips it back to exact P4.20
boot and restores exact P4.34.1 observer. Only libsaomd_boot.js.so changes.
"""
import argparse, hashlib, json, zipfile
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]
LIB="lib/arm64-v8a/libcocos2dcpp.so"
BOOT="lib/arm64-v8a/libsaomd_boot.js.so"
GADGET="lib/arm64-v8a/libsaomd_gadget.so"
CONFIG="lib/arm64-v8a/libsaomd_gadget.config.so"
CRASH_AGENT=ROOT/"client"/"p4352_quest21_mission_release.js"
STABLE_AGENT=ROOT/"client"/"p4341_quest_save_context_autoprobe.js"

P433_LIB_SHA="2c4a79131dc1846353c67a4cfa568e1870a11e373499f5c97c52bb9df3b17958"
P420_BOOT_SHA="f3117b3a4fc4708dbeb43fca2572b72d3f53111d0bbe01936b618b471a157a69"
GADGET_SHA="c87c53efc10a9b6f2f4259b7b962d403cac729d6ee6f6a83f679489f92671a3a"
CONFIG_SHA="130ab9bb72ab62fe821625880ffe2de891da878ccf2aefefe53f9396a2070005"
MANIFEST_SHA="0a4498c493d8efee472ab17706943fd9868a266500431735fb3f2d5955aa7074"
CONFIG_BYTES=b'{"interaction":{"type":"script","path":"libsaomd_boot.js.so","on_change":"ignore"}}'

BAD_BEGIN=b"\n\n/* === SAOMD P4.35.2 QUEST 2-1 MISSION RELEASE BEGIN === */\n"
BAD_END=b"\n/* === SAOMD P4.35.2 QUEST 2-1 MISSION RELEASE END === */\n"
GOOD_BEGIN=b"\n\n/* === SAOMD P4.34.1 QUEST-SAVE CONTEXT PROBE BEGIN === */\n"
GOOD_END=b"\n/* === SAOMD P4.34.1 QUEST-SAVE CONTEXT PROBE END === */\n"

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

def crash_agent():
    data=CRASH_AGENT.read_bytes()
    for token in (b"SAOMD_P4352",b"fingerprint-audit-pass",b"releaseSetter(1,true)"):
        if token not in data: raise ValueError("P4.35.2 crash-source token missing")
    return data

def stable_agent():
    data=STABLE_AGENT.read_bytes()
    for token in (b"SAOMD_P4341",b"probe-ready",b"quest-save-last-stage-id"):
        if token not in data: raise ValueError("P4.34.1 stable-source token missing")
    return data

def strip_crash(boot):
    if boot.count(BAD_BEGIN)!=1 or boot.count(BAD_END)!=1:
        raise ValueError("Source boot must contain exactly one P4.35.2 block")
    a=boot.index(BAD_BEGIN)
    b=boot.index(BAD_END,a)+len(BAD_END)
    if boot[a+len(BAD_BEGIN):b-len(BAD_END)]!=crash_agent():
        raise ValueError("Installed P4.35.2 block differs from repository source")
    base=boot[:a]+boot[b:]
    if sha(base)!=P420_BOOT_SHA:
        raise ValueError("Stripped boot is not exact P4.20")
    return base

def expected_boot(source_boot):
    base=strip_crash(source_boot)
    return base+GOOD_BEGIN+stable_agent()+GOOD_END

def validate_source(path):
    infos,data=load(path)
    if sha(data[LIB])!=P433_LIB_SHA: raise ValueError("Installed libcocos is not exact P4.33")
    if sha(data[GADGET])!=GADGET_SHA: raise ValueError("Gadget changed")
    if sha(data[CONFIG])!=CONFIG_SHA or data[CONFIG]!=CONFIG_BYTES:
        raise ValueError("Gadget config changed")
    if sha(data["AndroidManifest.xml"])!=MANIFEST_SHA: raise ValueError("Manifest changed")
    strip_crash(data[BOOT])
    return infos,data

def verify(source,candidate,allow_signatures):
    _,old=load(source); expected=expected_boot(old[BOOT])
    with zipfile.ZipFile(candidate) as z:
        if z.testzip() is not None: raise ValueError("Candidate ZIP integrity failure")
        names=z.namelist()
        if len(names)!=len(set(names)): raise ValueError("Duplicate candidate ZIP member")
        if z.read(BOOT)!=expected: raise ValueError("Recovery boot is not exact P4.20 + P4.34.1")
        if sha(z.read(LIB))!=P433_LIB_SHA: raise ValueError("Recovery changed P4.33 libcocos")
        if sha(z.read(GADGET))!=GADGET_SHA: raise ValueError("Recovery changed Gadget")
        if z.read(CONFIG)!=CONFIG_BYTES or sha(z.read(CONFIG))!=CONFIG_SHA: raise ValueError("Recovery changed Gadget config")
        if sha(z.read("AndroidManifest.xml"))!=MANIFEST_SHA: raise ValueError("Recovery changed manifest")
        for name,value in old.items():
            if sigentry(name) or name==BOOT: continue
            if name not in names or z.read(name)!=value: raise ValueError("Non-boot payload changed: "+name)
        if not allow_signatures and any(sigentry(n) for n in names): raise ValueError("Unsigned candidate retained signature metadata")
    return {
      "scope":"p4352-crash-recovery-to-p4341-arm64",
      "sourceArm64Sha256":sha(Path(source).read_bytes()),
      "sourceLibcocosSha256":P433_LIB_SHA,
      "strippedBaseBootSha256":P420_BOOT_SHA,
      "crashAgentSha256":sha(crash_agent()),
      "stableAgentSha256":sha(stable_agent()),
      "recoveredBootSha256":sha(expected),
      "candidateSha256":sha(Path(candidate).read_bytes()),
      "payloadVerified":True,
      "changedPayloadMembers":[BOOT],
      "libcocosChanged":False,"gadgetChanged":False,"gadgetConfigChanged":False,"manifestChanged":False,
      "backendWritten":False,"nativeSaveModified":False,"walletModified":False,"ownershipModified":False,"scoutModified":False,
    }

def build(source,out):
    out=Path(out)
    if out.exists(): raise ValueError("Output exists; refusing overwrite")
    infos,data=validate_source(source); patched=expected_boot(data[BOOT])
    with zipfile.ZipFile(source) as zin,zipfile.ZipFile(out,"x") as zout:
        for info in infos:
            if sigentry(info.filename): continue
            zout.writestr(info,patched if info.filename==BOOT else zin.read(info))
    return verify(source,out,False)

if __name__=="__main__":
    p=argparse.ArgumentParser()
    p.add_argument("--source-arm64",required=True)
    p.add_argument("--output-unsigned")
    p.add_argument("--verify-candidate")
    p.add_argument("--report")
    a=p.parse_args()
    if bool(a.output_unsigned)==bool(a.verify_candidate): p.error("Specify exactly one build/verify mode")
    result=build(a.source_arm64,a.output_unsigned) if a.output_unsigned else verify(a.source_arm64,a.verify_candidate,True)
    if a.report: Path(a.report).write_text(json.dumps(result,indent=2)+"\n",encoding="utf-8")
    print(json.dumps(result,indent=2))
