"""Exercise the original build609 Floor Clearing start, stage, and reward readers."""

import argparse
import json
from pathlib import Path
from tempfile import TemporaryDirectory
from zipfile import ZipFile

from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import (
    UC_ARM64_REG_PC, UC_ARM64_REG_X0, UC_ARM64_REG_X1, UC_ARM64_REG_X2, UC_ARM64_REG_X3,
    UC_ARM64_REG_X4, UC_ARM64_REG_X6, UC_ARM64_REG_X8, UC_ARM64_REG_X20,
    UC_ARM64_REG_X27, UC_ARM64_REG_X29,
)

from build_ios_floor_clearing_stage import MASTER_DIR, encounter_rows, load_plan, original_rows
from export_ios_online_catalog import by_id, floor_milestones
from verify_ios_character_hydration import Machine
from verify_ios_pvp_callbacks import native_map


def verify_start(binary, snapshot):
    machine = Machine(binary, snapshot, None)
    machine.put(machine.base + 0x1090768, '<Q', machine.allocate(8))
    game_api = machine.api
    closure, roster, reply, success, code = (
        machine.allocate(size) for size in (32, 16, 24, 8, 8)
    )
    first, second = (machine.allocate(0x830) for _ in range(2))
    machine.put(closure, '<QQ', machine.base + 0x11bb9c8, game_api)
    machine.put(closure + 0x18, '<Q', closure)
    machine.put(roster, '<QQ', first, second)
    machine.put(game_api + 0xe0, '<QQ', roster, roster + 16)
    machine.put(first + 0x10, '<I', 120)
    machine.put(second + 0x10, '<I', 121)
    machine.put(first + 0x2bc, '<Iiii', 480201, 0, 0, 0)
    machine.put(second + 0x2bc, '<Iiii', 480101, 1, 0, 0)
    machine.put(code, '<i', 200)
    before = machine.read(second + 0x2bc, '<Iiii')
    observed = []
    requests = []
    observe_request = False

    def on_event(cpu, pc, size, _):
        offset = pc - machine.base
        if offset == 0x16014 and observe_request:
            requests.append(machine.string_bytes(cpu.reg_read(UC_ARM64_REG_X1)))
        if offset != 0x4026a4:
            return
        observed.append((
            cpu.reg_read(UC_ARM64_REG_X2),
            cpu.reg_read(UC_ARM64_REG_X3) & 0xff,
            cpu.reg_read(UC_ARM64_REG_X6) & 0xffffffff,
        ))
        machine.finish_host()

    machine.u.hook_add(UC_HOOK_CODE, on_event)

    def character_reply(character_id):
        status = native_map(machine, {
            'master_event_id': (3, 480101), 'used_count': (2, 2),
            'dead_count': (2, 1), 'limit_sortie_time': (2, 900),
        })
        return native_map(machine, {'id': (3, character_id), 'dungeon_status': (11, status)})

    rows = machine.allocate(32)
    machine.put(rows, '<Qi4xQi4x', character_reply(120), 11, character_reply(999), 11)
    machine.put(reply, '<QQQ', rows, rows + 32, rows + 32)

    machine.put(success, '<B', 0)
    message = machine.allocate(24)
    machine.u.reg_write(UC_ARM64_REG_X4, code)
    machine.call(0x438840, closure, reply, success, message)
    assert machine.read(first + 0x2bc, '<Iiii') == (480201, 0, 0, 0)
    assert machine.read(second + 0x2bc, '<Iiii') == before
    assert observed == [(0, 0, 200)]

    machine.put(success, '<B', 1)
    machine.u.reg_write(UC_ARM64_REG_X4, code)
    machine.call(0x438840, closure, reply, success, message)
    assert machine.read(first + 0x2bc, '<Iiii') == (480101, 2, 1, 900)
    assert machine.read(second + 0x2bc, '<Iiii') == before
    assert observed[-1] == (0, 1, 200)

    driver, vtable = machine.allocate(8), machine.allocate(0x390)
    machine.put(driver, '<Q', vtable)
    machine.put(vtable + 0x388, '<Q', machine.base + 0x1dfbc4)
    machine.put(game_api + 0x10, '<Q', driver)
    observe_request = True
    machine.call(0x412ff4, game_api, 480101, 4801001)
    assert requests == [b'master_event_id', b'quest_key'], requests
    assert machine.read(first + 0x2bc, '<Iiii') == (480101, 2, 1, 900)
    assert machine.read(second + 0x2bc, '<Iiii') == before
    assert observed == [(0, 0, 200), (0, 1, 200), (0, 1, 0)]
    return {
        'offline_start_returns_success_without_character_updates': True,
        'online_start_updates_departures_by_owned_character_id': True,
        'failed_start_preserves_departures': True,
    }


