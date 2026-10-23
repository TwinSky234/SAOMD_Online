"""Update only the private Java worker DEX; preserve original DEX and all native code."""
import argparse,hashlib,json,subprocess,zipfile
from pathlib import Path
from build_multiplayer_identity_probe import repack
ROOT=Path(__file__).resolve().parents[1]
BASES={'5555':'3afa61ab735b5dbc7393e9ec4bd517b772b1f118d5c20d528318a7bd1b5b7efd','5595':'28f8c1852032216b3a480fbeb3ae142aa9fdd5e321e7442af1c81a2dcb1d0cb6'}
sha=lambda b:hashlib.sha256(b).hexdigest()
def main():
 p=argparse.ArgumentParser(description=__doc__)
 for key in ('inputs','output','sdk'):p.add_argument('--'+key,type=Path,required=True)
 a=p.parse_args();a.output.mkdir(exist_ok=False);classes=a.output/'classes';classes.mkdir();dex=a.output/'dex';dex.mkdir()
 android=a.sdk/'platforms/android-35/android.jar';java=ROOT/'android/java/org/cocos2dx/lib'
 sources=[java/(name+'.java') for name in ['SaomdFreeShop','SaomdQuestCoop','SaomdLegacyTelemetryGuard']]+[ROOT/'android/experimental/v95/SaomdQuestRewards.java']
 subprocess.run(['javac','-source','8','-target','8','-classpath',str(android),'-d',str(classes),*[str(f) for f in sources]],check=True)
 subprocess.run([str(a.sdk/'build-tools/35.0.1/d8.bat'),'--lib',str(android),'--min-api','26','--output',str(dex),*[str(f) for f in sorted(classes.rglob('*.class'))]],check=True)
 reports={}
 for port,pin in BASES.items():
  source=a.inputs/(port+'-base-aligned-debugSigned.apk');assert sha(source.read_bytes())==pin
  with zipfile.ZipFile(source) as z:before={n:sha(z.read(n)) for n in z.namelist() if not n.upper().startswith('META-INF/')}
  output=a.output/(port+'-base.apk');repack(source,output,{'classes4.dex':(dex/'classes.dex').read_bytes()})
  with zipfile.ZipFile(output) as z:changed=[n for n in z.namelist() if sha(z.read(n))!=before[n]]
  assert changed==['classes4.dex'];reports[port]={'sha256':sha(output.read_bytes()),'changed_entries':changed,'formation_module_changed':False,'native_changed':False,'rewards_enabled':False}
 (a.output/'build.json').write_text(json.dumps(reports,indent=2)+'\n');print(json.dumps(reports,indent=2))
if __name__=='__main__':main()
