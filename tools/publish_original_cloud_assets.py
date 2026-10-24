"""Upload a preverified subset through its expiring, hash-bound importer.

Never accepts arbitrary destinations, logs credentials, or publishes a release.
Downloads every remote object again and verifies full/range identities.
"""
import argparse
import hashlib
import json
from pathlib import Path
from urllib.request import Request, urlopen
from urllib.error import HTTPError

BASE='https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-original-assets'


def publish(folder):
    plan=json.loads((folder/'catalog.json').read_text())
    token=json.loads((folder/'import-private.json').read_text())['token']
    verified=[]
    # Validate every input before the first upload.
    for row in plan['files']:
        raw=(folder/row['sha256']).read_bytes()
        if len(raw)!=row['byte_size'] or hashlib.sha256(raw).hexdigest()!=row['sha256'] or hashlib.md5(raw).hexdigest()!=row['md5']:
            raise ValueError('local identity mismatch')
        verified.append((row,raw))
    checks=[]
    for row,raw in verified:
        req=Request(BASE+'/objects/'+row['sha256'],data=raw,method='PUT',
                    headers={'Authorization':'Bearer '+token,'Content-Type':'application/octet-stream'})
        with urlopen(req,timeout=90) as reply:
            result=json.load(reply)
        if result.get('sha256')!=row['sha256'] or result.get('byte_size')!=len(raw):
            raise ValueError('unexpected upload receipt')
        url=BASE+row['aliases'][0]
        with urlopen(url,timeout=60) as response:
            returned=response.read()
        if returned!=raw:raise ValueError('public download differs')
        with urlopen(Request(url,headers={'Range':'bytes=1-17'}),timeout=60) as response:
            if response.status!=206 or response.read()!=raw[1:18] or response.headers.get('Content-Range')!=f'bytes 1-17/{len(raw)}':
                raise ValueError('resume range differs')
        checks.append(dict(logical_path=row['logical_path'],sha256=row['sha256'],
                           full_download=True,range_download=True))
        print(json.dumps(dict(verified=row['logical_path'],bytes=len(raw))),flush=True)
    for path,status in [('/assets/en/missing.bin',404),('/objects/'+verified[0][0]['sha256'],401)]:
        req=Request(BASE+path,method='PUT' if '/objects/' in path else 'GET',data=b'x' if '/objects/' in path else None)
        try:urlopen(req,timeout=30)
        except HTTPError as ex:
            if ex.code!=status:raise
        else:raise ValueError('unexpected public write or missing-file success')
    evidence=dict(endpoint=BASE,files=checks,total_bytes=plan['total_bytes'],
                  missing_returns_404=True,unauthorized_upload_returns_401=True,
                  complete_native_release=False,native_startup_integrated=False)
    (folder/'delivery-verification.json').write_text(json.dumps(evidence,indent=2)+'\n')
    return evidence


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('folder',type=Path)
    a=p.parse_args();publish(a.folder)
