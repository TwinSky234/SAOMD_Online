#!/usr/bin/env python3
"""P4.26 BASE-only candidate builder/verifier.

Replaces ONLY classes2.dex inside the exact installed P4.11 BASE payload.
All other non-signature ZIP members remain byte-identical. No device writes.
"""
from __future__ import annotations
import argparse, hashlib, json, zipfile
from pathlib import Path

SOURCE_BASE_SHA256="b481475e97610e983f9c2a69a89859d0e599b0827df51f0ac616f6198ddf96f2"
NEW_DEX_SHA256="2969cc548f0de5517b2d9f453a7cdb76f4605871f76aaca33b5ee0ba2c4b33f6"
DEX_NAME="classes2.dex"

def sha_bytes(data:bytes)->str:
    return hashlib.sha256(data).hexdigest()

def sha_file(path:Path)->str:
    h=hashlib.sha256()
    with path.open('rb') as f:
        for chunk in iter(lambda:f.read(1024*1024),b''): h.update(chunk)
    return h.hexdigest()

def signature_entry(name:str)->bool:
    if not name.startswith('META-INF/'): return False
    u=name.upper()
    return u=='META-INF/MANIFEST.MF' or u.endswith(('.SF','.RSA','.DSA','.EC'))

def member_hashes(path:Path):
    with zipfile.ZipFile(path) as z:
        if z.testzip() is not None: raise ValueError('ZIP integrity failure: '+str(path))
        names=z.namelist()
        if len(names)!=len(set(names)): raise ValueError('Duplicate ZIP member: '+str(path))
        return {n:sha_bytes(z.read(n)) for n in names}

def build(source:Path,dex:Path,out:Path):
    if sha_file(source)!=SOURCE_BASE_SHA256:
        raise ValueError('Source BASE is not exact installed P4.11 BASE')
    if sha_file(dex)!=NEW_DEX_SHA256:
        raise ValueError('P4.26 classes2.dex hash mismatch')
    if out.exists(): raise FileExistsError('Refusing to overwrite candidate')
    with zipfile.ZipFile(source) as src:
        names=src.namelist()
        if names.count('classes.dex')!=1 or names.count(DEX_NAME)!=1:
            raise ValueError('Expected exact BASE DEX layout')
        with zipfile.ZipFile(out,'x') as dst:
            for info in src.infolist():
                if signature_entry(info.filename):
                    continue
                payload=dex.read_bytes() if info.filename==DEX_NAME else src.read(info.filename)
                dst.writestr(info,payload)
    verify_payload(source,out,dex,allow_signatures=False)

def verify_payload(source:Path,candidate:Path,dex:Path,allow_signatures:bool=True):
    source_members=member_hashes(source)
    candidate_members=member_hashes(candidate)
    source_non={n:h for n,h in source_members.items() if not signature_entry(n)}
    candidate_non={n:h for n,h in candidate_members.items() if not signature_entry(n)}
    if set(source_non)!=set(candidate_non):
        raise ValueError('Candidate changed non-signature member names')
    if candidate_non.get(DEX_NAME)!=sha_file(dex):
        raise ValueError('Candidate does not contain exact P4.26 classes2.dex')
    for name,old in source_non.items():
        if name==DEX_NAME: continue
        if candidate_non.get(name)!=old:
            raise ValueError('Candidate mutated protected BASE member: '+name)
    if not allow_signatures and any(signature_entry(n) for n in candidate_members):
        raise ValueError('Unsigned staging candidate retained stale signatures')
    return {
        'sourceBaseSha256':sha_file(source),
        'candidateBaseSha256':sha_file(candidate),
        'classes2DexSha256':sha_file(dex),
        'protectedNonSignatureMembers':len(source_non)-1,
        'changedPayload':'classes2.dex only',
    }

def main():
    ap=argparse.ArgumentParser()
    ap.add_argument('--source-base',type=Path,required=True)
    ap.add_argument('--dex',type=Path,required=True)
    ap.add_argument('--output',type=Path)
    ap.add_argument('--verify-candidate',type=Path)
    args=ap.parse_args()
    if bool(args.output)==bool(args.verify_candidate):
        ap.error('Specify exactly one of --output or --verify-candidate')
    if args.output:
        build(args.source_base,args.dex,args.output)
        print(json.dumps(verify_payload(args.source_base,args.output,args.dex,False),indent=2))
    else:
        print(json.dumps(verify_payload(args.source_base,args.verify_candidate,args.dex,True),indent=2))

if __name__=='__main__': main()