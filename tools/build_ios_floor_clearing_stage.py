"""Build reconstructed Shadowy Castle checkpoints from the pinned stage master."""

import argparse
import hashlib
import json
import struct
from pathlib import Path

from export_ios_online_catalog import HASHES, ROOT, master_schema
from flatbuffer import Decoder, SCALARS


OPENING = ROOT / "catalog/floor_clearing/shadowy_castle_opening.json"
UPPER_FLOORS = OPENING.with_name("shadowy_castle_upper_floors.json")
MASTER_DIR = ROOT / "split_InstallTimeAssetPack/assets"


def original_rows(name, data, collection="items"):
    if hashlib.sha256(data).hexdigest() != HASHES[name]:
        raise ValueError(f"Original {name} master checksum mismatch")
    return Decoder(data, master_schema(name)).decode()[collection]


def upper_waves(encounter, level):
    boss = encounter.get("boss")
    if boss and encounter["waves"][0].count(boss) != 1:
        raise ValueError(f"Expected one {boss} in the opening wave")
    positions = [(1120, 216), (975, 152), (1280, 260)]
    return [
        [
            {
                "enemy": enemy,
                "level": level if enemy == boss else level - 2 + wave,
                "x": x + 100 * wave,
                "z": z,
                "boss": enemy == boss,
            }
            for enemy, (x, z) in zip(group, positions[:len(group)], strict=True)
        ]
        for wave, group in enumerate(encounter["waves"])
    ]


def load_plan(stage_master, masters):
    opening = json.loads(OPENING.read_bytes())
    upper = json.loads(UPPER_FLOORS.read_bytes())
    event_id = opening["event_id"]
    if upper["event_id"] != event_id or opening["enemies"].keys() & upper["enemies"].keys():
        raise ValueError("Mismatched Floor Clearing catalog")
    encounters = {
        int(first) + offset: upper["encounters"][name]
        for first, patterns in upper["sections"].items()
        for offset, name in enumerate(patterns)
    }
    if sorted(encounters) != list(range(21, 101)):
        raise ValueError("Expected encounters for floors 21 through 100")
    links = original_rows("event_quest_2", (masters / "event_quest_2.bin").read_bytes())
    event = next(row for row in links if row["id"] == event_id)
    quest_ids = {row["quest_id"] for row in event["quests"] if row["event_id"] == event_id}
    levels = {
        quest["quest_id"]: row["enemy_level"]
        for quest in original_rows("quest_level", (masters / "quest_level.bin").read_bytes())
        if quest["quest_id"] in quest_ids
        for row in quest["levels"]
        if row["difficulty"] == opening["difficulty"]
    }
    stages = sorted(
        (s for q in original_rows("stage", stage_master) if q["quest_id"] in quest_ids
         for s in q["stages"]),
        key=lambda s: s["floor"],
    )
    if [s["floor"] for s in stages] != list(range(1, 101)):
        raise ValueError("Original event must contain floors 1 through 100")
    floors = opening["floors"] + [
        {
            "floor": stage["floor"],
            "quest_id": stage["quest_id"],
            "stage_id": stage["id"],
            "boss_stage": "boss" in encounters[stage["floor"]],
            "waves": upper_waves(encounters[stage["floor"]], levels[stage["quest_id"]]),
        }
        for stage in stages[20:]
    ]
    return {**opening, "enemies": opening["enemies"] | upper["enemies"], "floors": floors}


def align(buffer, size):
    buffer.extend(bytes(-len(buffer) % size))


def table_fields(decoder, table):
    vtable = table - decoder.unpack("i", table)
    vtable_size = decoder.unpack("H", vtable)
    object_size = decoder.unpack("H", vtable + 2)
    if vtable_size < 4 or vtable_size % 2 or object_size < 4:
        raise ValueError("Invalid FlatBuffer table")
    return [decoder.unpack("H", i) for i in range(vtable + 4, vtable + vtable_size, 2)], object_size


def append_table(buffer, fields, body):
    align(buffer, 2)
    vtable = len(buffer)
    buffer.extend(struct.pack("<HH", 4 + 2 * len(fields), len(body)))
    buffer.extend(struct.pack(f"<{len(fields)}H", *fields))
    align(buffer, 4)
    table = len(buffer)
    buffer.extend(body)
    struct.pack_into("<i", buffer, table, table - vtable)
    return table


def append_enemy(buffer, definitions, values):
    fields = []
    body = bytearray(4)
    for field in definitions:
        fmt = "<" + SCALARS[field["type"]]
        value = values.get(field["name"], 0)
        if not value:
            fields.append(0)
            continue
        align(body, struct.calcsize(fmt))
        fields.append(len(body))
        body.extend(struct.pack(fmt, value))
    align(body, 4)
    return append_table(buffer, fields, body)


