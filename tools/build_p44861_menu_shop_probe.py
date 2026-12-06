#!/usr/bin/env python3
import argparse, hashlib, json, zipfile
from pathlib import Path

LIB='lib/arm64-v8a/libcocos2dcpp.so'
BOOT='lib/arm64-v8a/libsaomd_boot.js.so'
GADGET='lib/arm64-v8a/libsaomd_gadget.so'
CONFIG='lib/arm64-v8a/libsaomd_gadget.config.so'
MANIFEST='AndroidManifest.xml'
EXPECTED_LIB_SHA='2c4a79131dc1846353c67a4cfa568e1870a11e373499f5c97c52bb9df3b17958'
EXPECTED_GADGET_SHA='c87c53efc10a9b6f2f4259b7b962d403cac729d6ee6f6a83f679489f92671a3a'
EXPECTED_CONFIG_SHA='130ab9bb72ab62fe821625880ffe2de891da878ccf2aefefe53f9396a2070005'
EXPECTED_MANIFEST_SHA='0a4498c493d8efee472ab17706943fd9868a266500431735fb3f2d5955aa7074'
PROBE_MARKER=b'SAOMDP44861MenuShopProbe'

def sha_bytes(b): return hashlib.sha256(b).hexdigest()
def sha_file(p):
    h=hashlib.sha256()
    with open(p,'rb') as f:
        for c in iter(lambda:f.read(1024*1024),b''): h.update(c)
    return h.hexdigest()

def is_sig(name):
    u=name.replace('\\','/').upper()
    if not u.startswith('META-INF/'): return False
    leaf=u.rsplit('/',1)[-1]
    return leaf=='MANIFEST.MF' or leaf.endswith(('.SF','.RSA','.DSA','.EC'))

def clone_info(i):
    z=zipfile.ZipInfo(i.filename,i.date_time)
    z.compress_type=i.compress_type; z.comment=i.comment; z.extra=i.extra
    z.internal_attr=i.internal_attr; z.external_attr=i.external_attr
    z.create_system=i.create_system; z.create_version=i.create_version
    z.extract_version=i.extract_version; z.flag_bits=i.flag_bits & ~0x08
    return z

def load(path):
    with zipfile.ZipFile(path) as z:
        if z.testzip() is not None: raise ValueError('Source ZIP integrity failure')
        infos=z.infolist(); names=[i.filename for i in infos]
        if len(names)!=len(set(names)): raise ValueError('Duplicate source ZIP members')
        for n in (LIB,BOOT,GADGET,CONFIG,MANIFEST):
            if names.count(n)!=1: raise ValueError('Missing/duplicate source entry '+n)
        data={i.filename:z.read(i) for i in infos}
    return infos,data

def validate_source(path):
    infos,data=load(path)
    checks={LIB:EXPECTED_LIB_SHA,GADGET:EXPECTED_GADGET_SHA,CONFIG:EXPECTED_CONFIG_SHA,MANIFEST:EXPECTED_MANIFEST_SHA}
    for n,e in checks.items():
        got=sha_bytes(data[n])
        if got!=e: raise ValueError(f'Installed P4.48.60 lineage mismatch for {n}: {got}')
    boot=data[BOOT]
    if PROBE_MARKER in boot: raise ValueError('P4.48.61 probe already present in source boot')
    try: boot.decode('utf-8')
    except UnicodeDecodeError as e: raise ValueError('Installed boot payload is not UTF-8 appendable') from e
    return infos,data

