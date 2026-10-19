"""Add the reviewed free-Shop worker and original atlas frame to a pinned V48 base."""
import argparse,hashlib,json,subprocess,sys,zipfile,io,plistlib,re
from pathlib import Path
from build_multiplayer_identity_probe import repack,inspect_dex
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT))
from tools.ccz import decode
from PIL import Image
PIN='0146f02429461eafea2d3aa4fff49139f1100337f81749dd49f62b0dd48cb22c'
ORIGINAL='604fd7eef72410fe6d33d891571c19c93d3accb6e43e52645895948b03e743d8'
def main():
 p=argparse.ArgumentParser();p.add_argument('--sdk',type=Path,required=True);p.add_argument('--source-base',type=Path,required=True);p.add_argument('--original-apk',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args()
 sha=lambda b:hashlib.sha256(b).hexdigest()
 if sha(a.source_base.read_bytes())!=PIN:raise ValueError('Exact authorized 5595 V48 base required')
 if sha(a.original_apk.read_bytes())!=ORIGINAL:raise ValueError('Verified original 2.4.0 reference required')
 a.output.parent.mkdir(exist_ok=False);build=a.output.parent;classes=build/'classes';classes.mkdir();d3=build/'dex3';d3.mkdir();d4=build/'dex4';d4.mkdir()
 android=a.sdk/'platforms/android-35/android.jar';java=ROOT/'android/java/org/cocos2dx/lib'
 subprocess.run(['javac','-source','8','-target','8','-classpath',str(android),'-d',str(classes),str(java/'SaomdMultiplayerIdentity.java'),str(java/'SaomdFreeShop.java')],check=True)
 d8=str(a.sdk/'build-tools/35.0.1/d8.bat');folder=classes/'org/cocos2dx/lib'
 subprocess.run([d8,'--lib',str(android),'--min-api','26','--output',str(d3),str(folder/'SaomdMultiplayerIdentity.class')],check=True)
 workers=sorted(folder.glob('SaomdFreeShop*.class'))
 if not 1<=len(workers)<=20 or len(list(folder.glob('*.class')))!=len(workers)+1:raise ValueError('Unexpected Java classes')
 subprocess.run([d8,'--lib',str(android),'--min-api','26','--output',str(d4),*[str(f) for f in workers]],check=True)
 identity=(d3/'classes.dex').read_bytes();inspect_dex(identity);shop=(d4/'classes.dex').read_bytes()
 with zipfile.ZipFile(a.original_apk)as z:
  atlas=decode(z.read('assets/ui/diamond_shop/diamond_shop_s.png'));meta=plistlib.loads(decode(z.read('assets/ui/diamond_shop/diamond_shop_s.plist')))
  frame=meta['frames']['ui/diamond_shop_s/image_list.png']
  if frame!={'frame':'{{0,220},{685,198}}','offset':'{0,0}','rotated':False,'sourceSize':'{685,198}'}:raise ValueError('Original Shop atlas frame changed')
 image=Image.open(io.BytesIO(atlas));card=image.crop((0,220,685,418));out=io.BytesIO();card.save(out,format='PNG');png=out.getvalue()
 with zipfile.ZipFile(a.source_base)as z:
  if 'classes4.dex'in z.namelist():raise ValueError('Already has fourth DEX')
 result=repack(a.source_base,a.output,{'classes3.dex':identity,'classes4.dex':shop,'assets/free-shop-card.png':png})
 report={'candidateSha256':result,'sourceBaseSha256':PIN,'originalApkSha256':ORIGINAL,'originalDex1And2Preserved':True,'identityDexSha256':sha(identity),'shopDexSha256':sha(shop),'shopClassCount':len(workers),'originalAtlasCardSha256':sha(png),'accountDataChanged':False}
 a.output.with_suffix('.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2))
if __name__=='__main__':main()

