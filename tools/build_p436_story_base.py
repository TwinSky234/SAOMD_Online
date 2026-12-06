#!/usr/bin/env python3
"""P4.36 BASE-only builder: replace ONLY classes2.dex in exact P4.26 BASE.

The original classes.dex, AndroidManifest.xml, assets and every other
non-signature member remain byte-identical. New classes2.dex is the isolated
P4.36 Java gateway with registered main-story sync/clear support.
"""
from __future__ import annotations
import argparse,hashlib,json,zipfile
from pathlib import Path
from tools.r5_m8_gateway_dex_contract import inspect_gateway_dex

SOURCE_BASE_SHA256="a6037d61e5b3312c6426f975aaaa57ea5795a23a2d9053fcb4d406964c05cea3"
NEW_DEX_SHA256="dbff609b8237101a3a1b4afb92cc54e133464d617f33752d75b4bbf041421eed"
DEX_NAME="classes2.dex"

def sha_file(path:Path)->str:
 h=hashlib.sha256()
 with path.open("rb") as f:
  for chunk in iter(lambda:f.read(1024*1024),b""):h.update(chunk)
 return h.hexdigest()
def sha_bytes(data:bytes)->str:return hashlib.sha256(data).hexdigest()
def sig(name:str)->bool:
 if not name.startswith("META-INF/"):return False
 u=name.upper();return u=="META-INF/MANIFEST.MF" or u.endswith((".SF",".RSA",".DSA",".EC"))

def members(path:Path):
 with zipfile.ZipFile(path) as z:
  if z.testzip() is not None:raise ValueError("ZIP integrity failure")
  names=z.namelist()
  if len(names)!=len(set(names)):raise ValueError("Duplicate ZIP member")
  return {n:sha_bytes(z.read(n)) for n in names}

def validate_dex(dex:Path):
 if sha_file(dex)!=NEW_DEX_SHA256:raise ValueError("P4.36 classes2.dex SHA mismatch")
 meta=inspect_gateway_dex(dex.read_bytes())
 required={"startStoryProgressSyncFromNative","cachedStoryProgressFromNative",
           "awaitStoryProgressFromNative","submitStoryBattleClearFromNative",
           "submitStoryReadClearFromNative"}
 if not required.issubset(set(meta["methodNames"])):
  raise ValueError("P4.36 story gateway methods missing")
 return meta

def verify(source:Path,candidate:Path,dex:Path,allow_signatures=True):
 if sha_file(source)!=SOURCE_BASE_SHA256:raise ValueError("Source BASE is not exact installed P4.26")
 meta=validate_dex(dex)
 old=members(source);new=members(candidate)
 old_non={n:h for n,h in old.items() if not sig(n)}
 new_non={n:h for n,h in new.items() if not sig(n)}
 if set(old_non)!=set(new_non):raise ValueError("BASE non-signature member set changed")
 if new_non.get(DEX_NAME)!=NEW_DEX_SHA256:raise ValueError("Candidate missing exact P4.36 classes2.dex")
 changed=[]
 for name,h in old_non.items():
  if new_non.get(name)!=h:changed.append(name)
 if changed!=[DEX_NAME]:raise ValueError("Unexpected BASE payload changes: "+repr(changed))
 if not allow_signatures and any(sig(n) for n in new):
  raise ValueError("Unsigned candidate retained stale signature metadata")
 return {
  "scope":"p436-registered-main-story-base",
  "sourceBaseSha256":sha_file(source),
  "candidateBaseSha256":sha_file(candidate),
  "classes2DexSha256":NEW_DEX_SHA256,
  "gatewayClassDefinitions":meta["classDefinitions"],
  "changedPayloadMembers":[DEX_NAME],
  "originalClassesDexPreserved":True,
  "manifestChanged":False,
  "assetsChanged":False,
  "walletLogicChanged":False,
  "ownershipLogicChanged":False,
  "scoutDrawLogicChanged":False
 }

def build(source:Path,dex:Path,out:Path):
 if sha_file(source)!=SOURCE_BASE_SHA256:raise ValueError("Source BASE is not exact installed P4.26")
 validate_dex(dex)
 if out.exists():raise ValueError("Output exists; refusing overwrite")
 with zipfile.ZipFile(source) as zin,zipfile.ZipFile(out,"x") as zout:
  for info in zin.infolist():
   if sig(info.filename):continue
   zout.writestr(info,dex.read_bytes() if info.filename==DEX_NAME else zin.read(info.filename))
 return verify(source,out,dex,False)

if __name__=="__main__":
 p=argparse.ArgumentParser()
 p.add_argument("--source-base",type=Path,required=True)
 p.add_argument("--dex",type=Path,required=True)
 p.add_argument("--output-unsigned",type=Path)
 p.add_argument("--verify-candidate",type=Path)
 p.add_argument("--report",type=Path)
 a=p.parse_args()
 if bool(a.output_unsigned)==bool(a.verify_candidate):p.error("Specify exactly one build/verify mode")
 result=build(a.source_base,a.dex,a.output_unsigned) if a.output_unsigned else verify(a.source_base,a.verify_candidate,a.dex,True)
 if a.report:a.report.write_text(json.dumps(result,indent=2)+"\n",encoding="utf-8")
 print(json.dumps(result,indent=2))
