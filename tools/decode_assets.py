"""python -m tools.decode_assets --output decoded"""
import argparse
import hashlib
import json
from pathlib import Path
from .flatbuffer import Decoder

ROOT = Path(__file__).resolve().parents[1]

def convert(source, schema_path, output, mode="xxtea"):
    data = source.read_bytes()
    decoder = Decoder(data,json.loads(schema_path.read_text()), string_mode=mode)
    value = decoder.decode()
    encoded = json.dumps(value,ensure_ascii=False,allow_nan=False,separators=(',',':'))
    output.parent.mkdir(parents=True,exist_ok=True)
    output.write_text(encoded,encoding='utf-8')
    vectors = {k:len(v) for k,v in value.items() if isinstance(v,list)}
    return {'source':source.name,'schema':schema_path.name,'schema_sha256':hashlib.sha256(json.dumps(json.loads(schema_path.read_text()),sort_keys=True,separators=(',',':')).encode()).hexdigest(),'sha256':hashlib.sha256(data).hexdigest(),
            'json_sha256':hashlib.sha256(encoded.encode()).hexdigest(),
            'output':output.name,'vectors':vectors,'omitted_fields':sorted(decoder.omitted),'status':'decoded'}

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--allow-partial',action='store_true',help='Write the manifest and exit successfully despite known decode errors')
    p.add_argument('--mode',choices=['xxtea','utf8'],default='xxtea')
    p.add_argument('--assets',type=Path,default=ROOT/'split_InstallTimeAssetPack/assets')
    p.add_argument('--schemas',type=Path,default=ROOT/'fb')
    p.add_argument('--output',type=Path,default=ROOT/'decoded')
    args=p.parse_args(); args.output.mkdir(parents=True,exist_ok=True)
    report=[]
    for source in sorted(args.assets.glob('*.bin')):
        schema=args.schemas/(source.stem+'.schema')
        if source.read_bytes()[:4] == b'CCZp':
            report.append({'source':source.name,'status':'unsupported_container','error':'CCZp container requires a separate container decoder/key; fb.py alone cannot decode it.'});continue
        if not schema.exists():
            report.append({'source':source.name,'status':'missing_schema'});continue
        try:
            result=convert(source,schema,args.output/(source.stem+'.json'),args.mode)
        except (ValueError,KeyError,TypeError,RecursionError) as exc:
            result={'source':source.name,'status':'error','error':str(exc)}
        report.append(result)
        print(source.name,result['status'],result.get('vectors',result.get('error','')),flush=True)
    (args.output/'manifest.json').write_text(json.dumps(report,indent=2)+'\n')
    print({s:sum(r['status']==s for r in report) for s in ['decoded','missing_schema','unsupported_container','error']})
    if any(r['status']=='error' for r in report) and not args.allow_partial:raise SystemExit(1)
if __name__=='__main__':main()
