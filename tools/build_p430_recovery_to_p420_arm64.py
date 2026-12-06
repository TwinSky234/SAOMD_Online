"""P4.30 RECOVERY BUILD-ONLY: restore exact proven P4.20 boot agent.

Input must be the currently installed Town-experiment ARM64 chain whose boot
payload starts with the exact proven P4.20 agent and contains the appended
P4.29/P4.30/P4.30.1/P4.30.2 markers. Output removes ALL Town experiment
suffixes and restores the boot payload byte-for-byte to P4.20.

Only lib/arm64-v8a/libsaomd_boot.js.so may change. Original libcocos2dcpp,
Frida Gadget/config and AndroidManifest remain byte-identical.
"""
import argparse, hashlib, json, zipfile
from pathlib import Path

BOOT="lib/arm64-v8a/libsaomd_boot.js.so"
P420_SHA="f3117b3a4fc4708dbeb43fca2572b72d3f53111d0bbe01936b618b471a157a69"
FIRST_MARK=b"\n\n/* --- P4.29 READ-ONLY TOWN PROBE APPEND --- */\n"
REQUIRED_MARKERS=(
 b"/* --- P4.29 READ-ONLY TOWN PROBE APPEND --- */",
 b"/* --- P4.30 SCOPED ORIGINAL TOWN RESTORATION APPEND --- */",
 b"/* --- P4.30.1 P429-HOOK-CONFLICT HOTFIX APPEND --- */",
 b"/* --- P4.30.2 VISIBILITY-ONLY SAFE RECOVERY APPEND --- */",
)
IMMUTABLE={
 "AndroidManifest.xml":"0a4498c493d8efee472ab17706943fd9868a266500431735fb3f2d5955aa7074",
 "lib/arm64-v8a/libcocos2dcpp.so":"71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952",
 "lib/arm64-v8a/libsaomd_gadget.so":"c87c53efc10a9b6f2f4259b7b962d403cac729d6ee6f6a83f679489f92671a3a",
 "lib/arm64-v8a/libsaomd_gadget.config.so":"130ab9bb72ab62fe821625880ffe2de891da878ccf2aefefe53f9396a2070005",
}

def sha(b): return hashlib.sha256(b).hexdigest()
def sigentry(n):
    if not n.startswith("META-INF/"): return False
    u=n.upper()
    return u=="META-INF/MANIFEST.MF" or u.endswith((".SF",".RSA",".DSA",".EC"))

def load(path):
    with zipfile.ZipFile(path) as z:
        infos=z.infolist()
        names=[i.filename for i in infos]
        if len(names)!=len(set(names)) or names.count(BOOT)!=1:
            raise ValueError("Unexpected ARM64 ZIP layout")
        data={i.filename:z.read(i) for i in infos}
    return infos,data

def validate_source(path):
    raw=Path(path).read_bytes()
    infos,data=load(path)
    for n,h in IMMUTABLE.items():
        if n not in data or sha(data[n])!=h:
            raise ValueError("Immutable installed payload changed: "+n)
    boot=data[BOOT]
    for marker in REQUIRED_MARKERS:
        if marker not in boot:
            raise ValueError("Installed ARM64 missing expected Town experiment marker: "+marker.decode())
    pos=boot.find(FIRST_MARK)
    if pos<=0:
        raise ValueError("P4.29 suffix boundary not found")
    prefix=boot[:pos]
    if sha(prefix)!=P420_SHA:
        raise ValueError("Town-experiment prefix is not exact proven P4.20 boot agent")
    return raw,infos,data,prefix

def verify(source,candidate,allow_signatures):
    _,_,old,p420=validate_source(source)
    with zipfile.ZipFile(candidate) as z:
        if z.testzip() is not None: raise ValueError("Candidate ZIP integrity failure")
        names=z.namelist()
        if len(names)!=len(set(names)): raise ValueError("Duplicate ZIP member")
        if BOOT not in names or z.read(BOOT)!=p420:
            raise ValueError("Recovery candidate boot payload is not exact P4.20")
        if sha(z.read(BOOT))!=P420_SHA:
            raise ValueError("Recovery boot SHA mismatch")
        for n,b in old.items():
            if sigentry(n) or n==BOOT: continue
            if n not in names or z.read(n)!=b:
                raise ValueError("Non-boot ARM64 payload changed: "+n)
        if not allow_signatures and any(sigentry(n) for n in names):
            raise ValueError("Unsigned candidate retained old signature metadata")
    return {
      "scope":"p430-recovery-to-exact-p420-arm64",
      "sourceArm64Sha256":sha(Path(source).read_bytes()),
      "sourceBootSha256":sha(old[BOOT]),
      "restoredBootSha256":P420_SHA,
      "candidateSha256":sha(Path(candidate).read_bytes()),
      "payloadVerified":True,
      "allTownExperimentScriptsRemoved":True,
      "libcocos2dcppByteIdentical":True,
      "gadgetByteIdentical":True,
      "manifestByteIdentical":True,
      "baseApkChanged":False,
      "walletSaveOwnershipWritesAdded":False,
    }

def build(source,out):
    out=Path(out)
    if out.exists(): raise ValueError("Output exists; refusing overwrite")
    _,infos,_,p420=validate_source(source)
    with zipfile.ZipFile(source) as zin,zipfile.ZipFile(out,"x") as zout:
        for info in infos:
            if sigentry(info.filename): continue
            payload=p420 if info.filename==BOOT else zin.read(info)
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
    r=build(a.source_arm64,a.output_unsigned) if a.output_unsigned else verify(a.source_arm64,a.verify_candidate,True)
    if a.report:
        Path(a.report).write_text(json.dumps(r,indent=2)+"\n",encoding="utf-8")
    print(json.dumps(r,indent=2))
