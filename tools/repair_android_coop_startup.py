"""Reorder existing, pinned adapters without removing native fingerprint checks.

The story observer patches dd3c48 before co-op validates the same read-only
getter. Co-op does not hook any of the story adapter's fingerprinted sites.
Move the unchanged story block after both co-op installers. No game/data edit.
"""
import argparse, hashlib, json, re, zipfile
from pathlib import Path

BOOT = 'lib/arm64-v8a/libsaomd_boot.js.so'
SOURCE = 'd262ee3c5217e4780c2546e365f65c18e5645fe191b26d75295075a816645e1e'
BEGIN = b'/* === SAOMD P4.36 REGISTERED MAIN STORY BEGIN === */'
END = b'/* === SAOMD P4.36 REGISTERED MAIN STORY END === */'
LIFECYCLE_END = b"catch(error){report('coop-battle-lifecycle-rejected',{reason:String(error.message).slice(0,100)});}\n})();"

def reorder(boot):
    assert boot.count(BEGIN) == boot.count(END) == boot.count(LIFECYCLE_END) == 1
    start = boot.index(BEGIN)
    end = boot.index(END, start) + len(END)
    story = boot[start:end]
    assert start < boot.index(b'globalThis.SAOMDQuestCoopDirectory=installQuestCoopDirectory(')
    assert end < boot.index(LIFECYCLE_END)
    pins = {int(n,16) for n in re.findall(rb'\[0x([a-f0-9]+),\s*[\'\"]',story)}
    between = boot[end:boot.index(LIFECYCLE_END)]
    hooks = {int(n,16) for n in re.findall(rb'(?:attach|replace)\(\w+\.add\(0x([a-f0-9]+)',between)}
    assert 0xdd3c48 in pins and not pins & hooks
    remaining = boot[:start] + boot[end:]
    destination = remaining.index(LIFECYCLE_END) + len(LIFECYCLE_END)
    result = remaining[:destination] + story + remaining[destination:]
    assert len(result) == len(boot)
    assert result.count(story) == 1
    # Byte-exact inverse proves no account, formation, rewards or native rule
    # was changed along with the startup order.
    assert result[:destination] + result[destination+len(story):] == remaining
    assert result.index(BEGIN) > result.index(LIFECYCLE_END)
    return result, dict(story_sha256=hashlib.sha256(story).hexdigest(),
                       story_pins=len(pins), overlapping_hook_sites=0)

def build(source, output):
    assert hashlib.sha256(source.read_bytes()).hexdigest() == SOURCE
    output.mkdir(parents=True, exist_ok=False)
    with zipfile.ZipFile(source) as old:
        boot, report = reorder(old.read(BOOT))
        (output/'boot.js').write_bytes(boot)
        with zipfile.ZipFile(output/'arm64-candidate.apk','x') as new:
            for info in old.infolist():
                if not info.filename.upper().startswith('META-INF/'):
                    new.writestr(info,boot if info.filename == BOOT else old.read(info))
    with zipfile.ZipFile(source) as old, zipfile.ZipFile(output/'arm64-candidate.apk') as new:
        assert new.testzip() is None
        changed=[n for n in new.namelist() if old.read(n)!=new.read(n)]
        assert changed == [BOOT]
    report.update(source_sha256=SOURCE, changed_entries=changed,
                  native_fingerprint_checks_removed=False, engine_unchanged=True,
                  account_or_formation_writes=False)
    (output/'validation.json').write_text(json.dumps(report,indent=2)+'\n')
    return report

if __name__ == '__main__':
    p=argparse.ArgumentParser();p.add_argument('source',type=Path);p.add_argument('output',type=Path)
    a=p.parse_args();print(json.dumps(build(a.source,a.output),indent=2))
