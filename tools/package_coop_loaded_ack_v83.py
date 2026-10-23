"""Replace only V80's native image; retain the exact per-client boot and policies."""
import argparse,hashlib,json,zipfile
from pathlib import Path

PINS={'5555':'80dbbca933d39ce4c1e0a66e36529a7908c96a83309348444b7bbca58b4c4a06','5595':'4071b794f5e4d76bafd2ee25264df2dca00562150c7cd13424a74d03e0c04c3d'}
LIB='lib/arm64-v8a/libcocos2dcpp.so'
sha=lambda b:hashlib.sha256(b).hexdigest()
def main():
    p=argparse.ArgumentParser(description=__doc__)
    for n in ['source','output','native','profile']:p.add_argument('--'+n,type=Path,required=True)
    p.add_argument('--client',choices=PINS,required=True); a=p.parse_args()
    assert sha(a.source.read_bytes())==PINS[a.client]
    pr=json.loads(a.profile.read_text(encoding='utf-8')); native=a.native.read_bytes()
    assert sha(native)==pr['patchedSha256'] and pr['sourceSha256']=='bd6ab7ef045e728853af46eb9aff794d1d6fa513c736f4e92229146807ed31a6'
    a.output.parent.mkdir(parents=True,exist_ok=True)
    with zipfile.ZipFile(a.source) as old,zipfile.ZipFile(a.output,'x') as new:
        assert sha(old.read(LIB))==pr['sourceSha256']
        for info in old.infolist():
            if not info.filename.upper().startswith('META-INF/'):
                new.writestr(info,native if info.filename==LIB else old.read(info))
    with zipfile.ZipFile(a.source) as old,zipfile.ZipFile(a.output) as new:
        changed=[n for n in new.namelist() if old.read(n)!=new.read(n)]
        assert changed==[LIB]
    print(json.dumps(dict(client=a.client,sha256=sha(a.output.read_bytes()),nativeSha256=sha(native),changedEntries=changed,bootIdenticalToV80=True,deviceTested=False)))
if __name__=='__main__':main()
