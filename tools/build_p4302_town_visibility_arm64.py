"""P4.30.2 BUILD-ONLY visibility-only recovery.

Source must be the exact currently installed chain:
P4.20 + P4.29 + P4.30 + P4.30.1.
Appends P4.30.2, which disposes P4.30.1 and installs only the three
proved setVisible callsite rewrites. No promo/JNI/feature-gate hooks.
"""
import argparse, hashlib, json, zipfile
from pathlib import Path

BOOT="lib/arm64-v8a/libsaomd_boot.js.so"
P420_SHA="f3117b3a4fc4708dbeb43fca2572b72d3f53111d0bbe01936b618b471a157a69"
P429_MARK=b"\n\n/* --- P4.29 READ-ONLY TOWN PROBE APPEND --- */\n"
P430_MARK=b"\n\n/* --- P4.30 SCOPED ORIGINAL TOWN RESTORATION APPEND --- */\n"
P4301_MARK=b"\n\n/* --- P4.30.1 P429-HOOK-CONFLICT HOTFIX APPEND --- */\n"
P4302_MARK=b"\n\n/* --- P4.30.2 VISIBILITY-ONLY SAFE RECOVERY APPEND --- */\n"
IMMUTABLE={
 "AndroidManifest.xml":"0a4498c493d8efee472ab17706943fd9868a266500431735fb3f2d5955aa7074",
 "lib/arm64-v8a/libcocos2dcpp.so":"71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952",
 "lib/arm64-v8a/libsaomd_gadget.so":"c87c53efc10a9b6f2f4259b7b962d403cac729d6ee6f6a83f679489f92671a3a",
 "lib/arm64-v8a/libsaomd_gadget.config.so":"130ab9bb72ab62fe821625880ffe2de891da878ccf2aefefe53f9396a2070005",
}
REQ=(
 "SAOMDP4302TownVisibility","SAOMD_TOWN_P4302",
 "SAOMDP4301TownRestore.dispose",
 "town-shop-visible","town-announce-hidden","town-mission-visible",
 "visibilityOnly:true",
)
FORBID=(
 "releaseGate","restriction","bannerInitWidget","bannerMasterLookup",
 "flatStringCopy","stringAssign","cachedPreview","refreshPreview",
 "confirmedDrawFromNative","/v1/gacha/draw","Interceptor.replace",
 "Memory.patchCode","JNI_GetCreatedJavaVMs",
)

def sha(b): return hashlib.sha256(b).hexdigest()
def sigentry(n):
    if not n.startswith("META-INF/"): return False
    u=n.upper()
    return u=="META-INF/MANIFEST.MF" or u.endswith((".SF",".RSA",".DSA",".EC"))

def read_js(path):
    data=Path(path).read_bytes(); text=data.decode("utf-8")
    miss=[x for x in REQ if x not in text]
    if miss: raise ValueError("P4.30.2 missing marker(s): "+", ".join(miss))
    bad=[x for x in FORBID if x in text]
    if bad: raise ValueError("P4.30.2 contains forbidden surface: "+", ".join(bad))
    for exact in ("0xfd389c","0xfd5120","0xfd547c","0x17aeab0"):
        if exact not in text: raise ValueError("P4.30.2 missing exact visibility address "+exact)
    return data

def load(path):
    with zipfile.ZipFile(path) as z:
        infos=z.infolist(); names=[i.filename for i in infos]
        if len(names)!=len(set(names)) or names.count(BOOT)!=1:
            raise ValueError("Unexpected ARM64 ZIP layout")
        return infos,{i.filename:z.read(i) for i in infos}

