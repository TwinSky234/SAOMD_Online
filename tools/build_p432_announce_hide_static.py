"""P4.32 BUILD-ONLY: hide offline Announce from exact P4.31 ARM64.

Changes exactly ONE 4-byte instruction in lib/arm64-v8a/libcocos2dcpp.so:
  RVA/file offset 0xFD5110
  original: 0x320003E1  mov w1,#1     (setVisible(true))
  patched : 0x2A1F03E1  mov w1,wzr   (setVisible(false))

The following original call remains untouched:
  0xFD5118: mov x0,x26
  0xFD511C: blr x8

P4.31 Mission visibility at 0xFD5380 must already be NOP and is preserved.
No runtime hook is added. Shop, Town promo, Mission click routing, Scout,
wallet, ownership, save and P4.20 boot JS remain unchanged.
"""
import argparse, hashlib, json, zipfile
from pathlib import Path

LIB="lib/arm64-v8a/libcocos2dcpp.so"
BOOT="lib/arm64-v8a/libsaomd_boot.js.so"
ANNOUNCE_OFFSET=0xFD5110
ANNOUNCE_OLD=bytes.fromhex("e1030032")
ANNOUNCE_NEW=bytes.fromhex("e1031f2a")
MISSION_OFFSET=0xFD5380
MISSION_P431=bytes.fromhex("1f2003d5")
P431_LIB_SHA="32b6fd3f2251ff89b550bf33fea797a224a2200a5809e7f27f7b3ae7ca52a47f"
P420_BOOT_SHA="f3117b3a4fc4708dbeb43fca2572b72d3f53111d0bbe01936b618b471a157a69"
IMMUTABLE={
 "AndroidManifest.xml":"0a4498c493d8efee472ab17706943fd9868a266500431735fb3f2d5955aa7074",
 "lib/arm64-v8a/libsaomd_gadget.so":"c87c53efc10a9b6f2f4259b7b962d403cac729d6ee6f6a83f679489f92671a3a",
 "lib/arm64-v8a/libsaomd_gadget.config.so":"130ab9bb72ab62fe821625880ffe2de891da878ccf2aefefe53f9396a2070005",
 BOOT:P420_BOOT_SHA,
}
# Exact raw bytes supplied by the read-only installed P4.31 inspector:
# FD5108 ldr x8,[x26]
# FD510C ldr x8,[x8,#...]
# FD5110 mov w1,#1               <- patch only this
# FD5114 mov w24,#1              <- preserve
# FD5118 mov x0,x26              <- preserve
# FD511C blr x8                  <- preserve
ANNOUNCE_CONTEXT_BEFORE=bytes.fromhex("480340f908b140f9")
ANNOUNCE_CONTEXT_AFTER=bytes.fromhex("f8030032e0031aaa00013fd6")
MISSION_CONTEXT=MISSION_P431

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
    if sha(data[LIB])!=P431_LIB_SHA:
        raise ValueError("Installed libcocos2dcpp is not exact P4.31 Mission-visible source")
    for name,expected in IMMUTABLE.items():
        if name not in data or sha(data[name])!=expected:
            raise ValueError("P4.31 immutable payload mismatch: "+name)
    lib=data[LIB]
    if lib[MISSION_OFFSET:MISSION_OFFSET+4]!=MISSION_P431:
        raise ValueError("P4.31 Mission visibility instruction is not preserved")
    if lib[ANNOUNCE_OFFSET:ANNOUNCE_OFFSET+4]!=ANNOUNCE_OLD:
        raise ValueError("Announce setVisible(true) argument instruction mismatch")
    if lib[ANNOUNCE_OFFSET-len(ANNOUNCE_CONTEXT_BEFORE):ANNOUNCE_OFFSET]!=ANNOUNCE_CONTEXT_BEFORE:
        raise ValueError("Announce preceding context mismatch")
    if lib[ANNOUNCE_OFFSET+4:ANNOUNCE_OFFSET+4+len(ANNOUNCE_CONTEXT_AFTER)]!=ANNOUNCE_CONTEXT_AFTER:
        raise ValueError("Announce following context mismatch")
    return raw,infos,data