def encounter_rows(plan, floor):
    rows = []
    waves = floor["waves"]
    for wave, group in enumerate(waves):
        if not group:
            raise ValueError("Empty encounter wave")
        for spawn in group:
            enemy = plan["enemies"][spawn["enemy"]]
            boss = spawn.get("boss", False)
            rows.append({
                "local_enemy_id": len(rows) + 1, "difficulty": plan["difficulty"],
                "position_x": float(spawn["x"]), "position_y": 0.0, "position_z": float(spawn["z"]),
                "ai_id": enemy["ai"], "ai_mode": enemy["mode"], "enemy_id": enemy["id"],
                "direction": 1, "drop_id": 0, "target_group": 2,
                "f011": enemy.get("f011", 0), "f012": enemy.get("f012", 0),
                "enemy_level": spawn["level"], "boss": 2 if boss else 1,
                "appear_id": wave, "dead_appear_id": wave + 1 if wave + 1 < len(waves) else 0,
                "appear_action_type": enemy.get("appear_action_type", 3 if wave else 1),
                "f018": 1, "f019": 0,
                "spawn_rate": 0, "ignore_clear_target": 0, "pvp_team_side": 0,
            })
    if not rows:
        raise ValueError("Empty encounter")
    return rows


def write_encounter(original, result, pointer, stage_definitions, enemy_definitions, floor, rows):
    stage = original.indirect(pointer)
    fields, size = table_fields(original, stage)
    if fields[9]:
        raise ValueError("Checkpoint already contains encounter data")
    if "boss_stage" in floor:
        boss_stage = bool(fields[5] and original.unpack("B", stage + fields[5]))
        if boss_stage != floor["boss_stage"]:
            raise ValueError(f"Floor {floor['floor']} boss does not match the original stage")
    if len(fields) > len(stage_definitions) or any(
        offset and (not isinstance(field["type"], str) or field["type"] not in SCALARS)
        for field, offset in zip(stage_definitions, fields)
    ):
        raise ValueError("Cannot relocate a stage with existing references")
    body = bytearray(original.data[stage:stage + size])
    align(body, 4)
    fields[9] = len(body)
    # The native selector uses fields 24 and 25 together to request remote
    # encounters. Clear field 25 so the original local stage reader uses field 9.
    if not fields[24] or not fields[25]:
        raise ValueError("Expected a server-supplied Floor Clearing stage")
    fields[25] = 0
    body.extend(bytes(4))
    copy = append_table(result, fields, body)
    struct.pack_into("<I", result, pointer, copy - pointer)

    vector = len(result)
    result.extend(struct.pack("<I", len(rows)) + bytes(len(rows) * 4))
    struct.pack_into("<I", result, copy + fields[9], vector - copy - fields[9])
    for enemy_index, enemy in enumerate(rows):
        entry = vector + 4 + enemy_index * 4
        enemy_table = append_enemy(result, enemy_definitions, enemy)
        struct.pack_into("<I", result, entry, enemy_table - entry)


def build(source, plan):
    if hashlib.sha256(source).hexdigest() != HASHES["stage"]:
        raise ValueError("Original stage master checksum mismatch")
    floors = plan["floors"]
    if not floors or [floor["floor"] for floor in floors] != list(range(1, len(floors) + 1)):
        raise ValueError("Expected consecutive floors starting at floor 1")
    checkpoints = {}
    for floor in floors:
        checkpoints.setdefault(floor["quest_id"], []).append(floor)

    schema = master_schema("stage")
    original = Decoder(source, schema)
    quests = original.decode()["items"]
    quest_indexes = {quest["quest_id"]: index for index, quest in enumerate(quests)}
    enemy_definitions = next(t["fields"] for t in schema["types"] if t["name"] == "Table_2")
    full_schema = json.loads((ROOT / "fb/stage.schema").read_bytes())
    stage_definitions = next(t["fields"] for t in full_schema["types"] if t["name"] == "stage")
    original_root = original.indirect(0)
    root_fields, _ = table_fields(original, original_root)
    quest_vector = original.indirect(original_root + root_fields[1])

    result = bytearray(source)
    for quest_id, checkpoint in checkpoints.items():
        quest_index = quest_indexes[quest_id]
        stages = quests[quest_index]["stages"]
        if [(s["id"], s["floor"]) for s in stages] != [(f["stage_id"], f["floor"]) for f in checkpoint]:
            raise ValueError(f"Checkpoint {quest_id} stage sequence does not match the original")
        quest_table = original.indirect(quest_vector + 4 + quest_index * 4)
        quest_fields, _ = table_fields(original, quest_table)
        stage_vector = original.indirect(quest_table + quest_fields[1])
        for index, floor in enumerate(checkpoint):
            pointer = stage_vector + 4 + index * 4
            rows = encounter_rows(plan, floor)
            write_encounter(original, result, pointer, stage_definitions, enemy_definitions, floor, rows)
            stages[index]["f009"] = rows

    built = bytes(result)
    if Decoder(built, schema).decode()["items"] != quests:
        raise ValueError("Rebuilt stage master failed round-trip verification")
    return built


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("stage_master", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--masters", type=Path, default=MASTER_DIR)
    args = parser.parse_args()
    source = args.stage_master.read_bytes()
    built = build(source, load_plan(source, args.masters))
    args.output.write_bytes(built)
    print(hashlib.sha256(built).hexdigest(), args.output)
