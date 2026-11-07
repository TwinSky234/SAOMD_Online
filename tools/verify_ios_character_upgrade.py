"""Verify the original build609 skill-slot and EXP-potion request/result routes."""
import argparse
from pathlib import Path

from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *

from verify_ios_character_hydration import Machine
from verify_ios_coop_host_party import native_map


def verify(binary, snapshot, ipa):
    m = Machine(binary, snapshot, ipa)
    canary = m.allocate(8)
    m.put(canary, '<Q', 0x13579bdf2468ace0)
    m.put(m.base + 0x1090768, '<Q', canary)
    character = m.allocate(0x830)
    m.call(0x2b0a4, character)
    root = m.map(m.lookup(m.snapshot['map'], 'scout_draw'))
    draw = m.map(m.lookup(root, 'data'))
    base = m.map(m.read(m.read(m.lookup(draw, 'items'), '<Q')[0], '<Q')[0])
    m.call(0x23216c, character, base)
    m.put(character + 0x10, '<I', 96)
    m.put(character + 0x68, '<Q', 77)
    owned = m.allocate(8)
    m.put(owned, '<Q', character)
    m.put(m.api + 0xe0, '<QQQ', owned, owned + 8, owned + 8)

    # Load the actual definition vector and recover the index, skill, cap.
    definitions = m.call(0x1d7fe4, m.master, 14001)
    rows = []
    for i in range(m.read(definitions, '<I')[0]):
        entry = definitions + 4 + 4 * i
        table = entry + m.read(entry, '<I')[0]
        vtable = table - m.read(table, '<i')[0]
        fields = [m.read(table + m.read(vtable + 4 + 2 * j, '<H')[0], '<I')[0] for j in (2, 3, 4)]
        rows.append(dict(slot=fields[0], master_slot_skill_id=fields[1], level=0, max_level=fields[2]))
    assert rows[0] == dict(slot=1, master_slot_skill_id=11001, level=0, max_level=10)
    vector = m.read(m.lookup(native_map(m, {'slots': rows}), 'slots'), '<Q')[0]
    m.call(0x231d90, character, vector)
    assert m.read(m.call(0x231d10, character, 1), '<IIII') == (1, 11001, 0, 10)

    driver = m.allocate(8)
    m.put(driver, '<Q', m.base + 0x112af40)
    m.put(m.api + 0x10, '<Q', driver)
    m.put(m.api + 0x80, '<Q', 77)
    assert m.rva_read(0x112af40 + 0x1e8, '<Q')[0] == m.base + 0x1dcf1c
    assert m.rva_read(0x112af40 + 0x238, '<Q')[0] == m.base + 0x1dd770

    requests = []
    results = []
    potion_cb = m.allocate(24)
    m.put(potion_cb, '<QQI', m.base + 0x11ba568, m.api, 3001)
    slot_cb = m.allocate(16)
    m.put(slot_cb, '<QQ', m.base + 0x11ba338, m.api)
    trap = m.stack + 0x300
    table = m.allocate(64)
    holder = m.allocate(16)
    parser = m.allocate(48)
    m.put(table + 48, '<Q', trap)
    m.put(holder, '<Q', table)
    m.put(parser + 40, '<Q', holder)

    def fields(ptr):
        out = {}
        node = m.read(ptr + 16, '<Q')[0]
        while node:
            k = m.string_bytes(node + 16).decode()
            v, kind = m.read(node + 40, '<Qi')
            if kind == 10:
                b, e, _ = m.read(v, '<QQQ')
                v = [fields(m.read(at, '<Q')[0]) for at in range(b, e, 16)]
            out[k] = v
            node = m.read(node, '<Q')[0]
        return out

    phase = ['slot']

    def hook(u, address, size, _):
        off = address - m.base
        if off in (0x1dcf1c, 0x1dd770):
            assert u.reg_read(UC_ARM64_REG_X0) == driver and u.reg_read(UC_ARM64_REG_X3) == 77
            requests.append((off, fields(u.reg_read(UC_ARM64_REG_X4))))
            m.finish_host()
        elif off == 0x22e268:
            # The builder's original formatting input and route template.
            assert m.read(u.reg_read(UC_ARM64_REG_X2), '<I')[0] == 96
            m.string(u.reg_read(UC_ARM64_REG_X8), b'user/character/96/slot-skill/release/0')
            m.finish_host()
        elif address == trap:
            u.reg_write(UC_ARM64_REG_X0, slot_cb if phase[0] == 'slot' else potion_cb)
            u.reg_write(UC_ARM64_REG_PC, m.base + (0x430fb4 if phase[0] == 'slot' else 0x431c10))
        elif off in (0x89150, 0x58734c, 0x4026a4):
            if off == 0x4026a4:
                results.append((phase[0], u.reg_read(UC_ARM64_REG_X3)))
            m.finish_host()

    m.u.hook_add(UC_HOOK_CODE, hook)
    m.call(0x40d45c, m.api, 96, 1, 0)
    ids, amounts = m.allocate(4), m.allocate(4)
    m.put(ids, '<I', 96)
    m.put(amounts, '<I', 1)
    a, b = m.allocate(24), m.allocate(24)
    m.put(a, '<QQQ', ids, ids + 4, ids + 4)
    m.put(b, '<QQQ', amounts, amounts + 4, amounts + 4)
    m.call(0x40dd94, m.api, 3001, a, b)
    assert requests == [(0x1dcf1c, {'character_id': 96, 'slot': 1}),
                        (0x1dd770, {'item_id': 3001, 'consumption': [{'character_id': 96, 'amount': 1}]})], requests

    response = m.allocate(4)
    m.put(response, '<i', 200)
    m.call(0x5baf58, parser, 0, native_map(m, {'data': {'character_id': 96, 'slot': 1, 'level': 1, 'item': []}}), response)
    assert m.read(m.call(0x231d10, character, 1), '<IIII') == (1, 11001, 1, 10)
    phase[0] = 'potion'
    m.call(0x5bed7c, parser, 0, native_map(m, {'characters': [{'character_id': 96, 'level': 2, 'exp': 210, 'max_exp': 110}],
                                           'item': {'master_item_id': 3001, 'amount': 0}}), response)
    assert m.call(0xcc74, character + 0x70) == 2
    assert m.call(0xcc74, character + 0x98) == 210
    assert m.read(character + 0xc0, '<I')[0] == 110
    assert m.read(m.call(0x231d10, character, 1), '<IIII') == (1, 11001, 1, 10)
    assert results == [('slot', 1), ('potion', 1)], results
    print('Original skill-slot and EXP-potion request, response, and owned cell updates passed')


if __name__ == '__main__':
    p = argparse.ArgumentParser()
    p.add_argument('binary', type=Path)
    p.add_argument('snapshot', type=Path)
    p.add_argument('ipa', type=Path)
    a = p.parse_args()
    verify(a.binary, a.snapshot, a.ipa)

