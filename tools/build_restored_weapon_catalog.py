"""Generate the iOS receipt pins for the recovered normal weapon catalogues."""

import argparse
import hashlib
import json
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
EDGE = ROOT / "supabase/functions/saomd-weapon-scout"
HEADER = ROOT / "ios/native/RestoredNormalWeaponCatalog.hpp"


def canonical(value):
    return json.dumps(value, sort_keys=True, ensure_ascii=False, separators=(",", ":"))


def render(base, rows):
    header = [
        "#pragma once",
        "",
        "namespace saomd {",
        "// Generated from the restored normal weapon catalogues.",
    ]
    rotations = []
    for row in rows:
        client = row["clientId"]
        target = row["sourceTargetId"]
        rate = row["r4BasisPoints"]
        featured = row["featured"]
        pool = [
            {**base["groups"][0], "basisPoints": 7500 - rate},
            base["groups"][1],
            {**base["groups"][2], "basisPoints": rate, "weapons": featured},
        ]
        signature = hashlib.sha256(canonical({**base, **row, "groups": pool}).encode("utf-8")).hexdigest()
        name = f"NormalWeaponMasters{target}"
        entries = ", ".join(f"{{{weapon['equipmentId']},4}}" for weapon in featured)
        header.append(f"inline constexpr ArchivedWeaponMaster {name}[]={{{entries}}};")
        literals = (signature, row["art"]["key"], row["title"])
        escaped = ", ".join(json.dumps(value, ensure_ascii=False) for value in literals)
        rotations.append(f" {{{client}, {escaped}, {name}, std::size({name}), {rate}}},")
    header.extend(["", "inline constexpr ArchivedWeaponRotation RestoredNormalWeaponRotations[]={",
                   *rotations, "};", "}", ""])
    return "\n".join(header)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    base = json.loads((EDGE / "archive.json").read_text(encoding="utf-8"))
    rows = json.loads((EDGE / "restored-normal.json").read_text(encoding="utf-8"))
    contents = render(base, rows)
    if args.check:
        if not HEADER.is_file() or HEADER.read_text(encoding="utf-8") != contents:
            parser.error("restored weapon catalogue pins need regeneration")
    else:
        HEADER.write_text(contents, encoding="utf-8", newline="\n")
    print(f"Verified pins for {len(rows)} restored normal Weapon Scouts")


if __name__ == "__main__":
    main()
