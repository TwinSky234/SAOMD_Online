"""Extend V79 through the existing validated send hook; keep native, Scout and port-specific policy."""
import argparse, hashlib, json, re, struct, zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PINS = {
    '5555': '071a0dab22aa07953fa991a436eba5cbe6cb0964073b081ec75ad2579e88868f',
    '5595': '9a6586ec488b358365708069f2f0007c0f03bf9f9487ac120138416ab6f6b8d9',
}
NATIVE = 'bd6ab7ef045e728853af46eb9aff794d1d6fa513c736f4e92229146807ed31a6'
BOOT = 'lib/arm64-v8a/libsaomd_boot.js.so'
LIB = 'lib/arm64-v8a/libcocos2dcpp.so'
sha = lambda data: hashlib.sha256(data).hexdigest()

def main():
    p = argparse.ArgumentParser()
    p.add_argument('--source', type=Path, required=True)
    p.add_argument('--output', type=Path, required=True)
    p.add_argument('--client', choices=PINS, required=True)
    a = p.parse_args()
    assert sha(a.source.read_bytes()) == PINS[a.client], 'Wrong per-client baseline'
    old_script = (ROOT/'client/experimental/coop_battle_lifecycle_v79.js').read_text().encode()
    new_script = (ROOT/'client/experimental/coop_battle_lifecycle_v80.js').read_text().encode()
    with zipfile.ZipFile(a.source) as old:
        native = old.read(LIB)
        assert sha(native) == NATIVE
        phoff = struct.unpack_from('<Q', native, 0x20)[0]
        phsize, count = struct.unpack_from('<HH', native, 0x36)
        loads = []
        for i in range(count):
            at = phoff+i*phsize
            if struct.unpack_from('<I', native, at)[0] == 1:
                off, va = struct.unpack_from('<QQ', native, at+8)
                size = struct.unpack_from('<Q', native, at+32)[0]
                loads.append((off, va, size))
        pin_text = new_script.decode().split('pins=',1)[1].split('for(const [r,w]',1)[0]
        for r, w in re.findall(r'\[(0x[0-9a-f]+),(0x[0-9a-f]+)\]', pin_text):
            r, w = int(r,16), int(w,16)
            off, va, size = next(s for s in loads if s[1] <= r and r+4 <= s[1]+s[2])
            assert struct.unpack_from('<I',native,off+r-va)[0] == w
        boot = old.read(BOOT)
        assert boot.count(old_script) == 1
        boot = boot.replace(old_script,new_script,1)
        before = b"hook('sendTownMessage',{\n          onEnter(args){\n            const row=clients.get(args[0].add(8).toString());"
        after = b"hook('sendTownMessage',{\n          onEnter(args){\n            env.SAOMDCoopBattleLifecycle?.translateBattleSender?.(args[0],args[2]);\n            const row=clients.get(args[0].add(8).toString());"
        assert boot.count(before) == 1
        boot = boot.replace(before,after,1)

        marker = b"try{globalThis.SAOMDCoopBattleLifecycle=installCoopBattleLifecycle("
        assert boot.count(marker) == 1
        boot = boot.replace(marker,b"report('coop-battle-lifecycle-install-start',{version:80});\n"+marker,1)
        a.output.parent.mkdir(parents=True,exist_ok=True)
        with zipfile.ZipFile(a.output,'x') as new:
            for info in old.infolist():
                if not info.filename.upper().startswith('META-INF/'):
                    new.writestr(info,boot if info.filename == BOOT else old.read(info))
    with zipfile.ZipFile(a.source) as old, zipfile.ZipFile(a.output) as new:
        changed = [n for n in new.namelist() if old.read(n) != new.read(n)]
        assert changed == [BOOT]
    print(json.dumps({'client':a.client,'sha256':sha(a.output.read_bytes()),
        'nativeSha256':NATIVE,'changedEntries':changed,'accountDataChanged':False,
        'sharedBattleVerified':False,'giveUpRuntimeVerified':False}))

if __name__ == '__main__':
    main()