def patch_lib(lib):
    expected=bytearray(lib)
    expected[ANNOUNCE_OFFSET:ANNOUNCE_OFFSET+4]=ANNOUNCE_NEW
    out=bytes(expected)
    # Verify semantic patch scope by reconstructing the exact expected binary.
    # OLD e1 03 00 32 -> NEW e1 03 1f 2a changes only two byte values,
    # even though the patched ARM64 instruction field is exactly 4 bytes wide.
    if out[:ANNOUNCE_OFFSET]!=lib[:ANNOUNCE_OFFSET] or \
       out[ANNOUNCE_OFFSET+4:]!=lib[ANNOUNCE_OFFSET+4:]:
        raise ValueError("Patch changed bytes outside exact 4-byte Announce instruction field")
    if out[ANNOUNCE_OFFSET:ANNOUNCE_OFFSET+4]!=ANNOUNCE_NEW:
        raise ValueError("Announce instruction replacement failed")
    if out[MISSION_OFFSET:MISSION_OFFSET+4]!=MISSION_P431:
        raise ValueError("P4.31 Mission patch changed")
    return out

def verify(source,candidate,allow_signatures,expected_patched_sha=None):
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
        new_sha=sha(newlib)
        if expected_patched_sha and new_sha!=expected_patched_sha:
            raise ValueError("Candidate patched libcocos SHA mismatch")
        if newlib[ANNOUNCE_OFFSET:ANNOUNCE_OFFSET+4]!=ANNOUNCE_NEW:
            raise ValueError("Candidate Announce instruction mismatch")
        if newlib[MISSION_OFFSET:MISSION_OFFSET+4]!=MISSION_P431:
            raise ValueError("Candidate lost P4.31 Mission visibility")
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
      "scope":"p432-static-announce-hide-arm64",
      "sourceArm64Sha256":sha(Path(source).read_bytes()),
      "sourceLibcocosSha256":P431_LIB_SHA,
      "patchedLibcocosSha256":new_sha,
      "p420BootSha256":P420_BOOT_SHA,
      "announcePatchOffset":ANNOUNCE_OFFSET,
      "announceOldBytes":ANNOUNCE_OLD.hex(),
      "announceNewBytes":ANNOUNCE_NEW.hex(),
      "missionPatchOffset":MISSION_OFFSET,
      "missionBytesPreserved":MISSION_P431.hex(),
      "candidateSha256":sha(Path(candidate).read_bytes()),
      "payloadVerified":True,
      "changedLibcocosBytes":4,
      "missionVisibilityPreserved":True,
      "missionClickRoutingChanged":False,
      "shopChanged":False,
      "announceHidden":True,
      "townPromoChanged":False,
      "scoutChanged":False,
      "bootAgentChanged":False,
      "walletSaveOwnershipChanged":False,
    }

def build(source,out):
    out=Path(out)
    if out.exists():
        raise ValueError("Output exists; refusing overwrite")
    _,infos,data=validate_source(source)
    patched=patch_lib(data[LIB])
    patched_sha=sha(patched)
    with zipfile.ZipFile(source) as zin,zipfile.ZipFile(out,"x") as zout:
        for info in infos:
            if sigentry(info.filename): continue
            payload=patched if info.filename==LIB else zin.read(info)
            zout.writestr(info,payload)
    return verify(source,out,False,patched_sha)

if __name__=="__main__":
    p=argparse.ArgumentParser()
    p.add_argument("--source-arm64",required=True)
    p.add_argument("--output-unsigned")
    p.add_argument("--verify-candidate")
    p.add_argument("--expected-patched-lib-sha")
    p.add_argument("--report")
    a=p.parse_args()
    if bool(a.output_unsigned)==bool(a.verify_candidate):
        p.error("Specify exactly one build/verify mode")
    result=(build(a.source_arm64,a.output_unsigned) if a.output_unsigned else
            verify(a.source_arm64,a.verify_candidate,True,a.expected_patched_lib_sha))
    if a.report:
        Path(a.report).write_text(json.dumps(result,indent=2)+"\n",encoding="utf-8")
    print(json.dumps(result,indent=2))
