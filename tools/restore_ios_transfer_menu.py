"""Build the original Data Transfer row into the offline iOS menu."""
import argparse
import hashlib
import json
from pathlib import Path
import struct
import sys

import flatbuffers
import xxtea

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from fb.fb import KEY
from tools.flatbuffer import Decoder


ROOT = Path(__file__).resolve().parents[1]
OFFLINE_MENU_SHA256 = "70804c0a1378c4ab231e610b35c0807bccd51aab2170fa673c8cbc8a4b8fba8b"


def encrypted_label(label):
    text = label.encode("utf-8") + b"\0"
    padded = text + bytes(-len(text) % 4) + struct.pack("<I", len(text))
    return xxtea.encrypt(padded, KEY, False)


def restore_row(source):
    if hashlib.sha256(source).hexdigest() != OFFLINE_MENU_SHA256:
        raise ValueError("Unexpected offline Other menu")
    schema = json.loads((ROOT / "fb/menu_other.schema").read_text())
    rows = Decoder(source, schema).decode()["f000"]
    return_to_title = next(index for index, row in enumerate(rows) if row["f00"] == 10)
    rows.insert(return_to_title, {"id": 10, "name": "Data Transfer", "f00": 9})

    builder = flatbuffers.Builder()
    offsets = []
    for row in rows:
        name = builder.CreateString(encrypted_label(row["name"]))
        builder.StartObject(3)
        builder.PrependUOffsetTRelativeSlot(1, name, 0)
        builder.PrependUint8Slot(0, row["id"], 0)
        builder.PrependUint8Slot(2, row["f00"], 0)
        offsets.append(builder.EndObject())
    builder.StartVector(4, len(offsets), 4)
    for offset in reversed(offsets):
        builder.PrependUOffsetTRelative(offset)
    vector = builder.EndVector()
    builder.StartObject(1)
    builder.PrependUOffsetTRelativeSlot(0, vector, 0)
    builder.Finish(builder.EndObject())
    output = bytes(builder.Output())
    if Decoder(output, schema).decode()["f000"] != rows:
        raise ValueError("Restored Other menu failed validation")
    return output


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    baseline = ROOT / "split_InstallTimeAssetPack/assets/menu_other.bin"
    args.output.write_bytes(restore_row(baseline.read_bytes()))


if __name__ == "__main__":
    main()