def verify_encounters(binary, snapshot, stage, drop, plan):
    with TemporaryDirectory() as tmp:
        archive = Path(tmp) / "masters.zip"
        with ZipFile(archive, "w") as bundle:
            bundle.write(stage, "Payload/QAGL.app/en/data/stage.bin")
            bundle.write(drop, "Payload/QAGL.app/en/data/drop.bin")
        machine = Machine(binary, snapshot, archive)
        try:
            return read_native_encounters(machine, plan)
        finally:
            machine.archive.close()


def read_native_encounters(machine, plan):
    observed = []
    results = {}
    current_difficulty = plan["difficulty"]
    resource_list = machine.allocate(0x28)
    quest_states = {}

    def observe_resource_lookup(cpu, pc, size, _):
        offset = pc - machine.base
        if offset == 0x10b3c:  # Current quest singleton
            cpu.reg_write(UC_ARM64_REG_X0, quest_state)
        elif offset == 0xac34:  # Protected difficulty read
            assert cpu.reg_read(UC_ARM64_REG_X0) == quest_state + 0x1c8
            cpu.reg_write(UC_ARM64_REG_X0, current_difficulty)
        elif offset == 0x6c0578:  # Add enemy to resource set
            pass
        elif offset == 0x6da9e4:  # Collect files for this enemy
            observed.append(cpu.reg_read(UC_ARM64_REG_X1))
        else:
            return
        machine.finish_host()

    machine.u.hook_add(UC_HOOK_CODE, observe_resource_lookup)
    for floor in plan["floors"]:
        stage_id = floor["stage_id"]
        quest_id = floor["quest_id"]
        vector = machine.call(0x11444, machine.master, quest_id)
        assert vector, f"Missing quest {quest_id}"
        count, = machine.read(vector, "<I")
        stage_number = stage_id % 100
        assert 1 <= stage_number <= count, (stage_id, count)
        entry = vector + 4 * stage_number
        relative, = machine.read(entry, "<I")
        stage = machine.call(0x21288, machine.master, stage_id)
        assert stage == entry + relative, stage_id
        assert machine.call(0x64c8ec, stage) == 0, f"Stage {stage_id} still requests remote encounters"
        rows = encounter_rows(plan, floor)
        expected = [row["enemy_id"] for row in rows]
        if quest_id not in quest_states:
            quest_state = machine.allocate(0x300)
            machine.u.reg_write(UC_ARM64_REG_X8, quest_state + 0x2e0)
            machine.call(0x1e474, quest_state, quest_id, plan["difficulty"])
            quest_states[quest_id] = quest_state
        quest_state = quest_states[quest_id]
        stage_state = machine.call(0x1e77c, quest_state, stage_id)
        assert stage_state, stage_id
        node, size = machine.read(stage_state + 0x10, "<QQ")
        assert size == len(rows), (stage_id, size)
        local_ids = set()
        pending = [node]
        while pending:
            node = pending.pop()
            left, right = machine.read(node, "<QQ")
            local_id, = machine.read(node + 0x20, "<I")
            assert local_id not in local_ids, (stage_id, local_id)
            local_ids.add(local_id)
            pending.extend(child for child in (left, right) if child)
        assert local_ids == {r["local_enemy_id"] for r in rows}, (stage_id, local_ids)
        for current_difficulty, expected_ids in ((plan["difficulty"], expected), (plan["difficulty"] + 1, [])):
            observed.clear()
            machine.u.reg_write(UC_ARM64_REG_X8, resource_list)
            machine.call(0x6c003c, 0, stage_id)
            assert observed == expected_ids, (stage_id, current_difficulty, expected_ids, observed)
        results[floor["floor"]] = expected
    return results


