"""P4.33 BUILD-ONLY: enable the original Mission button/callback path from exact P4.32 ARM64.

Static analysis of the original build555 MenuPopupUI Mission setup proves:
  0x1239854: bl  0xDEFFB4        # original feature gate, featureId=1
  0x1239858: mov w21,w0          # captures gate result
  ...
  0x1239888: and x9,x21,#1
  0x12398B4: str x9,[sp,#0x440]  # captured into Mission callback closure

The original Mission callback begins at 0x123ACD8 and reads that captured
boolean:
  0x123AD18: ldrb w8,[x19,#0x10]
  0x123AD1C: cbz  w8,0x123AD80

P4.33 preserves the original feature-gate CALL (including any side effects)
and changes only the captured result instruction:
  RVA/file offset 0x1239858
  original: 0x2A0003F5  mov w21,w0
  patched : 0x320003F5  mov w21,#1

This enables the original Mission button/callback route without modifying
the callback itself. The separate Mission follow-up gate at 0x1239940 is
left untouched.

P4.31 Mission visibility and P4.32 Announce-hide remain exact. Shop, Town
promo, Scout, wallet, ownership, save, P4.20 boot JS and all Mission callback
code remain unchanged.
"""
import argparse, hashlib, json, zipfile
from pathlib import Path

LIB="lib/arm64-v8a/libcocos2dcpp.so"
BOOT="lib/arm64-v8a/libsaomd_boot.js.so"

CLICK_OFFSET=0x1239858
CLICK_OLD=bytes.fromhex("f503002a")
CLICK_NEW=bytes.fromhex("f5030032")

GATE_CALL_OFFSET=0x1239854
GATE_CALL=bytes.fromhex("d8d9ee97")
FOLLOWUP_GATE_OFFSET=0x1239940
FOLLOWUP_GATE=bytes.fromhex("9dd9ee97")
CALLBACK_BOOL_LOAD_OFFSET=0x123AD18
CALLBACK_BOOL_LOAD=bytes.fromhex("68404039")
CALLBACK_BOOL_BRANCH_OFFSET=0x123AD1C
CALLBACK_BOOL_BRANCH=bytes.fromhex("28030034")

MISSION_VISIBLE_OFFSET=0xFD5380
MISSION_VISIBLE=bytes.fromhex("1f2003d5")
ANNOUNCE_HIDE_OFFSET=0xFD5110
ANNOUNCE_HIDE=bytes.fromhex("e1031f2a")

P432_LIB_SHA="611130e6238ee493207cded4db21687d7229f7c6ca6bd1bb313c0a30fbbf01f3"
P433_LIB_SHA="49054a7c9e46e947e4ce5cdaf2ed8015b199d325184b7f83665ce513fb41ee8b"
P420_BOOT_SHA="f3117b3a4fc4708dbeb43fca2572b72d3f53111d0bbe01936b618b471a157a69"

IMMUTABLE={
 "AndroidManifest.xml":"0a4498c493d8efee472ab17706943fd9868a266500431735fb3f2d5955aa7074",
 "lib/arm64-v8a/libsaomd_gadget.so":"c87c53efc10a9b6f2f4259b7b962d403cac729d6ee6f6a83f679489f92671a3a",
 "lib/arm64-v8a/libsaomd_gadget.config.so":"130ab9bb72ab62fe821625880ffe2de891da878ccf2aefefe53f9396a2070005",
 BOOT:P420_BOOT_SHA,
}
CONTEXT_BEFORE=bytes.fromhex("7198ee97e1030032d8d9ee97")
CONTEXT_AFTER=bytes.fromhex("4ea2e597011f001168a30391")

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
    infos,data=load(path)
    lib=data[LIB]
    if sha(lib)!=P432_LIB_SHA:
        raise ValueError("Installed libcocos2dcpp is not exact P4.32")
    for name,expected in IMMUTABLE.items():
        if name not in data or sha(data[name])!=expected:
            raise ValueError("P4.32 immutable payload mismatch: "+name)
    if lib[MISSION_VISIBLE_OFFSET:MISSION_VISIBLE_OFFSET+4]!=MISSION_VISIBLE:
        raise ValueError("P4.31 Mission visibility patch missing")
    if lib[ANNOUNCE_HIDE_OFFSET:ANNOUNCE_HIDE_OFFSET+4]!=ANNOUNCE_HIDE:
        raise ValueError("P4.32 Announce-hide patch missing")
    if lib[CLICK_OFFSET:CLICK_OFFSET+4]!=CLICK_OLD:
        raise ValueError("Mission captured gate-result instruction mismatch")
    if lib[CLICK_OFFSET-len(CONTEXT_BEFORE):CLICK_OFFSET]!=CONTEXT_BEFORE:
        raise ValueError("Mission click preceding context mismatch")
    if lib[CLICK_OFFSET+4:CLICK_OFFSET+4+len(CONTEXT_AFTER)]!=CONTEXT_AFTER:
        raise ValueError("Mission click following context mismatch")
    if lib[GATE_CALL_OFFSET:GATE_CALL_OFFSET+4]!=GATE_CALL:
        raise ValueError("Original Mission feature-gate call changed")
    if lib[FOLLOWUP_GATE_OFFSET:FOLLOWUP_GATE_OFFSET+4]!=FOLLOWUP_GATE:
        raise ValueError("Mission follow-up gate changed")
    if lib[CALLBACK_BOOL_LOAD_OFFSET:CALLBACK_BOOL_LOAD_OFFSET+4]!=CALLBACK_BOOL_LOAD:
        raise ValueError("Original Mission callback captured-bool load changed")
    if lib[CALLBACK_BOOL_BRANCH_OFFSET:CALLBACK_BOOL_BRANCH_OFFSET+4]!=CALLBACK_BOOL_BRANCH:
        raise ValueError("Original Mission callback branch changed")
    return infos,data

