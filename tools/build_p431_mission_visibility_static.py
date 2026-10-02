"""P4.31 BUILD-ONLY: static Mission visibility patch from exact stable P4.20 ARM64.

This changes exactly ONE 4-byte instruction in the original
lib/arm64-v8a/libcocos2dcpp.so:
  RVA/file offset 0xFD5380
  original: 0x36000789  tbz w9,#0,0xFD5470
  patched : 0xD503201F  nop

Effect: the already-created original mission_base follows its existing
setVisible(true) path. This does NOT alter Mission click routing, Shop,
Announce, Town promo, Scout, wallet, ownership, save, or P4.20 boot JS.

Only libcocos2dcpp.so may differ, and only these four bytes.
"""
import argparse, hashlib, json, zipfile
from pathlib import Path

LIB="lib/arm64-v8a/libcocos2dcpp.so"
BOOT="lib/arm64-v8a/libsaomd_boot.js.so"
OFFSET=0xFD5380
OLD=bytes.fromhex("89070036")
NEW=bytes.fromhex("1f2003d5")
ORIGINAL_LIB_SHA="71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952"
PATCHED_LIB_SHA="32b6fd3f2251ff89b550bf33fea797a224a2200a5809e7f27f7b3ae7ca52a47f"
P420_BOOT_SHA="f3117b3a4fc4708dbeb43fca2572b72d3f53111d0bbe01936b618b471a157a69"
IMMUTABLE={
 "AndroidManifest.xml":"0a4498c493d8efee472ab17706943fd9868a266500431735fb3f2d5955aa7074",
 "lib/arm64-v8a/libsaomd_gadget.so":"c87c53efc10a9b6f2f4259b7b962d403cac729d6ee6f6a83f679489f92671a3a",
 "lib/arm64-v8a/libsaomd_gadget.config.so":"130ab9bb72ab62fe821625880ffe2de891da878ccf2aefefe53f9396a2070005",
 BOOT:P420_BOOT_SHA,
}
# Raw FILE bytes are little-endian ARM64 encodings:
#   0xF94002A8 -> a8 02 40 f9
#   0xF940B108 -> 08 b1 40 f9
#   0x12000009 -> 09 00 00 12
CONTEXT_BEFORE=bytes.fromhex("a80240f908b140f909000012")
CONTEXT_AFTER=bytes.fromhex("e10300323b000014")

def sha(data): return hashlib.sha256(data).hexdigest()
def sigentry(name):
    if not name.startswith("META-INF/"): return False
    u=name.upper()
    return u=="META-INF/MANIFEST.MF" or u.endswith((".SF",".RSA",".DSA",".EC"))

def load(path):
    with zipfile.ZipFile(path) as z:
        infos=z.infolist()
        names=[i.filename for i in infos]
        if len(names)!=len(set(names)):
            raise ValueError("Duplicate ZIP member")
        if names.count(LIB)!=1 or names.count(BOOT)!=1:
            raise ValueError("Unexpected ARM64 split layout")
        data={i.filename:z.read(i) for i in infos}
    return infos,data

def validate_source(path):
    raw=Path(path).read_bytes()
    infos,data=load(path)
    if sha(data[LIB])!=ORIGINAL_LIB_SHA:
        raise ValueError("Installed libcocos2dcpp is not exact stable build555 original")
    for name,expected in IMMUTABLE.items():
        if name not in data or sha(data[name])!=expected:
            raise ValueError("Stable P4.20 payload mismatch: "+name)
    lib=data[LIB]
    if lib[OFFSET:OFFSET+4]!=OLD:
        raise ValueError("Mission branch original bytes do not match")
    if lib[OFFSET-len(CONTEXT_BEFORE):OFFSET]!=CONTEXT_BEFORE:
        raise ValueError("Mission branch preceding context mismatch")
    if lib[OFFSET+4:OFFSET+4+len(CONTEXT_AFTER)]!=CONTEXT_AFTER:
        raise ValueError("Mission branch following context mismatch")
    return raw,infos,data

def patch_lib(lib):
    out=bytearray(lib)
    out[OFFSET:OFFSET+4]=NEW
    out=bytes(out)
    if sha(out)!=PATCHED_LIB_SHA:
        raise ValueError("Patched libcocos SHA mismatch")
    diffs=[i for i,(a,b) in enumerate(zip(lib,out)) if a!=b]
    if diffs!=list(range(OFFSET,OFFSET+4)):
        raise ValueError("Patch changed bytes outside exact 4-byte Mission instruction")
    return out

def verify(source,candidate,allow_signatures):
    _,old=load(source)
    with zipfile.ZipFile(candidate) as z:
        if z.testzip() is not None:
            raise ValueError("Candidate ZIP integrity failure")
        names=z.namelist()
        if len(names)!=len(set(names)):
            raise ValueError("Duplicate candidate ZIP member")
        if LIB not in names or BOOT not in names:
            raise ValueError("Candidate missing required ARM64 payload")
        newlib=z.read(LIB)
        if sha(newlib)!=PATCHED_LIB_SHA:
            raise ValueError("Candidate libcocos is not exact P4.31 patch")
        if newlib[OFFSET:OFFSET+4]!=NEW:
            raise ValueError("Candidate Mission instruction mismatch")
        for name,value in old.items():
            if sigentry(name): continue
            if name==LIB: continue
            if name not in names or z.read(name)!=value:
                raise ValueError("Non-libcocos payload changed: "+name)
        if sha(z.read(BOOT))!=P420_BOOT_SHA:
            raise ValueError("P4.20 boot agent changed")
        if not allow_signatures and any(sigentry(n) for n in names):
            raise ValueError("Unsigned candidate retained old signature metadata")
    return {
      "scope":"p431-static-mission-visibility-arm64",
      "sourceArm64Sha256":sha(Path(source).read_bytes()),
      "sourceLibcocosSha256":ORIGINAL_LIB_SHA,
      "patchedLibcocosSha256":PATCHED_LIB_SHA,
      "p420BootSha256":P420_BOOT_SHA,
      "patchOffset":OFFSET,
      "oldBytes":OLD.hex(),
      "newBytes":NEW.hex(),
      "candidateSha256":sha(Path(candidate).read_bytes()),
      "payloadVerified":True,
      "changedLibcocosBytes":4,
      "missionVisibilityOnly":True,
      "missionClickRoutingChanged":False,
      "shopChanged":False,
      "announceChanged":False,
      "townPromoChanged":False,
      "bootAgentChanged":False,
      "walletSaveOwnershipChanged":False,
    }

def build(source,out):
    out=Path(out)
    if out.exists():
        raise ValueError("Output exists; refusing overwrite")
    _,infos,data=validate_source(source)
    patched=patch_lib(data[LIB])
    with zipfile.ZipFile(source) as zin,zipfile.ZipFile(out,"x") as zout:
        for info in infos:
            if sigentry(info.filename): continue
            payload=patched if info.filename==LIB else zin.read(info)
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
