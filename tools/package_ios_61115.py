from copy import copy
from hashlib import sha256
import json
from pathlib import Path
import plistlib
import struct
import sys
from zipfile import ZIP_DEFLATED, ZipFile


import argparse

parser = argparse.ArgumentParser(description="Package and verify SAOMD_Revive 61115 from a compiled device bridge.")
parser.add_argument("--bridge-dir", type=Path, required=True)
parser.add_argument("--output-dir", type=Path, required=True)
args = parser.parse_args()
root = Path(__file__).resolve().parents[1]
repo = root
inputs = root / "ios/release-inputs/61115"
out = args.output_dir.resolve()
out.mkdir(parents=True, exist_ok=False)
bridge_dir = args.bridge_dir.resolve()
sys.path.insert(0, str(repo / "tools"))
from prepare_ios_external_assets import PREFIX
from verify_ios_graft_reader import check


baseline = inputs / "ios-release-61114"
graft = inputs / "ios-release-61113"
previous = json.loads((baseline / "release.json").read_text())
old = baseline / "SAOMD_Revive.ipa"
assert previous["build"] == 61114 and sha256(old.read_bytes()).hexdigest() == previous["sha256"]

bridge = bridge_dir / "SaomdBridge.dylib"
code = bridge.read_bytes()
metadata = json.loads(bridge.with_suffix(".json").read_text())
previous_metadata = json.loads((baseline / "bridge-release/SaomdBridge.json").read_text())
hook_key = "required_hook_offsets"
hooks = metadata["private_online_bootstrap"][hook_key]
assert hooks == previous_metadata["private_online_bootstrap"][hook_key] and len(set(hooks)) == 159
proof = check(bridge, graft / "QAGL-resource-graft-raw", [int(hook, 16) for hook in hooks])
assert len(proof["trampoline_cases"]) == 318
assert proof["bridge_sha256"] == metadata["sha256"] == sha256(code).hexdigest()
assert proof["normalized_graft_sha256"] == sha256(
    (graft / "QAGL-resource-graft-normalized").read_bytes()).hexdigest()
assert all(marker in code for marker in (
    b"UnderworldStoryProgress.v1.echoes-at-the-ferry.", b"addUnderworldAction:",
    b"SAOUnderworldStory", b"registered-character-record-crystals", b"md-first-400",
))
(out / "bridge-verification.json").write_text(json.dumps(proof, indent=2) + "\n")

chapter_file = inputs / "ios-release-61115/Underworld/echoes-at-the-ferry.json"
chapter_bytes = chapter_file.read_bytes()
chapter = json.loads(chapter_bytes)
assert chapter["version"] == 1 and chapter["id"] == chapter_file.stem
assert chapter["title"] == "Echoes at the Ferry" and 0 < len(chapter["title"]) <= 64
portraits = {
    "eugeo": ("Eugeo", "585477870b5ee15ab693c3cef966ad7d5d30cf4df2df7e3330d013d714ac2dfc",
              "https://saoub.fanadata.com/characters/2"),
    "eydis": ("Eydis", "12b2d20d50b3e3e0d12d1a0ed396e249cae50f791197d1b753fbcdf19e462dbc",
              "https://saoub.fanadata.com/characters/205"),
}
pages = chapter["pages"]
assert 1 <= len(pages) <= 80 and {page["portrait"] for page in pages} == set(portraits)
for page in pages:
    assert set(page) == {"scene", "speaker", "portrait", "line"}
    assert all(isinstance(value, str) and 0 < len(value) <= 400 for value in page.values())
    assert page["speaker"] == portraits[page["portrait"]][0]
additions = {PREFIX + "Underworld/" + chapter_file.name: chapter_bytes}
for key, (_, digest, _) in portraits.items():
    png = (inputs / "ios-release-61115/Underworld" / (key + ".png")).read_bytes()
    assert sha256(png).hexdigest() == digest and png.startswith(b"\x89PNG\r\n\x1a\n"), key
    assert struct.unpack_from(">II", png, 16) == (800, 600), key
    additions[PREFIX + "Underworld/" + key + ".png"] = png

candidate = out / ".SAOMD_Revive.candidate.ipa"
plist_path = PREFIX + "Info.plist"
bridge_path = PREFIX + "Frameworks/SaomdBridge.dylib"
with ZipFile(old) as base, ZipFile(candidate, "w", compression=ZIP_DEFLATED, compresslevel=3) as package:
    info = plistlib.loads(base.read(plist_path))
    assert info["CFBundleVersion"] == "61114" and info["CFBundleDisplayName"] == "SAOMD_Revive"
    assert info["SAOMDExternalResources"] is True and not info.get("SAOMDExplicitAccountReset")
    info["CFBundleVersion"] = "61115"
    replacements = {plist_path: plistlib.dumps(info, fmt=plistlib.FMT_BINARY), bridge_path: code}
    assert not set(additions).intersection(base.namelist())
    for entry in base.infolist():
        name = entry.filename
        package.writestr(copy(entry), replacements[name] if name in replacements else base.read(name))
    for name, data in additions.items():
        package.writestr(name, data)

with ZipFile(candidate) as package, ZipFile(old) as base:
    assert package.testzip() is None
    assert package.namelist() == base.namelist() + list(additions)
    assert all(package.read(name) == data for name, data in additions.items())
    for name in base.namelist():
        expected = replacements[name] if name in replacements else base.read(name)
        assert package.read(name) == expected, name
    assert package.read(PREFIX + "QAGL") == base.read(PREFIX + "QAGL")

release = {
    "name": info["CFBundleDisplayName"],
    "build": 61115,
    "baseline_build": 61114,
    "bytes": candidate.stat().st_size,
    "sha256": sha256(candidate.read_bytes()).hexdigest(),
    "verified_graft_hooks": len(hooks),
    "verified_trampolines": len(proof["trampoline_cases"]),
    "episode": chapter["title"],
    "episode_pages": len(pages),
    "story_artwork_sources": [row[2] for row in portraits.values()],
    "on_device_verified": False,
}
candidate.replace(out / "SAOMD_Revive.ipa")
(out / "release.json").write_text(json.dumps(release, indent=2) + "\n")
print(json.dumps(release, indent=2))
