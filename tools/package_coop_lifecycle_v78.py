"""Replace only V77's lifecycle script; keep native, Scout and port-specific policy."""
import argparse, hashlib, json, re, struct, zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PINS = {
    '5555': 'fe7d7ebe1cac2ba682f67456e27897cfd1db5b99f8fba3abfb93afca11261566',
    '5595': '4f640ec6826e8e6da7a4ce9df7d434c58c61a9997a9fd0740dab8d44f9dd6b9d',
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
    old_script = (ROOT/'client/experimental/coop_battle_lifecycle_v77.js').read_text().encode()
    new_script = (ROOT/'client/experimental/coop_battle_lifecycle_v78.js').read_text().encode()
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
