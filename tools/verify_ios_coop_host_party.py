"""Run original create-Party parser, ownership callback and host admission.

Synthetic Values use the captured Darwin node layout and ORIGINAL string hash.
The original Party constructor, field readers, real quest master lookup and
GameApi consumer execute. Event dispatch and SDK role/actor boundaries are
modeled; this does not open sockets or alter a player save.
"""
import argparse
import json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine, NATIVE_SHA


class NativeUnsignedInteger(int):
    pass


def native_value(m, target, value):
    if isinstance(value, dict):
        m.put(target, '<Qii', native_map(m, value), 11, 0)
    elif isinstance(value, list):
        vector, begin = m.allocate(24), m.allocate(len(value) * 16)
        m.put(vector, '<QQQ', begin, begin + len(value) * 16, begin + len(value) * 16)
        for i, row in enumerate(value):native_value(m, begin + i * 16, row)
        m.put(target, '<Qii', vector, 10, 0)
    elif isinstance(value, str):
        string = m.allocate(24)
        m.string(string, value.encode())
        m.put(target, '<Qii', string, 9, 0)
    elif type(value) is NativeUnsignedInteger:
        assert 0 <= value <= 4294967295
        m.put(target, '<Qii', value, 3, 0)
    else:
        assert type(value) is int and 0 <= value <= 2147483647
        m.put(target, '<Qii', value, 2, 0)


def native_map(m, fields):
    root, buckets = m.allocate(40), m.allocate(31 * 8)
    m.put(root, '<QQQQfI', buckets, 31, 0, len(fields), 1.0, 0)
    groups = {}
    for key, value in fields.items():
        node = m.allocate(56)
        m.string(node + 16, key.encode())
        native_value(m, node + 40, value)
        hash_value = m.call(0x2cb28, root + 24, node + 16)
        m.put(node + 8, '<Q', hash_value)
        groups.setdefault(hash_value % 31, []).append(node)
    previous = root + 16
    for bucket in sorted(groups):
        m.put(buckets + bucket * 8, '<Q', previous)
        for node in groups[bucket]:
            m.put(previous, '<Q', node)
            previous = node
    m.put(previous, '<Q', 0)
    return root


