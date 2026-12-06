"""Generate the server's bounded stage/level slice from the recovered catalogue.

No ownership, live database, device or account access. --check verifies the
checked-in derivative without rewriting it.
"""
import argparse,json,gzip,base64,hashlib
from pathlib import Path
PINNED={'stage':'afa80380e46061d10eb3c3fcad5ae46fe407ba582fd6b416fb7e773e43fcd22d',
 'character_level':'2d4d9192003bb3e5fe17fd699bc3683d8378ed463d853bd8e147af1c02301d4a',
 'character_max_level_rarity':'1493e33581d9783541adb0b01900d95027fecfe111a37f655ce4726dff867c7b',
 'equipment_max_level_rarity':'14ec5ee27e34a2c8c9c0133d6135da1fa47c2e47a9ff24218cb0f8e3d5aaece2'}
def render(catalog):
 for name,sha in PINNED.items():
  if catalog['sources'][name]['sha256']!=sha:raise ValueError('Wrong original runtime source: '+name)
 t=catalog['tables'];stages=[{'quest_id':q['quest_id'],'stages':[{'id':s['id'],'quest_id':q['quest_id'],
  'f009':[{k:r[k] for k in ('local_enemy_id','enemy_id','difficulty','drop_id')}for r in s['f009']]}for s in q['stages']]}for q in t['stage']]
 raw=json.dumps({'source_sha256':PINNED,'stages':stages,'levels':t['character_level'],
  'characterCaps':t['character_max_level_rarity'],'equipmentCaps':t['equipment_max_level_rarity']},separators=(',',':')).encode()
 return json.dumps({'encoding':'gzip-base64','uncompressed_sha256':hashlib.sha256(raw).hexdigest(),'uncompressed_bytes':len(raw),
  'data':base64.b64encode(gzip.compress(raw,mtime=0)).decode()},separators=(',',':'))+'\n'
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('catalog',type=Path);p.add_argument('--out',type=Path,required=True);p.add_argument('--check',action='store_true');a=p.parse_args()
 text=render(json.loads(a.catalog.read_text(encoding='utf8')))
 if a.check:
  if a.out.read_text()!=text:raise ValueError('Runtime slice differs from original recovery')
 else:
  if a.out.exists():raise ValueError('Choose a new output file')
  a.out.parent.mkdir(parents=True,exist_ok=True);a.out.write_text(text)
 print('Verified original runtime slice' if a.check else 'Exported original runtime slice')
