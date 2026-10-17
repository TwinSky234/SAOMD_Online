from pathlib import Path
import argparse,hashlib,json,subprocess,zipfile
parser=argparse.ArgumentParser(description='Build a separate synthetic native SDK test app; never installs it')
parser.add_argument('--source',type=Path,required=True)
parser.add_argument('--sdk',type=Path,default=Path('C:/Users/chio1/AppData/Local/Android/Sdk'))
parser.add_argument('--gadget',type=Path)
parser.add_argument('--bridge',type=Path)
parser.add_argument('--script',type=Path)
args=parser.parse_args()
if bool(args.gadget)!=bool(args.bridge):parser.error('--gadget and --bridge must be supplied together')
root=Path(__file__).resolve().parent
sdk=args.sdk
build=sdk/'build-tools/35.0.1';android=sdk/'platforms/android-35/android.jar'
def run(args):subprocess.run([str(a) for a in args],check=True)
(root/'classes').mkdir(exist_ok=True);(root/'dex').mkdir(exist_ok=True)
run(['javac','-source','8','-target','8','-classpath',android,'-d',root/'classes',root/'ProbeActivity.java'])
run([build/'d8.bat','--lib',android,'--min-api','26','--output',root/'dex',root/'classes/com/saomd/photoncompat/ProbeActivity.class'])
run([build/'aapt.exe','package','-f','-M',root/'AndroidManifest.xml','-I',android,'-F',root/'unsigned.apk'])
source=args.source
assert hashlib.sha256(source.read_bytes()).hexdigest()=='f20db7fc336b0b5610533c5c1b9531ade374aad183937200a762a81606251b7f'
with zipfile.ZipFile(source) as src,zipfile.ZipFile(root/'unsigned.apk','a') as dst:
 native=src.read('lib/arm64-v8a/libcocos2dcpp.so')
 assert hashlib.sha256(native).hexdigest()=='76c67502ba8fac19d931c11bbfeaa3bbbbf83ead826c5ba6670b2ffe2ec72b44'
 # Hide only the JNI entrypoint name in this isolated copy: Java must not start
 # game JNI registration. All native instructions, including Photon, stay intact.
 assert native.count(b'JNI_OnLoad\x00')==1
 native=native.replace(b'JNI_OnLoad\x00',b'XNI_OnLoad\x00')
 dst.writestr('lib/arm64-v8a/libcocos2dcpp.so',native,compress_type=zipfile.ZIP_DEFLATED)
 dst.writestr('lib/arm64-v8a/libsaomd_gadget.so',args.gadget.read_bytes() if args.gadget else src.read('lib/arm64-v8a/libsaomd_gadget.so'),compress_type=zipfile.ZIP_DEFLATED)
 if args.bridge:dst.writestr('lib/arm64-v8a/libsaomd_party_tick.so',args.bridge.read_bytes(),compress_type=zipfile.ZIP_DEFLATED)
 dst.writestr('lib/arm64-v8a/libsaomd_probe.js.so',(args.script or root/'probe.js').read_bytes())
 dst.writestr('lib/arm64-v8a/libsaomd_gadget.config.so',json.dumps({'interaction':{'type':'script','path':'libsaomd_probe.js.so','on_change':'ignore'}}))
 dst.write(root/'dex/classes.dex','classes.dex')
if not (root/'test-key.jks').exists():
 run(['keytool','-genkeypair','-keystore',root/'test-key.jks','-storepass','android','-keypass','android','-alias','test','-dname','CN=Isolated SAOMD SDK Test','-keyalg','RSA','-validity','365'])
run([build/'zipalign.exe','-f','-p','4',root/'unsigned.apk',root/'aligned.apk'])
run([build/'apksigner.bat','sign','--ks',root/'test-key.jks','--ks-pass','pass:android','--out',root/'native-sdk-probe.apk',root/'aligned.apk'])
run([build/'apksigner.bat','verify',root/'native-sdk-probe.apk'])