def verify_reward_and_progress_readers(binary, snapshot, masters, plan):
    def rows(name, collection="items"):
        return original_rows(name, (masters / f"{name}.bin").read_bytes(), collection)

    event_id = plan["event_id"]
    event = by_id(rows("event_floor_reward", "f000"), "event_id")[event_id]
    milestones = floor_milestones(
        event_id, event["f000"], {row["floor"] for row in plan["floors"]},
        by_id(rows("reward_content"), "group_id"), by_id(rows("title"), "id"),
    )
    expected = [(row["floor"], row["master"]["reward"]) for row in milestones]
    machine = Machine(binary, snapshot, None)
    entries = machine.allocate(16 * len(expected))
    for index, (floor, reward) in enumerate(expected):
        row = native_map(machine, {"floor": (2, floor), "master_reward_group_id": (3, reward)})
        machine.put(entries + 16 * index, "<Qi4x", row, 11)
    vector = machine.allocate(24)
    end = entries + 16 * len(expected)
    machine.put(vector, "<QQQ", entries, end, end)

    # Enter the original parsing blocks after their prologues. Unrelated result
    # fields are omitted. All map lookups and writes in these blocks are native.
    stack = machine.stack + 0x1f000
    result = machine.allocate(0x330)
    event_status = machine.allocate(0x100)

    def finish_parse(cpu, pc, size, _):
        if pc - machine.base in (0x5964c8, 0x59ca78):
            cpu.reg_write(UC_ARM64_REG_PC, machine.stop)

    machine.u.hook_add(UC_HOOK_CODE, finish_parse)
    data = native_map(machine, {"floor_reward": (10, vector)})
    machine.put(stack + 0x18, "<Q", data)
    machine.u.reg_write(UC_ARM64_REG_X27, result)
    machine.u.reg_write(UC_ARM64_REG_X29, stack + 0x2a0)
    machine.call(0x5963f4)
    first, last = machine.read(result + 0x230, "<QQ")
    assert last - first == len(expected) * 8
    assert [machine.read(first + i * 8, "<II") for i in range(len(expected))] == expected

    for floor, next_quest in ((0, plan["floors"][0]["quest_id"]), (60, plan["floors"][60]["quest_id"]), (100, 0)):
        data = native_map(machine, {"dungeon_max_floor": (2, floor), "dungeon_next_quest_key": (3, next_quest)})
        machine.put(stack + 0x30, "<Q", data)
        machine.u.reg_write(UC_ARM64_REG_X20, event_status)
        machine.call(0x59ca10)
        assert machine.read(event_status + 0x78, "<II") == (floor, next_quest)

    return {
        "native_floor_reward_groups": dict(expected),
        "catalog_title_ids_by_floor": {
            row["floor"]: reward["reward_id"]
            for row in milestones for reward in row["rewards"] if "title" in reward
        },
        "native_event_progress_fields": ["dungeon_max_floor", "dungeon_next_quest_key"],
    }


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('binary', type=Path)
    parser.add_argument('snapshot', type=Path)
    parser.add_argument('--stage', type=Path, help='Rebuilt stage master to check with the native encounter reader')
    parser.add_argument('--masters', type=Path, default=MASTER_DIR)
    parser.add_argument('--drop', type=Path)
    parser.add_argument('--rewards', action='store_true', help='Check the native milestone and event status readers')
    args = parser.parse_args()
    report = verify_start(args.binary, args.snapshot)
    if args.stage or args.rewards:
        plan = load_plan((args.masters / "stage.bin").read_bytes(), args.masters)
    if args.stage:
        report["native_enemy_ids_by_floor"] = verify_encounters(
            args.binary, args.snapshot, args.stage, args.drop or args.masters / "drop.bin", plan,
        )
    if args.rewards:
        report.update(verify_reward_and_progress_readers(args.binary, args.snapshot, args.masters, plan))
    print(json.dumps(report, indent=2))
