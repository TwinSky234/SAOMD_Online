"""P4.38 build-only read-only Town call-family probe on exact installed P4.37 ARM64."""
import argparse,hashlib,json,zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
LIB="lib/arm64-v8a/libcocos2dcpp.so";BOOT="lib/arm64-v8a/libsaomd_boot.js.so"
PROBE=ROOT/"client"/"p438_town_family_probe.js"
P433="2c4a79131dc1846353c67a4cfa568e1870a11e373499f5c97c52bb9df3b17958"
P437=b"/* === SAOMD P4.37 READ-ONLY TOWN AVATAR PROBE BEGIN === */"
BEGIN=b"\n\n/* === SAOMD P4.38 READ-ONLY TOWN FAMILY PROBE BEGIN === */\n";END=b"\n/* === SAOMD P4.38 READ-ONLY TOWN FAMILY PROBE END === */\n"
def sha(b):return hashlib.sha256(b).hexdigest()
def sig(n):return n.startswith("META-INF/") and (n.upper()=="META-INF/MANIFEST.MF" or n.upper().endswith((".SF",".RSA",".DSA",".EC")))
def load(p):
 with zipfile.ZipFile(p) as z:
  infos=z.infolist();names=[i.filename for i in infos]
  if len(names)!=len(set(names)) or names.count(BOOT)!=1 or names.count(LIB)!=1:raise ValueError("Unexpected ARM64 layout")
  return infos,{i.filename:z.read(i) for i in infos}
def probe():
 b=PROBE.read_bytes();t=b.decode()
 for x in ("SAOMD_TOWN_P438","readOnly:true","town-family-hit","OFFSETS"): 
  if x not in t:raise ValueError("Probe contract missing "+x)
 for x in ("Memory.write","writeU","Interceptor.replace","retval.replace"):
  if x in t:raise ValueError("Probe contains forbidden write primitive "+x)
 return b
def expected(boot):
 if P437 not in boot:raise ValueError("Source is not installed P4.37 lineage")
 if BEGIN in boot or END in boot:raise ValueError("P4.38 probe already present")
 return boot+BEGIN+probe()+END
def verify(source,candidate):
 _,old=load(source);_,new=load(candidate)
 if sha(old[LIB])!=P433 or new[LIB]!=old[LIB]:raise ValueError("P4.33 libcocos mismatch/change")
 exp=expected(old[BOOT])
 if new[BOOT]!=exp:raise ValueError("Candidate boot is not exact P4.37 + P4.38 probe")
 for n,v in old.items():
  if sig(n) or n==BOOT:continue
  if n not in new or new[n]!=v:raise ValueError("Non-boot payload changed: "+n)
 return {"scope":"p438-read-only-town-family","sourceArm64Sha256":sha(Path(source).read_bytes()),"sourceBootSha256":sha(old[BOOT]),"probeSha256":sha(probe()),"patchedBootSha256":sha(exp),"candidateSha256":sha(Path(candidate).read_bytes()),"changedPayloadMembers":[BOOT],"libcocosChanged":False,"readOnly":True}
def build(source,out):
 out=Path(out)
 if out.exists():raise ValueError("Output exists")
 infos,data=load(source);patched=expected(data[BOOT])
 with zipfile.ZipFile(source) as zin,zipfile.ZipFile(out,"x") as zout:
  for i in infos:
   if sig(i.filename):continue
   zout.writestr(i,patched if i.filename==BOOT else zin.read(i))
 return verify(source,out)
if __name__=="__main__":
 p=argparse.ArgumentParser();p.add_argument("--source-arm64",required=True);p.add_argument("--output-unsigned");p.add_argument("--verify-candidate");p.add_argument("--report");a=p.parse_args()
 if bool(a.output_unsigned)==bool(a.verify_candidate):p.error("Specify build or verify")
 r=build(a.source_arm64,a.output_unsigned) if a.output_unsigned else verify(a.source_arm64,a.verify_candidate)
 if a.report:Path(a.report).write_text(json.dumps(r,indent=2)+"\n")
 print(json.dumps(r,indent=2))
