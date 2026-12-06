"""Extract the original English Scout names and blue Town shortcut buttons."""
import argparse
from hashlib import sha256
from io import BytesIO
import json
from pathlib import Path
import plistlib
import re
import sys
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from ccz import decode
from flatbuffer import Decoder

PREFIX = "Payload/QAGL.app/en/"
ATLAS = "ui/common_atlas_s/common_atlas_s"
CHARACTER_SHA = "9c943292b9e838e2824a8223e86486563cf320d61ba06d348c815d09cafcbbcf"
TOWN_ART = {
    ATLAS: {
        "ShortcutNormal": "ui/common_atlas_s/button_important_ok_m_1.png",
        "ShortcutPressed": "ui/common_atlas_s/button_important_ok_m_2.png",
    },
    "ui/common/common_s": {
        "Quest": "ui/common_s/button_home_quest_1.png",
        "Multi": "ui/common_s/button_home_multi_1.png",
        "Diamond": "ui/common_s/button_shop_1.png",
    },
    "ui/common/common_menu": {
        "Exchange": "ui/common/common_menu/icon_exchangeshop.png",
    },
}
RESTORED_MENU_FILES = ("SAOMDScoutCharacterNames.json", *(
    f"SAOMDTown{name}.png" for entries in TOWN_ART.values() for name in entries
))


def unwrap(blob):
    return decode(blob) if blob.startswith((b"CCZ!", b"CCZp")) else blob


def build(ipa, output):
    from PIL import Image

    output.mkdir(parents=True, exist_ok=True)
    with ZipFile(ipa) as original:
        characters = original.read(PREFIX + "data/character.bin")
        if sha256(characters).hexdigest() != CHARACTER_SHA:
            raise ValueError("Unexpected character master")
        schema = ROOT / "fb/character.schema"
        rows = Decoder(unwrap(characters), json.loads(schema.read_text())).decode()["items"]
        names = {str(row["id"]): row["name"] for row in rows if row.get("name")}
        (output / "SAOMDScoutCharacterNames.json").write_text(
            json.dumps(names, ensure_ascii=False, separators=(",", ":")), encoding="utf-8"
        )
        for atlas_name, entries in TOWN_ART.items():
            frames = plistlib.loads(unwrap(original.read(PREFIX + atlas_name + ".plist")))["frames"]
            atlas = Image.open(BytesIO(unwrap(original.read(PREFIX + atlas_name + ".png"))))
            for name, key in entries.items():
                frame = frames[key]
                x, y, width, height = map(int, re.findall(r"\d+", frame["frame"]))
                rotated = frame["rotated"]
                rect = (x, y, x + (height if rotated else width), y + (width if rotated else height))
                image = atlas.crop(rect)
                if rotated:
                    image = image.transpose(Image.Transpose.ROTATE_90)
                if atlas_name == ATLAS and image.size != (190, 84):
                    raise ValueError("Unexpected original button frame")
                image.save(output / f"SAOMDTown{name}.png")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("ipa", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    build(args.ipa, args.output)
