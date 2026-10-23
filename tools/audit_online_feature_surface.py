"""Inventory the verified original client's request strings and UI assets.

Strings establish candidates, not HTTP methods, schemas or implemented services.
No network, emulator, account or extraction writes; output is an exclusive JSON file.
"""
import argparse, hashlib, json, re, zipfile
from collections import Counter
from pathlib import Path

APK_SHA = '604fd7eef72410fe6d33d891571c19c93d3accb6e43e52645895948b03e743d8'
ELF_SHA = 'dbbda2fdaf401fdf722347f2b6293ccfc7fd68604197b458c7c62bc3778c2b96'
ELF_ENTRY = 'lib/armeabi-v7a/libcocos2dcpp.so'
GAME_ROOTS = set('ability-board announcement aoa banner composite equipment event event-quest follower following gem gifts guild item localization log lottery master mission notification push pvp-board quest quest-board reduce reward system targeting tutorial user user-announcement webview'.split())

def audit(path):
    with path.open('rb') as stream:
        assert hashlib.file_digest(stream,'sha256').hexdigest() == APK_SHA
    with zipfile.ZipFile(path) as z:
        assert len(z.namelist()) == len(set(z.namelist()))
        native = z.read(ELF_ENTRY)
        assert hashlib.sha256(native).hexdigest() == ELF_SHA
        ui = sorted(n for n in z.namelist() if n.startswith('assets/ui/') and n.endswith('.csb'))
        requests = []
        for m in re.finditer(rb'[ -~]{5,}',native):
            value = m.group().decode('ascii')
            # Resource filenames, SDK symbols, URLs and credentials are excluded.
            if len(value)>160 or not re.fullmatch(r'(?:[a-z][a-z0-9-]*/)+[A-Za-z0-9_@{}?=./-]*',value):
                continue
            if value.split('/')[0] not in GAME_ROOTS:
                continue
            if re.search(r'\.[A-Za-z0-9]{1,6}$',value):
                continue
            requests.append({'text':value,'elfFileOffset':hex(m.start()),'schemaVerified':False})
        manifest = json.loads(z.read('assets/en/project.manifest'))
    return {
        'scope':'original-build510-armv7-static-feature-surface',
        'apkSha256':APK_SHA,'nativeSha256':ELF_SHA,
        'requestStringCandidates':requests,
        'candidateCountsByPrefix':dict(sorted(Counter(r['text'].split('/')[0] for r in requests).items())),
        'uiSceneAssets':ui,
        'uiSceneCountsByDirectory':dict(sorted(Counter(n.split('/')[2] for n in ui).items())),
        'downloadManifestRecords':len(manifest['assets']),
        'limitations':[
            'All candidates need caller and response-parser tracing before implementation.',
            'Semantic prefix filtering can omit unknown request families; this is not complete behavioral coverage.',
            'Client assets do not contain the original server implementation.',
            'Build510 ARMv7 addresses are incompatible with build555 ARM64 hooks.',
            'Manifest entries do not establish availability of the corresponding bytes.',
        ],
        'networkRequests':0,'deviceWrites':0,'backendWrites':0,
    }

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--original',type=Path,required=True)
    p.add_argument('--output',type=Path,required=True)
    a=p.parse_args();result=audit(a.original)
    a.output.parent.mkdir(parents=True,exist_ok=True)
    with a.output.open('x',encoding='utf-8') as out:
        json.dump(result,out,indent=2);out.write('\n')
    print(json.dumps({'requestCandidates':len(result['requestStringCandidates']),
        'uiScenes':len(result['uiSceneAssets']),'prefixes':result['candidateCountsByPrefix']}))

if __name__=='__main__':
    main()
