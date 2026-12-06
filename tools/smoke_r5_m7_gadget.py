"""Off-device Linux Gadget script-mode smoke test (no ptrace/ADB/game/API).

Supply a trusted Linux x86_64 Gadget .so explicitly. Its architecture is NOT
the game's ARM64 architecture; this verifies loading/init and bridge evaluation,
not native offsets, ownership, protected level writes or Android gameplay.
"""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


def run(gadget, source):
    with tempfile.TemporaryDirectory(prefix='saomd-gadget-smoke-') as td:
        root=Path(td)
        shutil.copyfile(gadget, root/'gadget.so')
        (root/'agent.js').write_text(source, encoding='utf8')
        (root/'gadget.config').write_text(json.dumps({
            'interaction': {'type':'script', 'path':str(root/'agent.js')},
            'runtime':'qjs'
        }), encoding='utf8')
        result=subprocess.run([sys.executable, '-c',
            "import ctypes,time;ctypes.CDLL('./gadget.so');time.sleep(0.2)"],
            cwd=root, text=True, capture_output=True, timeout=15)
        if result.returncode:
            raise RuntimeError(f'Gadget smoke process failed ({result.returncode})')
        return result.stdout, result.stderr


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--gadget', type=Path, required=True)
    parser.add_argument('--agent', type=Path, required=True)
    parser.add_argument('--java-iife', type=Path, required=True)
    parser.add_argument('--report', type=Path, required=True)
    args=parser.parse_args()
    if args.report.exists():raise ValueError('report must be a new file')
    source=args.agent.read_text(encoding='utf8')
    java=args.java_iife.read_text(encoding='utf8')
    out,err=run(args.gadget,source)
    if '"event":"pilot-init"' not in out or '"event":"k1-unavailable"' not in out or err:
        raise RuntimeError('raw parent did not reach the expected x86_64 architecture guard')
    bridge_probe='rpc.exports={init(){\n'+java+"\nconsole.log('M7_BRIDGE_EVALUATED '+typeof SAOMDM7Java.default.perform+' '+Frida.version);}};"
    bridge_out,bridge_err=run(args.gadget,bridge_probe)
    if 'M7_BRIDGE_EVALUATED function ' not in bridge_out or bridge_err:
        raise RuntimeError('bundled Java dependency could not evaluate in real GumJS')
    version=bridge_out.split('M7_BRIDGE_EVALUATED function ',1)[1].splitlines()[0]
    report={
        'scope':'linux-x86_64-qjs-script-mode-only','frida_version':version,
        'gadget_sha256':hashlib.sha256(args.gadget.read_bytes()).hexdigest(),
        'agent_sha256':hashlib.sha256(source.encode()).hexdigest(),
        'java_iife_sha256':hashlib.sha256(java.encode()).hexdigest(),
        'actual_gadget_init_called':True,'actual_java_bundle_evaluated':True,
        # The raw agent's x86_64 K1 architecture guard returns BEFORE
        # evaluating its optional Android native/Java bundle. The separate
        # bridge_probe tests ONLY dependency evaluation in GumJS, not active
        # original v0.5a Android hooks. Never report this as Level1 proof.
        'java_bundle_evaluated_only_in_separate_probe':True,
        'combined_raw_owned_optional_branch_exercised_by_linux_smoke':False,
        'native_original_v05a_hook_exercised':False,
        'original_arm64_game_module_loaded_in_smoke':False,
        'android_tested':False,'native_level1_verified':False,
        'full_owned_roster_implemented':False,'ready_for_user_apk_install':False
    }
    args.report.write_text(json.dumps(report,indent=2)+'\n',encoding='utf8')
    print(json.dumps(report,indent=2))


if __name__=='__main__':main()