def check(binary, snapshot, ipa):
    m = Machine(binary, snapshot, ipa)
    m.put(m.base + 0x1090768, '<Q', m.heap + 0x9000)
    m.put(m.heap + 0x9000, '<Q', 0x13579bdf2468ace0)
    record = dict(id=43463, user_id=1, room_name='', room_key='43463', status=1,
        quest_key=1002001, quest_level=3, assets_version='', user_slot1=1,
        user_slot2=0, user_slot3=0, user_slot1_lock=0, user_slot2_lock=0,
        user_slot3_lock=0, comment='')
    root = native_map(m, dict(data=record))
    # Confirm this independent synthetic map with the unchanged lookup helper.
    data = m.map(m.lookup(root, 'data'))
    assert m.read(m.lookup(data, 'id'), '<I')[0] == 43463
    assert m.string_bytes(m.read(m.lookup(data, 'room_key'), '<Q')[0]) == b'43463'
    carrier, functor, table, response = [m.heap + n for n in (0xa000, 0xa100, 0xa200, 0xa300)]
    user, network = m.heap + 0xb000, m.heap + 0xc000
    trap = m.stack + 0x300
    m.put(m.api + 0x60, '<Q', user)
    m.put(m.api + 0x80, '<Q', 1)
    m.put(user + 0x90, '<I', 2)
    m.put(carrier + 0x28, '<Q', functor)
    m.put(functor, '<QQ', table, m.api)
    m.put(table + 48, '<Q', trap)
    m.put(response, '<i', 0)
    before = bytes(m.u.mem_read(m.api, 0x700))
    events, parsed, published = [], [], []
    actor, host, requested_slot = 1, True, 0

    def hook(u, address, size, _):
        nonlocal actor
        off = address - m.base
        if address == trap:
            parsed.append(m.read(u.reg_read(UC_ARM64_REG_X1), '<Q')[0])
            u.reg_write(UC_ARM64_REG_PC, m.base + 0x42d53c)
            return
        if off == 0x3fc8c8:
            source = u.reg_read(UC_ARM64_REG_X1)
            m.string(u.reg_read(UC_ARM64_REG_X0), bytes(u.mem_read(source, 256)).split(b'\0')[0])
            m.modeled.add('C_string_constructor')
        elif off == 0x4026a4:
            events.append(dict(name=m.string_bytes(u.reg_read(UC_ARM64_REG_X1)).decode(),
                success=bool(u.reg_read(UC_ARM64_REG_X3)), code=u.reg_read(UC_ARM64_REG_X6)))
            m.modeled.add('observe_original_UI_event_boundary')
        elif off == 0x10d778:
            m.modeled.add('SDK_room_join_boundary')
        elif off == 0x10d8c8:
            u.reg_write(UC_ARM64_REG_X0, actor)
            m.modeled.add('SDK_actor_identity_boundary')
        elif off == 0x10e464:
            u.reg_write(UC_ARM64_REG_X0, int(host))
            m.modeled.add('SDK_host_role_boundary')
        elif off == 0x79fa38:
            u.reg_write(UC_ARM64_REG_X0, 0)
            m.modeled.add('SDK_player_property_table_boundary')
        elif off == 0x3858fc:
            u.reg_write(UC_ARM64_REG_X0, requested_slot)
            m.modeled.add('SDK_requested_slot_property_boundary')
        elif off == 0x386878:
            published.append(dict(slot=u.reg_read(UC_ARM64_REG_X1), user=u.reg_read(UC_ARM64_REG_X2)))
            m.modeled.add('observe_native_slot_publisher_boundary')
        elif off in (0x3885fc, 0x38a364, 0x38598c, 0x38566c):
            u.reg_write(UC_ARM64_REG_X0, 0)
            m.modeled.add('post_admission_roster_UI_boundary')
        else:
            return
        m.finish_host()

    m.u.hook_add(UC_HOOK_CODE, hook)
    m.call(0x5b5af4, carrier, 0, root, response)
    assert len(parsed) == 1
    party = parsed[0]
    assert m.read(m.api + 0xb8, '<Q')[0] == party
    native = dict(id=m.read(party + 0x20, '<I')[0], owner=m.read(party + 0x28, '<Q')[0],
        status=m.read(party + 0x30, '<B')[0], key=m.string_bytes(party + 0x50).decode(),
        quest=m.read(party + 0x80, '<I')[0], difficulty=m.read(party + 0x84, '<B')[0],
        slots=list(m.read(party + 0xa0, '<QQQ')))
    assert native == dict(id=43463, owner=1, status=1, key='43463', quest=1002001, difficulty=3, slots=[1, 0, 0]), native
    assert len(events) == 1 and events[0]['success'] and events[0]['code'] == 0, events
    after = bytes(m.u.mem_read(m.api, 0x700))
    assert all(a == b for i, (a, b) in enumerate(zip(before, after)) if not 0xb8 <= i < 0xc0)
    assert m.read(user + 0x90, '<I')[0] == 2
    # The replay repair uses the original zero-phase setter, not a direct
    # write or the broader reset routine that also changes Party status.
    m.put(network + 0x483, '<B', 3)
    network_before = bytearray(m.u.mem_read(network, 0x500))
    api_before = bytes(m.u.mem_read(m.api, 0x700))
    user_before = bytes(m.u.mem_read(user, 0x158))
    m.call(0x3861a4, network, 0)
    network_before[0x483] = 0
    assert bytes(m.u.mem_read(network, 0x500)) == bytes(network_before)
    assert bytes(m.u.mem_read(m.api, 0x700)) == api_before
    assert bytes(m.u.mem_read(user, 0x158)) == user_before
    admission = []
    for name, status, present, who, second, expected in [
        ('missing_party', 1, False, 123456789, 0, []),
        ('closed_party', 0, True, 123456789, 0, []),
        ('self', 1, True, 1, 0, [dict(slot=1, user=1)]),
        ('second_player', 1, True, 123456789, 0, [dict(slot=2, user=123456789)]),
        ('third_player', 1, True, 987654321, 123456789, [dict(slot=3, user=987654321)]),
    ]:
        m.u.mem_write(network, bytes(0x600))
        m.put(network + 0x298, '<B', 5)
        m.put(network + 0x324, '<B', 2)
        m.put(network + 0x328, '<I', 3)
        m.put(network + 0x380, '<I', 1)
        m.put(network + 0x3b8, '<Q', 1)
        m.put(network + 0x3d0, '<Q', second)
        m.put(m.api + 0xb8, '<Q', party if present else 0)
        m.put(party + 0x30, '<B', status)
        actor = who
        published.clear()
        m.call(0x38a97c, network, 2, 0, 0)
        assert published == expected, (name, published, m.last)
        admission.append(dict(case=name, native_proposed_slots=list(published)))
    m.put(m.api + 0xb8, '<Q', party)
    m.call(0x402528, m.api)
    assert m.read(m.api + 0xb8, '<Q')[0] == 0 and party in m.frees
    assert m.read(user + 0x90, '<I')[0] == 2
    return dict(native_sha256=NATIVE_SHA, parser='0x5b5af4', consumer='0x42d53c',
        admission_callback='0x38a97c', native_party=native, admission_cases=admission,
        original_deletion_passed=True, original_zero_phase_setter='0x3861a4',
        zero_phase_changes_only_transient_start_phase=True, formation_unchanged=True, modeled=sorted(m.modeled),
        quest_master_files=m.loaded, native_slot_publish_executed=False,
        actual_network=False, actual_save_writes=False, physical_device_test=False)


if __name__ == '__main__':
    p = argparse.ArgumentParser()
    p.add_argument('binary', type=Path)
    p.add_argument('snapshot', type=Path)
    p.add_argument('ipa', type=Path)
    p.add_argument('--out', type=Path)
    a = p.parse_args()
    result = json.dumps(check(a.binary, a.snapshot, a.ipa), indent=2) + '\n'
    if a.out:
        a.out.write_text(result)
    print(result)