def patch_lib(lib):
    expected=bytearray(lib)
    expected[CLICK_OFFSET:CLICK_OFFSET+4]=CLICK_NEW
    out=bytes(expected)
    if out[:CLICK_OFFSET]!=lib[:CLICK_OFFSET] or out[CLICK_OFFSET+4:]!=lib[CLICK_OFFSET+4:]:
        raise ValueError("Patch changed bytes outside exact 4-byte Mission click instruction field")
    if out[CLICK_OFFSET:CLICK_OFFSET+4]!=CLICK_NEW:
        raise ValueError("Mission click instruction replacement failed")
    if sha(out)!=P433_LIB_SHA:
        raise ValueError("P4.33 patched libcocos SHA mismatch")
    for off,val,label in [
        (GATE_CALL_OFFSET,GATE_CALL,"Mission feature-gate call"),
        (FOLLOWUP_GATE_OFFSET,FOLLOWUP_GATE,"Mission follow-up gate"),
        (CALLBACK_BOOL_LOAD_OFFSET,CALLBACK_BOOL_LOAD,"Mission callback bool load"),
        (CALLBACK_BOOL_BRANCH_OFFSET,CALLBACK_BOOL_BRANCH,"Mission callback bool branch"),
        (MISSION_VISIBLE_OFFSET,MISSION_VISIBLE,"P4.31 Mission visibility"),
        (ANNOUNCE_HIDE_OFFSET,ANNOUNCE_HIDE,"P4.32 Announce hide"),
    ]:
        if out[off:off+4]!=val:
            raise ValueError(label+" changed")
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
        if sha(newlib)!=P433_LIB_SHA:
            raise ValueError("Candidate libcocos is not exact P4.33 patch")
        if newlib[CLICK_OFFSET:CLICK_OFFSET+4]!=CLICK_NEW:
            raise ValueError("Candidate Mission click instruction mismatch")
        for off,val,label in [
            (GATE_CALL_OFFSET,GATE_CALL,"Mission feature-gate call"),
            (FOLLOWUP_GATE_OFFSET,FOLLOWUP_GATE,"Mission follow-up gate"),
            (CALLBACK_BOOL_LOAD_OFFSET,CALLBACK_BOOL_LOAD,"Mission callback bool load"),
            (CALLBACK_BOOL_BRANCH_OFFSET,CALLBACK_BOOL_BRANCH,"Mission callback bool branch"),
            (MISSION_VISIBLE_OFFSET,MISSION_VISIBLE,"P4.31 Mission visibility"),
            (ANNOUNCE_HIDE_OFFSET,ANNOUNCE_HIDE,"P4.32 Announce hide"),
        ]:
            if newlib[off:off+4]!=val:
                raise ValueError(label+" changed")
        for name,value in old.items():
            if sigentry(name) or name==LIB: continue
            if name not in names or z.read(name)!=value:
                raise ValueError("Non-libcocos payload changed: "+name)
        if sha(z.read(BOOT))!=P420_BOOT_SHA:
            raise ValueError("P4.20 boot agent changed")
        if not allow_signatures and any(sigentry(n) for n in names):
            raise ValueError("Unsigned candidate retained old signature metadata")
    return {
      "scope":"p433-static-mission-click-arm64",
      "sourceArm64Sha256":sha(Path(source).read_bytes()),
      "sourceLibcocosSha256":P432_LIB_SHA,
      "patchedLibcocosSha256":P433_LIB_SHA,
      "p420BootSha256":P420_BOOT_SHA,
      "patchOffset":CLICK_OFFSET,
      "oldBytes":CLICK_OLD.hex(),
      "newBytes":CLICK_NEW.hex(),
      "featureGateCallPreserved":True,
      "followupGatePreserved":True,
      "missionCallbackCodeChanged":False,
      "missionVisibilityPreserved":True,
      "announceHiddenPreserved":True,
      "shopChanged":False,
      "townPromoChanged":False,
      "scoutChanged":False,
      "walletSaveOwnershipChanged":False,
      "candidateSha256":sha(Path(candidate).read_bytes()),
      "payloadVerified":True,
      "changedInstructionFields":1,
    }

def build(source,out):
    out=Path(out)
    if out.exists():
        raise ValueError("Output exists; refusing overwrite")
    infos,data=validate_source(source)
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
