"""Build the separate Android guard probe. Never installs or touches game data."""
import argparse
from pathlib import Path
import shutil
import subprocess
import zipfile


def build(sdk, signer, output):
    if output.exists():raise FileExistsError('probe output already exists')
    root=Path(__file__).resolve().parents[1]
    output.mkdir(parents=True)
    classes=output/'classes';classes.mkdir()
    dex=output/'dex';dex.mkdir()
    android=sdk/'platforms/android-35/android.jar';tools=sdk/'build-tools/35.0.1'
    sources=[root/'android/java/org/cocos2dx/lib'/name for name in
             ['SaomdFirstLoginLedger.java','SaomdOriginalFirstLogin.java']]
    sources.append(root/'tests/android/OnboardingProbe.java')
    def run(args):subprocess.run([str(x) for x in args],check=True)
    run(['javac','--release','8','-cp',android,'-d',classes,*sources])
    run(['java','-cp',tools/'lib/d8.jar','com.android.tools.r8.D8','--lib',android,
         '--min-api','21','--output',dex,*classes.rglob('*.class')])
    manifest=output/'AndroidManifest.xml'
    shutil.copyfile(root/'tests/android/OnboardingProbeManifest.xml',manifest)
    apk=output/'probe-unsigned.apk'
    run([tools/'aapt.exe','package','-M',manifest,'-I',android,'-F',apk])
    with zipfile.ZipFile(apk,'a') as archive:archive.write(dex/'classes.dex','classes.dex')
    run(['java','-jar',signer,'--apks',apk,'--out',output/'signed'])


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    for name in ['sdk','signer','output']:parser.add_argument('--'+name,type=Path,required=True)
    args=parser.parse_args();build(args.sdk,args.signer,args.output)
