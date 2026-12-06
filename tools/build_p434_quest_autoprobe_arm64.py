"""P4.34 BUILD-ONLY: append a read-only autonomous quest/release observer to exact P4.33 ARM64.

The installed P4.33 Gadget configuration is script-mode:
  {"interaction":{"type":"script","path":"libsaomd_boot.js.so","on_change":"ignore"}}

Therefore PC-side Frida listen/attach is not valid for this installed lineage. P4.34
keeps the exact P4.33 libcocos patch and appends one read-only observer to the
existing autonomous P4.20 boot script. Only libsaomd_boot.js.so may differ.

No quest/release value is replaced. No backend/save/wallet/ownership/Scout write
is introduced by this builder.
"""
import argparse, hashlib, json, zipfile
from pathlib import Path

LIB="lib/arm64-v8a/libcocos2dcpp.so"
BOOT="lib/arm64-v8a/libsaomd_boot.js.so"
GADGET="lib/arm64-v8a/libsaomd_gadget.so"
CONFIG="lib/arm64-v8a/libsaomd_gadget.config.so"
PROBE=Path(__file__).resolve().parents[1]/"client"/"p434_quest_progress_autoprobe.js"

P433_LIB_SHA="2c4a79131dc1846353c67a4cfa568e1870a11e373499f5c97c52bb9df3b17958"
P420_BOOT_SHA="f3117b3a4fc4708dbeb43fca2572b72d3f53111d0bbe01936b618b471a157a69"
GADGET_SHA="c87c53efc10a9b6f2f4259b7b962d403cac729d6ee6f6a83f679489f92671a3a"
CONFIG_SHA="130ab9bb72ab62fe821625880ffe2de891da878ccf2aefefe53f9396a2070005"
MANIFEST_SHA="0a4498c493d8efee472ab17706943fd9868a266500431735fb3f2d5955aa7074"
CONFIG_BYTES=b'{"interaction":{"type":"script","path":"libsaomd_boot.js.so","on_change":"ignore"}}'
BEGIN=b"\n\n/* === SAOMD P4.34 AUTONOMOUS QUEST PROBE BEGIN === */\n"
END=b"\n/* === SAOMD P4.34 AUTONOMOUS QUEST PROBE END === */\n"

# Exact P4.33 lineage guards.
MISSION_CLICK=0x1239858
MISSION_CLICK_BYTES=bytes.fromhex("f5030032")
MISSION_VISIBLE=0xFD5380
MISSION_VISIBLE_BYTES=bytes.fromhex("1f2003d5")
ANNOUNCE_HIDE=0xFD5110
ANNOUNCE_HIDE_BYTES=bytes.fromhex("e1031f2a")
GATE1=0x1239854
GATE1_BYTES=bytes.fromhex("d8d9ee97")
GATE2=0x1239940
GATE2_BYTES=bytes.fromhex("9dd9ee97")

def sha(data): return hashlib.sha256(data).hexdigest()

def sigentry(name):
    if not name.startswith("META-INF/"): return False
    u=name.upper()
    return u=="META-INF/MANIFEST.MF" or u.endswith((".SF",".RSA",".DSA",".EC"))

def probe_bytes():
    data=PROBE.read_bytes()
    text=data.decode("utf-8")
    required=[
        "SAOMD_P434","Interceptor.attach","quest-detail","quest-result-fetch",
        "cleared-quests-fetch","release-gate-return","hostFridaRequired:false"
    ]
    for token in required:
        if token not in text: raise ValueError("P4.34 probe missing contract token: "+token)
    forbidden=["Interceptor.replace","Memory.write","send({","rpc.exports"]
    for token in forbidden:
        if token in text: raise ValueError("P4.34 autonomous probe contains forbidden token: "+token)
    return data

