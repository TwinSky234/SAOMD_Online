"""Build an isolated native ABI/lifecycle test. Does not install or access accounts."""
import argparse, os, subprocess, zipfile
from pathlib import Path
p=argparse.ArgumentParser(description=__doc__)
p.add_argument('--sdk',type=Path,required=True)
p.add_argument('--out',type=Path,required=True)
a=p.parse_args(); root=Path(__file__).resolve().parent; out=a.out.resolve()
out.mkdir(parents=True,exist_ok=True)
for folder in ('temp','classes','dex'): (out/folder).mkdir(exist_ok=True)
env=os.environ.copy(); env.update({k:str(out/'temp') for k in ('TEMP','TMP','TMPDIR')})
def run(xs): subprocess.run([str(x) for x in xs],env=env,check=True)
tool=a.sdk/'build-tools/35.0.1'; android=a.sdk/'platforms/android-35/android.jar'
clang=a.sdk/'ndk/26.3.11579264/toolchains/llvm/prebuilt/windows-x86_64/bin/aarch64-linux-android21-clang.cmd'
for name,flags in (('libsaomd_party_tick.so',[]),('libsaomd_party_tick_test.so',['-DST_SELF_TEST'])):
 run([clang,'-shared','-fPIC','-O2','-fvisibility=hidden','-mno-outline-atomics','-Wall','-Wextra','-Werror',*flags,root/'tick.c','-llog','-o',out/name])
run(['javac','-source','8','-target','8','-classpath',android,'-d',out/'classes',root/'TestActivity.java'])
run([tool/'d8.bat','--lib',android,'--min-api','26','--output',out/'dex',out/'classes/com/saomd/nativeticktest/TestActivity.class'])
run([tool/'aapt.exe','package','-f','-M',root/'AndroidManifest.xml','-I',android,'-F',out/'unsigned.apk'])
with zipfile.ZipFile(out/'unsigned.apk','a') as z:
 z.write(out/'dex/classes.dex','classes.dex')
 z.write(out/'libsaomd_party_tick_test.so','lib/arm64-v8a/libsaomd_party_tick_test.so')
if not (out/'test-key.jks').exists():
 run(['keytool','-genkeypair','-keystore',out/'test-key.jks','-storepass','android','-keypass','android','-alias','test','-dname','CN=Isolated Native Tick Test','-keyalg','RSA','-validity','365'])
run([tool/'zipalign.exe','-f','-p','4',out/'unsigned.apk',out/'aligned.apk'])
run([tool/'apksigner.bat','sign','--ks',out/'test-key.jks','--ks-pass','pass:android','--out',out/'native-tick-test.apk',out/'aligned.apk'])
run([tool/'apksigner.bat','verify',out/'native-tick-test.apk'])