def build(source,payload,out,report):
    source=Path(source); payload=Path(payload); out=Path(out); report=Path(report)
    infos,data=validate_source(source)
    probe=payload.read_bytes()
    if PROBE_MARKER not in probe: raise ValueError('Probe payload marker missing')
    source_boot=data[BOOT]
    candidate_boot=source_boot + b'\n\n' + probe + b'\n'
    if not candidate_boot.startswith(source_boot):
        raise ValueError('Candidate boot does not preserve exact source boot prefix')
    if out.exists(): out.unlink()
    with zipfile.ZipFile(source) as zin, zipfile.ZipFile(out,'w',allowZip64=True) as zout:
        for i in infos:
            if is_sig(i.filename): continue
            payload_bytes=candidate_boot if i.filename==BOOT else zin.read(i.filename)
            zout.writestr(clone_info(i),payload_bytes)
    with zipfile.ZipFile(out) as z:
        if z.testzip() is not None: raise ValueError('Candidate ZIP integrity failure')
        if sha_bytes(z.read(LIB))!=EXPECTED_LIB_SHA: raise ValueError('libcocos changed')
        if sha_bytes(z.read(GADGET))!=EXPECTED_GADGET_SHA: raise ValueError('gadget changed')
        if sha_bytes(z.read(CONFIG))!=EXPECTED_CONFIG_SHA: raise ValueError('gadget config changed')
        if sha_bytes(z.read(MANIFEST))!=EXPECTED_MANIFEST_SHA: raise ValueError('manifest changed')
        if z.read(BOOT)!=candidate_boot: raise ValueError('candidate boot mismatch')
    m={
      'milestone':'P4.48.61',
      'scope':'menu-shop-read-only-probe',
      'sourceArm64Sha256':sha_file(source),
      'sourceBootSha256':sha_bytes(source_boot),
      'sourceBootBytes':len(source_boot),
      'candidateBootSha256':sha_bytes(candidate_boot),
      'candidateBootBytes':len(candidate_boot),
      'probeSha256':sha_bytes(probe),
      'probeBytes':len(probe),
      'unsignedCandidateSha256':sha_file(out),
      'expectedLibcocosSha256':EXPECTED_LIB_SHA,
      'expectedGadgetSha256':EXPECTED_GADGET_SHA,
      'expectedGadgetConfigSha256':EXPECTED_CONFIG_SHA,
      'expectedManifestSha256':EXPECTED_MANIFEST_SHA,
      'changes':{
        'bootPrefixPreserved':True,
        'appendedReadOnlyProbeOnly':True,
        'libcocosChanged':False,
        'baseChanged':False,
        'backendChanged':False,
        'walletChanged':False,
        'ownershipChanged':False,
        'questStoryChanged':False,
        'scoutChanged':False,
        'multiChanged':False,
      },
      'status':'UNSIGNED_PREPARED'
    }
    report.write_text(json.dumps(m,indent=2)+'\n',encoding='utf-8')
    print(json.dumps(m,indent=2))

def verify_candidate(source,candidate,report):
    source=Path(source); candidate=Path(candidate); report=Path(report)
    m=json.loads(report.read_text(encoding='utf-8-sig'))
    if sha_file(source)!=m['sourceArm64Sha256']:
        raise ValueError('Source ARM64 changed since preparation')
    _,old=validate_source(source)
    with zipfile.ZipFile(candidate) as z:
        if z.testzip() is not None: raise ValueError('Candidate ZIP integrity failure')
        names=z.namelist()
        if len(names)!=len(set(names)): raise ValueError('Duplicate candidate ZIP member')
        for name,value in old.items():
            if is_sig(name) or name==BOOT: continue
            if name not in names or z.read(name)!=value:
                raise ValueError('Non-boot payload changed: '+name)
        boot=z.read(BOOT)
        prefix=old[BOOT]
        if not boot.startswith(prefix): raise ValueError('Candidate lost exact source boot prefix')
        if PROBE_MARKER not in boot[len(prefix):]: raise ValueError('P4.48.61 probe marker missing after source prefix')
        if sha_bytes(boot)!=m['candidateBootSha256']: raise ValueError('Candidate boot hash mismatch')
        if sha_bytes(z.read(LIB))!=EXPECTED_LIB_SHA: raise ValueError('libcocos changed')
        if sha_bytes(z.read(GADGET))!=EXPECTED_GADGET_SHA: raise ValueError('gadget changed')
        if sha_bytes(z.read(CONFIG))!=EXPECTED_CONFIG_SHA: raise ValueError('gadget config changed')
        if sha_bytes(z.read(MANIFEST))!=EXPECTED_MANIFEST_SHA: raise ValueError('manifest changed')
    signed=m.get('signedCandidateSha256')
    if signed and sha_file(candidate)!=signed: raise ValueError('Signed candidate file hash mismatch')
    result={'verified':True,'sourceArm64Sha256':m['sourceArm64Sha256'],'sourceBootSha256':m['sourceBootSha256'],'candidateBootSha256':m['candidateBootSha256'],'candidateSha256':sha_file(candidate),'readOnlyProbeOnly':True}
    print(json.dumps(result,indent=2))
    return result

if __name__=='__main__':
    ap=argparse.ArgumentParser()
    ap.add_argument('--source',required=True)
    ap.add_argument('--payload')
    ap.add_argument('--output')
    ap.add_argument('--verify-candidate')
    ap.add_argument('--report',required=True)
    a=ap.parse_args()
    if bool(a.output)==bool(a.verify_candidate):
        ap.error('Specify exactly one of --output or --verify-candidate')
    if a.output:
        if not a.payload: ap.error('--payload is required for build mode')
        build(a.source,a.payload,a.output,a.report)
    else:
        verify_candidate(a.source,a.verify_candidate,a.report)
