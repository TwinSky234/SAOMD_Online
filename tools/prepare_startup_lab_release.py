"""Build explicit lab-only 3/0 metadata for the verified startup UI subset.

This is reconstructed compatibility metadata, never an official full release.
It grants no account state and cannot claim missing tutorial files are present.
"""
import argparse,hashlib,json,sys,zipfile
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from fb.fb import Schema,Builder
from flatbuffer import Decoder
from ccz import encode_for_recovery,decode
from saomd240_archive import verify,APK_SIZE,APK_SHA256

BASE='https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-original-assets/assets/en/'
PREFIX='4f5ab2ef33f630e93a8adf3f0631f035/'

def build(apk,catalog,schema_path,output):
    verify(apk,APK_SIZE,APK_SHA256)
    if output.exists():raise FileExistsError(output)
    plan=json.loads(catalog.read_text());routes={};digests=[];manifests=[]
    with zipfile.ZipFile(apk) as z:
        for name in ['project.manifest','project_preload.manifest']:
            source=json.loads(z.read('assets/en/'+name))
            assets={r['logical_path']:source['assets'][r['logical_path']] for r in plan['files'] if r['manifest']==name}
            if not assets:raise ValueError('empty lab manifest')
            manifest={k:v for k,v in source.items() if k!='assets'}
            manifest.update(host=BASE,version='3.0.2',assets=assets,
                saomdRestoration={'scope':'isolated-startup-ui-lab-v111','complete_tutorial':False,'official_release':False})
            raw=json.dumps(manifest,separators=(',',':'),ensure_ascii=False)
            stem=hashlib.md5(raw.encode()).hexdigest();digests.append(stem);manifests.append((name,raw))
            roots=['/assets/en/']
            if name=='project_preload.manifest':roots+=['/assets/en/preload_package/']
            for root in roots:
                for filename in [stem+'.manifest']:
                    routes[root+PREFIX+filename]=raw
    entry={'f000':'3/0','f001':digests[0],'f002':digests[1],'f003':'','f004':'','f005':0}
    schema_json=json.loads(schema_path.read_text());schema=Schema();schema.types=schema_json['types'];schema.roottype=schema_json['roottype']
    builder=Builder(schema,'xxtea');offset=builder.writeObject({'f000':[entry]},schema.roottype);builder.writeOffset(offset)
    binary=builder.getData()
    if Decoder(binary,schema_json).decode()!={'f000':[entry]}:raise ValueError('master roundtrip failed')
    output.mkdir(parents=True)
    (output/'manifest_master.bin').write_bytes(encode_for_recovery(binary))
    for name,raw in manifests:(output/name).write_text(raw)
    release={'scope':'isolated-startup-ui-lab-v111','official_release':False,'complete_tutorial':False,'routes':routes,
             'entry':entry,'source_apk_sha256':APK_SHA256,'master_sha256':hashlib.sha256((output/'manifest_master.bin').read_bytes()).hexdigest()}
    (output/'lab-release.json').write_text(json.dumps(release,indent=2)+'\n')
    return release

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    for n in ['apk','catalog','schema','output']:p.add_argument('--'+n,type=Path,required=True)
    a=p.parse_args();r=build(a.apk,a.catalog,a.schema,a.output)
    print(json.dumps({k:r[k] for k in ['scope','entry','master_sha256']}))