def expected_boot(original):
    if sha(original)!=P420_BOOT_SHA:
        raise ValueError("Source boot is not exact P4.20 autonomous agent")
    if BEGIN in original or END in original:
        raise ValueError("P4.34 probe marker already present in source boot")
    return original+BEGIN+probe_bytes()+END

def load(path):
    with zipfile.ZipFile(path) as z:
        infos=z.infolist()
        names=[i.filename for i in infos]
        if len(names)!=len(set(names)): raise ValueError("Duplicate ZIP member")
        for name in (LIB,BOOT,GADGET,CONFIG,"AndroidManifest.xml"):
            if names.count(name)!=1: raise ValueError("Unexpected ARM64 split layout: "+name)
        data={i.filename:z.read(i) for i in infos}
    return infos,data

def validate_source(path):
    infos,data=load(path)
    if sha(data[LIB])!=P433_LIB_SHA: raise ValueError("Installed libcocos is not exact P4.33")
    if sha(data[BOOT])!=P420_BOOT_SHA: raise ValueError("Installed boot is not exact P4.20")
    if sha(data[GADGET])!=GADGET_SHA: raise ValueError("Gadget binary changed")
    if sha(data[CONFIG])!=CONFIG_SHA or data[CONFIG]!=CONFIG_BYTES:
        raise ValueError("Installed Gadget config is not exact autonomous script-mode config")
    if sha(data["AndroidManifest.xml"])!=MANIFEST_SHA: raise ValueError("Manifest changed")
    lib=data[LIB]
    for off,want,label in [
        (MISSION_CLICK,MISSION_CLICK_BYTES,"P4.33 Mission click"),
        (MISSION_VISIBLE,MISSION_VISIBLE_BYTES,"P4.31 Mission visible"),
        (ANNOUNCE_HIDE,ANNOUNCE_HIDE_BYTES,"P4.32 Announce hidden"),
        (GATE1,GATE1_BYTES,"Mission gate 1"),
        (GATE2,GATE2_BYTES,"Mission gate 2"),
    ]:
        if lib[off:off+4]!=want: raise ValueError(label+" bytes mismatch")
    return infos,data

def verify(source,candidate,allow_signatures):
    _,old=load(source)
    expected=expected_boot(old[BOOT])
    with zipfile.ZipFile(candidate) as z:
        if z.testzip() is not None: raise ValueError("Candidate ZIP integrity failure")
        names=z.namelist()
        if len(names)!=len(set(names)): raise ValueError("Duplicate candidate ZIP member")
        newboot=z.read(BOOT)
        if newboot!=expected: raise ValueError("Candidate boot is not exact P4.20 + P4.34 autonomous probe")
        if sha(z.read(LIB))!=P433_LIB_SHA: raise ValueError("Candidate changed P4.33 libcocos")
        if z.read(CONFIG)!=CONFIG_BYTES or sha(z.read(CONFIG))!=CONFIG_SHA:
            raise ValueError("Candidate changed script-mode Gadget config")
        if sha(z.read(GADGET))!=GADGET_SHA: raise ValueError("Candidate changed Gadget")
        for name,value in old.items():
            if sigentry(name) or name==BOOT: continue
            if name not in names or z.read(name)!=value:
                raise ValueError("Non-boot payload changed: "+name)
        if not allow_signatures and any(sigentry(n) for n in names):
            raise ValueError("Unsigned candidate retained signature metadata")
    return {
        "scope":"p434-autonomous-quest-probe-arm64",
        "sourceArm64Sha256":sha(Path(source).read_bytes()),
        "sourceLibcocosSha256":P433_LIB_SHA,
        "sourceBootSha256":P420_BOOT_SHA,
        "probeSha256":sha(probe_bytes()),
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
        "nativeSaveModified":False,
        "walletModified":False,
        "ownershipModified":False,
        "scoutModified":False,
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
    if a.report: Path(a.report).write_text(json.dumps(result,indent=2)+"\n",encoding="utf-8")
    print(json.dumps(result,indent=2))
