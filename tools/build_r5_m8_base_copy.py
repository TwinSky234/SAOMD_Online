"""BUILD-ONLY: prepare the private v0.5a BASE with NEW gateway classes2.dex.

Never changes the original installed identity, original OwnedProfile,
original classes.dex, AndroidManifest.xml or other application assets.
This deliberately writes an UNSIGNED, NONINSTALLABLE base candidate. A future
separate pinned signer, certificate/split preflight and ONE explicitly
authorized inherited BASE+ARM64 installation are required for device testing.
Never commit or upload the user's proprietary BASE to GitHub.
"""
import argparse
import hashlib
import json
import zipfile
from pathlib import Path
from tools.r5_m8_gateway_dex_contract import inspect_gateway_dex

ORIGINAL_BASE_SHA256="9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b"
ORIGINAL_CLASSES_SHA256="d0c626966a49072f02a60e98b8faafd608eef7480c162768dd18aaf521e6c783"
NEW_DEX_NAME="classes2.dex"

def sha(b):
    return hashlib.sha256(b).hexdigest()

def signature_entry(name):
    if not name.startswith("META-INF/"):return False
    upper=name.upper()
    return upper=="META-INF/MANIFEST.MF" or upper.endswith((".SF",".RSA",".DSA",".EC"))

def prepare_copy(original_base,new_extra_dex,destination,*,test_fixture=False):
    original_base=Path(original_base);new_extra_dex=Path(new_extra_dex)
    destination=Path(destination)
    if destination.exists():
        raise ValueError("Output already exists. Never overwrite a signed APK/candidate")
    raw=original_base.read_bytes()
    if not test_fixture and sha(raw)!=ORIGINAL_BASE_SHA256:
        raise ValueError("Original installed signed v0.5a BASE SHA mismatch")
    extra=new_extra_dex.read_bytes()
    extra_metadata=inspect_gateway_dex(extra)
    with zipfile.ZipFile(original_base) as source:
        infos=source.infolist();names=[i.filename for i in infos]
        if len(set(names))!=len(names) or names.count("classes.dex")!=1 or (
            NEW_DEX_NAME in names):
            raise ValueError("Unexpected signed original BASE DEX layout or ZIP duplicate")
        original_dex=source.read("classes.dex")
        if not test_fixture and sha(original_dex)!=ORIGINAL_CLASSES_SHA256:
            raise ValueError("Original signed v0.5a complete classes.dex changed")
        original_members={i.filename:sha(source.read(i)) for i in infos}
        # The original V1 META-INF signatures are invalidated when appending
        # the new DEX; V2/V3 signature block is also lost on ZIP repack.
        # This file is intentionally NONINSTALLABLE until separately signed.
        with zipfile.ZipFile(destination,mode="x") as target:
            for info in infos:
                if not signature_entry(info.filename):
                    target.writestr(info,source.read(info.filename))
            info=zipfile.ZipInfo(NEW_DEX_NAME,
                date_time=source.getinfo("classes.dex").date_time)
            info.compress_type=zipfile.ZIP_STORED
            target.writestr(info,extra)
    with zipfile.ZipFile(destination) as check:
        names=set(check.namelist())
        if check.testzip() is not None or "classes.dex" not in names or (
            NEW_DEX_NAME not in names) or check.read(NEW_DEX_NAME)!=extra or (
            check.read("classes.dex")!=original_dex):
            raise ValueError("New unsigned BASE did not preserve original DEX exactly")
        for old_name,old_hash in original_members.items():
            if signature_entry(old_name):
                if old_name in names:raise ValueError("Stale original V1 signature retained")
            elif old_name not in names or sha(check.read(old_name))!=old_hash:
                raise ValueError("Original BASE member mutated: "+old_name)
        if len(names)!=len(original_members)+1-sum(map(signature_entry,original_members)):
            raise ValueError("Unexpected unsigned BASE member count")
    return {
        "scope":"m8-build-only-original-v05a-preserving-extra-dex",
        "inputOriginalSignedBaseSha256":sha(raw),
        "originalClassesDexSha256":sha(original_dex),
        "preservedOriginalClassesDexByteIdentical":True,
        "preservedAllOtherNonSignatureMembersByteIdentical":True,
        "newClassDefinitions":extra_metadata["classDefinitions"],
        "newGatewayClasses2DexSha256":extra_metadata["sha256"],
        "newUnsignedBaseSha256":sha(destination.read_bytes()),
        "modifiedOrReplacedIdentityClass":False,
        "modifiedOrReplacedProfileClass":False,
        "originalAppManifestChanged":False,
        "signed":False,"installable":False,"deviceTouched":False
    }

if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--original-signed-base",required=True)
    parser.add_argument("--new-gateway-dex",required=True)
    parser.add_argument("--output-unsigned-base",required=True)
    parser.add_argument("--report",required=True)
    args=parser.parse_args()
    destination=Path(args.output_unsigned_base);report=Path(args.report)
    if report.exists():parser.error("Report exists; do not overwrite")
    result=prepare_copy(args.original_signed_base,args.new_gateway_dex,destination)
    report.write_text(json.dumps(result,indent=2)+"\n",encoding="utf-8")
    print(json.dumps(result,indent=2))
