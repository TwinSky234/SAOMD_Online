"""SAOMD v0.5b R4.1: REVIEW-ONLY or BUILD-ONLY ONE signed read-only ARM64 scene probe.

No ADB, package installation, device data mutation, native game-library modification,
backend access, Scout or draw operations. Preserves current signed v0.5a BASE and
reuses only the exact previously signed R4 ARM64 predecessor as staging input.

Existing old helpers used by the user's previously successful v0.4.5 builder:
tools.build_standalone_boot, tools.build_standalone_v03_delta and
 tools.build_standalone_v042_return_probe. This is intended as a source overlay
for the EXISTING SAOMD-BlueStacks-Bridge-Test folder, not a standalone new repo.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import re
import shutil
import subprocess
import zipfile
from pathlib import Path

TARGET = '127.0.0.1:5595'
BASE_NAME = 'split-00-aligned-debugSigned-aligned-debugSigned.apk'
ARM_NAME = 'split-01-aligned-debugSigned-aligned-debugSigned.apk'
BASE_SHA = '9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b'
V045_ARM_SHA = 'b6ff062c7727453b482a2767ab3c49e0ebb8188667ad522c9c569be2495908d2'
PREVIOUS_ARM_SHA = 'ac06c532f70a1e8964dc1e0a86d41983b69ccebd4498a9dc53896d56abfe8487'
ORIGINAL_GAME_SHA = '71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952'
CERT_SHA = '1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953'
VERSION = '0.5b-r41'
SCOPE = 'signed-standalone-v05b-r41-arm64-readonly-continuous-accessor-inherits-v05a-base'
AGENT_REL = 'client/standalone_boot_v05b_r41_continuous.js'
BANNED = (b'Interceptor.replace(', b'Interceptor.revert(', b'Memory.protect(',
          b'.writePointer(', b'.writeU32(', b'.writeS32(', b'.writeByteArray(',
          b'/v1/gacha/draw', b'Authorization:', b'Bearer ', b'Java.perform(',
          b'pm uninstall', b'pm clear', b'GameApi.getOwnedRoster=',
          b'NativeFunction(base.add(ACCESSOR_RVA)', b'Memory.patchCode(')
REQUIRED = (b"VERSION='0.5b-r41'", b'const ACCESSOR_RVA=0x00dda7f0;',
            b'const ACCESSOR_ADD=0x91038000;', b'const ACCESSOR_RET=0xd65f03c0;',
            b'function assertOriginalImage(', b'function onCall(', b'function flushBin(',
            b'expectedReturns', b'Interceptor.attach(base.add(ACCESSOR_RVA)',
            b'BIN_MS=1000', b'MAX_TOTAL_CALLS=120000', b'MAX_EVENTS_PER_BIN=2400',
            b'nativeSaveModified:false', b'globalRosterModified:false',
            b'function moduleAdded(', b'Process.attachModuleObserver(',
            b'rpc.exports=', b"log('trace-finished'")


def digest(data: bytes | Path) -> str:
    if isinstance(data, Path):
        h=hashlib.sha256()
        with data.open('rb') as f:
            for block in iter(lambda:f.read(1024*1024),b''):
                h.update(block)
        return h.hexdigest()
    return hashlib.sha256(data).hexdigest()


def check_agent(agent:bytes)->str:
    if any(t not in agent for t in REQUIRED) or any(t in agent for t in BANNED):
        raise ValueError('R4.1 observer source is unexpected or unsafe; refusing to prepare ARM64 split')
    text=agent.decode('utf-8')
    if (text.count('0x00dda7f0')!=1 or text.count('Interceptor.attach(')!=1 or
        text.count('const VERSION=')!=1 or
        not re.search(r'\bMAX_TOTAL_CALLS=120000\b',text) or
        not re.search(r'\bMAX_EVENTS_PER_BIN=2400\b',text) or
        not re.search(r'\bMAX_TRACE_MS=150000\b',text)):
        raise ValueError('R4.1 observer has unexpected accessor or hook count')
    return digest(agent)


def load_existing_helpers():
    try:
        from tools.build_standalone_boot import (SIGNER_SHA256, SCRIPT_PATH, CONFIG_PATH,
                                                   GAME_NATIVE_PATH, GADGET_PATH)
        from tools.build_standalone_v03_delta import signer_fingerprint
        from tools.build_standalone_v042_return_probe import NATIVE_SHA, GADGET_SHA
    except (ImportError, ModuleNotFoundError) as exc:
        raise RuntimeError('Missing existing Bridge-Test build helpers used by prior successful build; '
                           'extract the R4.1 overlay INTO the current project, not an empty folder') from exc
    if NATIVE_SHA!=ORIGINAL_GAME_SHA:
        raise ValueError('Old v0.4.2 original library SHA constant no longer agrees')
    keys=(SCRIPT_PATH,CONFIG_PATH,GAME_NATIVE_PATH,GADGET_PATH)
    if len(set(keys))!=4 or any(not isinstance(x,str) or not x for x in keys):
        raise ValueError('Unexpected signed ARM64 asset paths')
    return {'signer_sha':SIGNER_SHA256,'script_path':SCRIPT_PATH,'config_path':CONFIG_PATH,
            'game_path':GAME_NATIVE_PATH,'gadget_path':GADGET_PATH,
            'native_sha':NATIVE_SHA,'gadget_sha':GADGET_SHA,
            'fingerprint':signer_fingerprint}


def verify_local(v05a:Path,r4:Path,bundle:Path,root:Path)->dict:
    helper=load_existing_helpers()
    report_a=json.loads((v05a/'standalone-v05a-owned-profile.json').read_text('utf-8'))
    report_arm=json.loads((r4/'standalone-v05b-r4-scene-probe.json').read_text('utf-8'))
    if (report_a.get('scope')!='signed-standalone-v05a-base-readonly-owned-profile-inherits-v045' or
        report_a.get('version')!='0.5a' or report_a.get('build')!=555 or
        report_a.get('target_serial')!=TARGET or report_a.get('replaced_split_numbers')!=['00'] or
        report_a.get('inherited_split_count')!=8 or
        report_a.get('files')!={BASE_NAME:BASE_SHA} or
        report_a.get('previous_files',{}).get(ARM_NAME)!=V045_ARM_SHA or
        report_a.get('signing_cert_sha256')!=CERT_SHA or
        report_a.get('scout_enabled') is not False or
        report_a.get('charged_draws_enabled') is not False or
        report_a.get('credential_embedded') is not False or
        report_a.get('native_save_modified') is not False):
        raise ValueError('v0.5a signed BASE lineage mismatch')
    if (report_arm.get('scope')!='signed-standalone-v05b-r4-arm64-readonly-scene-accessor-sampling-inherits-v05a-base' or
        report_arm.get('version')!='0.5b-r4' or report_arm.get('build')!=555 or
        report_arm.get('target_serial')!=TARGET or report_arm.get('replaced_split_numbers')!=['01'] or
        report_arm.get('inherited_split_count')!=8 or
        report_arm.get('files')!={ARM_NAME:PREVIOUS_ARM_SHA} or
        report_arm.get('signing_cert_sha256')!=CERT_SHA or
        report_arm.get('scout_enabled') is not False or
        report_arm.get('charged_draws_enabled') is not False or
        report_arm.get('previous_files')!={BASE_NAME:BASE_SHA,ARM_NAME:V045_ARM_SHA} or
        any(report_arm.get(k) is not False for k in
            ('credential_embedded','native_save_modified','global_roster_modified','backend_write_endpoints_called'))):
        raise ValueError('R4 installed signed ARM64 lineage mismatch')
    signed_base=sorted((v05a/'signed').glob('*.apk'))
    signed_arm=sorted((r4/'signed').glob('*.apk'))
    if len(signed_base)!=1 or signed_base[0].name!=BASE_NAME or len(signed_arm)!=1 or signed_arm[0].name!=ARM_NAME:
        raise ValueError('Expected exactly one signed v0.5a BASE and one signed R4 ARM64')
    base,arm=signed_base[0],signed_arm[0]
    if digest(base)!=BASE_SHA or digest(arm)!=PREVIOUS_ARM_SHA:
        raise ValueError('Signed predecessor file bytes no longer match proven installed baseline')
    if helper['fingerprint'](base)!=CERT_SHA or helper['fingerprint'](arm)!=CERT_SHA:
        raise ValueError('Signed predecessor certificate differs from installed package')
    signer=bundle/'dependencies'/'signer.jar'
    if digest(signer)!=helper['signer_sha']:
        raise ValueError('Pinned signer.jar digest changed')
    agent=root/AGENT_REL
    agent_sha=check_agent(agent.read_bytes())
    subprocess.run(['node','--check',str(agent)],check=True,capture_output=True)
    keys={helper['script_path'],helper['config_path'],helper['game_path'],
          helper['gadget_path'],'AndroidManifest.xml'}
    with zipfile.ZipFile(arm) as z:
        names=z.namelist()
        if z.testzip() is not None or len(names)!=len(set(names)) or not keys.issubset(names):
            raise ValueError('Original signed ARM64 APK damaged/missing expected original assets')
        prior=z.read(helper['script_path'])
        if b"VERSION='0.5b-r4'" not in prior or b'sample-window' not in prior:
            raise ValueError('Expected signed R4.1 observer script missing')
        if digest(z.read(helper['game_path']))!=ORIGINAL_GAME_SHA or \
           digest(z.read(helper['gadget_path']))!=helper['gadget_sha']:
            raise ValueError('Original game/Gadget embedded image hash mismatch')
    return {**helper,'signed_base':base,'signed_arm':arm,'signer':signer,
            'agent_path':agent,'agent_sha':agent_sha,
            'localBaselineVerified':True}


def stage_one_arm64(original:Path,out:Path,agent:bytes,script_path:str,
                    must_preserve:tuple[str,...])->None:
    """One script change, original payload byte preservation; output must not exist."""
    check_agent(agent)
    if out.exists():raise FileExistsError('Refusing to overwrite existing staged ARM64 APK')
    with zipfile.ZipFile(original) as src,zipfile.ZipFile(out,'x',compression=zipfile.ZIP_DEFLATED) as dst:
        names=src.namelist()
        if src.testzip() is not None or len(names)!=len(set(names)) or \
           script_path not in names or not set(must_preserve).issubset(names):
            raise ValueError('Cannot copy damaged/ambiguous signed predecessor')
        if b"VERSION='0.5b-r4'" not in src.read(script_path):
            raise ValueError('Not the known previous R4 candidate script')
        for info in src.infolist():
            if info.filename==script_path or info.filename.upper().startswith('META-INF/'):
                continue
            dst.writestr(info,src.read(info.filename))
        dst.writestr(script_path,agent,compress_type=zipfile.ZIP_DEFLATED)
    with zipfile.ZipFile(original) as src,zipfile.ZipFile(out) as dst:
        if dst.testzip() is not None or dst.read(script_path)!=agent:
            raise ValueError('Staged script did not survive ZIP roundtrip')
        for name in must_preserve:
            if src.read(name)!=dst.read(name):
                raise ValueError('Protected original ARM64 asset changed: '+name)
        before={n for n in src.namelist() if not n.upper().startswith('META-INF/')}
        after=set(dst.namelist())
        if after!=before:
            raise ValueError('Staging changed non-signature member-name set')


def build_only(ctx:dict,output:Path)->dict:
    if output.exists():raise FileExistsError('Choose a NEW output directory; previous build is immutable')
    if not output.parent.is_dir():raise FileNotFoundError('Output parent directory does not exist')
    if shutil.disk_usage(output.parent).free<max(384*1024**2,ctx['signed_arm'].stat().st_size*5):
        raise ValueError('Reserve at least 384 MiB free space for one signed ARM64 update')
    subprocess.run(['java','-version'],check=True,capture_output=True)
    output.mkdir()
    stage=output/'staged';signed=output/'signed';stage.mkdir()
    try:
        staged=stage/'split-01-aligned-debugSigned.apk'
        preserve=(ctx['config_path'],ctx['game_path'],ctx['gadget_path'],'AndroidManifest.xml')
        agent=ctx['agent_path'].read_bytes()
        stage_one_arm64(ctx['signed_arm'],staged,agent,ctx['script_path'],preserve)
        subprocess.run(['java','-jar',str(ctx['signer']),'--apks',str(stage),
                        '--out',str(signed),'--allowResign'],check=True)
        files=sorted(signed.glob('*.apk'))
        if len(files)!=1 or files[0].name!=ARM_NAME:
            raise ValueError('Signer did not return exactly ONE new ARM64 split')
        actual=files[0]
        if ctx['fingerprint'](actual)!=CERT_SHA:
            raise ValueError('New signed ARM64 certificate differs from installed v0.5a')
        with zipfile.ZipFile(ctx['signed_arm']) as prior,zipfile.ZipFile(actual) as z:
            if z.testzip() is not None or z.read(ctx['script_path'])!=agent:
                raise ValueError('Signed ARM64 lost intended R4.1 observer source')
            before={n for n in prior.namelist() if not n.upper().startswith('META-INF/')}
            after={n for n in z.namelist() if not n.upper().startswith('META-INF/')}
            if before!=after:raise ValueError('New signed APK has unexpected non-signature entries')
            for name in before-{ctx['script_path']}:
                if prior.read(name)!=z.read(name):
                    raise ValueError('Signer altered original ARM64 payload: '+name)
        report={
            'version':VERSION,'scope':SCOPE,'build':555,'target_serial':TARGET,
            'android_install_mode':'inherit-existing','replaced_split_numbers':['01'],
            'inherited_split_count':8,'previous_files':{BASE_NAME:BASE_SHA,ARM_NAME:PREVIOUS_ARM_SHA},
            'signing_cert_sha256':CERT_SHA,'files':{actual.name:digest(actual)},
            'embedded_agent_sha256':ctx['agent_sha'],'native_game_sha256':ORIGINAL_GAME_SHA,
            'original_gadget_sha256':ctx['gadget_sha'],
            'changed_payload':'ARM64 assets agent JavaScript only; base and all other splits inherited',
            'native_observer':'21 pinned direct accessor caller counts; event-marked externally; continuous capped bins',
            'device_verified':False,'credential_embedded':False,'native_save_modified':False,
            'global_roster_modified':False,'backend_write_endpoints_called':False,
            'scout_enabled':False,'charged_draws_enabled':False,
            'no_uninstall_no_clear_data':True,
            'note':'SOURCE/SIGNED BUILD ONLY. Do not install before separate device preflight and approval.'
        }
        (output/'standalone-v05b-r41-continuous-probe.json').write_text(json.dumps(report,indent=2)+'\n','utf-8')
        return report
    finally:
        shutil.rmtree(stage,ignore_errors=True)


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--v05a',type=Path,required=True)
    parser.add_argument('--r4',type=Path,required=True)
    parser.add_argument('--bundle',type=Path,required=True)
    parser.add_argument('--output',type=Path)
    mode=parser.add_mutually_exclusive_group(required=True)
    mode.add_argument('--review-only',action='store_true')
    mode.add_argument('--build-only',action='store_true')
    a=parser.parse_args()
    if a.build_only and a.output is None:parser.error('--build-only requires --output')
    if a.review_only and a.output is not None:parser.error('--review-only cannot specify --output')
    root=Path(__file__).resolve().parents[1]
    c=verify_local(a.v05a.resolve(),a.r4.resolve(),a.bundle.resolve(),root)
    print('PASS: R4.1 agent syntax/source guards, exact signed v0.5a BASE + R4 ARM64, original game/Gadget assets and signing certificate.')
    print('PASS: source SHA256 '+c['agent_sha'])
    if a.review_only:
        print('PASS: REVIEW ONLY. No APK signed, no device/ADB/game/backend write; send complete output.')
    else:
        report=build_only(c,a.output.resolve())
        print(json.dumps(report,indent=2))
        print('PASS: ONE signed R4.1 ARM64 source-observer build. NO APK INSTALLED; request separate device preflight.')
if __name__=='__main__':main()