def validate_source(path,p429,p430,p4301):
    raw=Path(path).read_bytes(); infos,data=load(path)
    for n,h in IMMUTABLE.items():
        if n not in data or sha(data[n])!=h: raise ValueError("Immutable payload changed: "+n)
    b429=Path(p429).read_bytes(); b430=Path(p430).read_bytes(); b4301=Path(p4301).read_bytes()
    suffix=(P429_MARK+b429+b"\n"+P430_MARK+b430+b"\n"+
            P4301_MARK+b4301+b"\n")
    boot=data[BOOT]
    if not boot.endswith(suffix): raise ValueError("Installed ARM64 is not exact P4.30.1 predecessor")
    prefix=boot[:-len(suffix)]
    if sha(prefix)!=P420_SHA: raise ValueError("P4.30.1 prefix is not exact P4.20")
    return raw,infos,data,boot

def expected_boot(old,new): return old+P4302_MARK+new+b"\n"

def verify(source,p429,p430,p4301,p4302,candidate,allow_signatures):
    _,_,old,source_boot=validate_source(source,p429,p430,p4301)
    hb=read_js(p4302); exp=expected_boot(source_boot,hb)
    with zipfile.ZipFile(candidate) as z:
        if z.testzip() is not None: raise ValueError("Candidate ZIP failure")
        names=z.namelist()
        if len(names)!=len(set(names)): raise ValueError("Duplicate ZIP member")
        if z.read(BOOT)!=exp: raise ValueError("P4.30.2 boot payload mismatch")
        for n,b in old.items():
            if sigentry(n) or n==BOOT: continue
            if n not in names or z.read(n)!=b: raise ValueError("Non-boot payload changed: "+n)
        if not allow_signatures and any(sigentry(n) for n in names):
            raise ValueError("Unsigned candidate retained signature metadata")
    return {
      "scope":"p4302-town-visibility-only-recovery",
      "sourceArm64Sha256":sha(Path(source).read_bytes()),
      "sourceBootSha256":sha(source_boot),
      "p4302SourceSha256":sha(hb),
      "newBootSha256":sha(exp),
      "candidateSha256":sha(Path(candidate).read_bytes()),
      "payloadVerified":True,
      "retiresP4301":True,
      "visibilityOnly":True,
      "promoHooksAdded":False,
      "jniAdded":False,
      "featureGateOverrideAdded":False,
      "walletSaveOwnershipWritesAdded":False,
      "libcocos2dcppByteIdentical":True,
    }

def build(source,p429,p430,p4301,p4302,out):
    out=Path(out)
    if out.exists(): raise ValueError("Output exists; refusing overwrite")
    _,infos,_,source_boot=validate_source(source,p429,p430,p4301)
    hb=read_js(p4302); new_boot=expected_boot(source_boot,hb)
    with zipfile.ZipFile(source) as zin,zipfile.ZipFile(out,"x") as zout:
        for info in infos:
            if sigentry(info.filename): continue
            zout.writestr(info,new_boot if info.filename==BOOT else zin.read(info))
    return verify(source,p429,p430,p4301,p4302,out,False)

if __name__=="__main__":
    p=argparse.ArgumentParser()
    p.add_argument("--source-arm64",required=True)
    p.add_argument("--p429",default="client/p429_town_probe.js")
    p.add_argument("--p430",default="client/p430_town_restore.js")
    p.add_argument("--p4301",default="client/p4301_town_restore_hotfix.js")
    p.add_argument("--p4302",default="client/p4302_town_visibility_only.js")
    p.add_argument("--output-unsigned")
    p.add_argument("--verify-candidate")
    p.add_argument("--report")
    a=p.parse_args()
    if bool(a.output_unsigned)==bool(a.verify_candidate):
        p.error("Specify exactly one build/verify mode")
    if a.output_unsigned:
        r=build(a.source_arm64,a.p429,a.p430,a.p4301,a.p4302,a.output_unsigned)
    else:
        r=verify(a.source_arm64,a.p429,a.p430,a.p4301,a.p4302,a.verify_candidate,True)
    if a.report: Path(a.report).write_text(json.dumps(r,indent=2)+"\n",encoding="utf-8")
    print(json.dumps(r,indent=2))
