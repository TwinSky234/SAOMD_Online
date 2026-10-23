"""Replace two verified recovery functions in 5595's exact V73 split only."""
import argparse, hashlib, json, re, zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BOOT = 'lib/arm64-v8a/libsaomd_boot.js.so'
SOURCE = 'c31afb45626b3a86b5018c0221a17c6dd5339ed3d1be8bf8f25b3489470a8d3f'
V72 = '5159f5f557db11c40dd2c2f597c177594e4de9cfc1342d9b73b71e7cdc77cd72'
FUNCTIONS = [
    (' function observeScoutApi(api){', ' function verifyOriginalScoutResult(',
     '44e6ea399527e81bd93a423af3a180a444d9d2dd5f43b658e7e8dca69bdcca9d'),
    (' function hydrateScoutRecovery(api,requestKey){', ' function prepareScoutResultOwner(',
     '3b273bac77cf2ad7c8c443c076794e14e252c5ab0dfeee60bc92f8f4db2b7220'),
]
sha = lambda b: hashlib.sha256(b).hexdigest()

def build(source, output, refresh_current_menu=False):
    raw = source.read_bytes()
    if sha(raw) not in [SOURCE, V72]:
        raise ValueError('Exact V72/V73 split required; not a generic installer')
    updated = (ROOT / 'client/r5_owned_native_append_source.js').read_text(encoding='utf-8')
    with zipfile.ZipFile(source) as original:
        boot = original.read(BOOT).decode('utf-8')
        matches = []
        for match in re.finditer(r'eval\("', boot):
            text, length = json.JSONDecoder().raw_decode(boot[match.start()+5:])
            if FUNCTIONS[0][0] in text:
                matches.append((match.start()+5, length, text))
        if len(matches) != 1:
            raise ValueError('Recovery module must be unique')
        start, length, text = matches[0]
        for begin, end, expected in FUNCTIONS:
            a = text.index(begin); b = text.index(end, a)
            if sha(text[a:b].encode()) != expected:
                raise ValueError('Installed recovery function drift')
            c = updated.index(begin); d = updated.index(end, c)
            text = text[:a] + updated[c:d] + text[b:]
        if refresh_current_menu:
            a = text.index('/* SOURCE-ONLY Frida17/ARM64 bridge')
            b = text.index('/* Scout-first SAOMD build555', a)
            if sha(text[a:b].encode()) != 'bd7139fbb3877527b807f49a1e3bb7a1856fd1dbad3c448f43caf50a4280db56':
                raise ValueError('Installed Scout transport drift')
            transport = (ROOT / 'client/r5_scout_android_transport_source.js').read_text(encoding='utf-8')
            text = text[:a] + transport.rstrip() + '\n\n' + text[b:]
        patched = (boot[:start] + json.dumps(text) + boot[start+length:]).encode()
        output.parent.mkdir(parents=True, exist_ok=True)
        with zipfile.ZipFile(output, 'x') as dest:
            for info in original.infolist():
                if info.filename.upper().startswith('META-INF/'):
                    continue
                dest.writestr(info, patched if info.filename == BOOT else original.read(info))
    with zipfile.ZipFile(source) as old, zipfile.ZipFile(output) as new:
        changed = [n for n in new.namelist() if old.read(n) != new.read(n)]
        if changed != [BOOT]:
            raise ValueError('Unexpected package changes')
    print(json.dumps({'sourceSha256': sha(raw), 'sha256': sha(output.read_bytes()),
        'changedEntries': changed, 'nativeGameChanged': False, 'baseChanged': False,
        'drawSubmitted': False, 'backendWritten': False, 'formationSelectionPreserved': True,
        'currentMenuRecoveryRefresh': refresh_current_menu}))

if __name__ == '__main__':
    p = argparse.ArgumentParser(); p.add_argument('--source', type=Path, required=True)
    p.add_argument('--output', type=Path, required=True)
    p.add_argument('--refresh-current-menu', action='store_true'); a = p.parse_args()
    build(a.source, a.output, a.refresh_current_menu)
