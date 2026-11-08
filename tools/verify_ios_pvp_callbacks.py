"""Exercise the original build609 PvP panel and match-board paths with synthetic state."""
import argparse
import json
import math
import struct
from pathlib import Path

from unicorn import UC_HOOK_CODE, UC_ERR_READ_UNMAPPED
from unicorn.arm64_const import (
    UC_ARM64_REG_LR, UC_ARM64_REG_PC, UC_ARM64_REG_X0, UC_ARM64_REG_X1,
    UC_ARM64_REG_X2, UC_ARM64_REG_X3, UC_ARM64_REG_X5, UC_ARM64_REG_X8,
    UC_ARM64_REG_X19, UC_ARM64_REG_S0,
)
from verify_ios_character_hydration import Machine


def verify_panel(binary, snapshot):
    machine = Machine(binary, snapshot, None)
    machine.put(machine.base + 0x1090768, '<Q', machine.allocate(8))
    scene, child, children = (machine.allocate(size) for size in (0x350, 0x740, 8))
    machine.put(scene, '<Q', machine.base + 0x10c0850)
    machine.put(child, '<Q', machine.base + 0x10c7728)
    machine.put(child + 0x1b0, '<I', 0x32b)
    shown = []

    def hook(cpu, pc, size, _):
        offset = pc - machine.base
        if offset == 0x453a54:
            shown.append(cpu.reg_read(UC_ARM64_REG_X0))
        elif offset in (0x10b3c, 0x20b60, 0x1c9bc):
            cpu.reg_write(UC_ARM64_REG_X0, 0)
        else:
            return
        machine.finish_host()

    machine.u.hook_add(UC_HOOK_CODE, hook)
    try:
        machine.call(0xadac8, scene, 0x32b, 0)
    except AssertionError as failure:
        cause = failure.__cause__
        assert cause and cause.errno == UC_ERR_READ_UNMAPPED
        assert machine.u.reg_read(UC_ARM64_REG_PC) == machine.base + 0x9f5430
    else:
        raise AssertionError('Missing original panel should reproduce the null dereference')

    machine.put(children, '<Q', child)
    machine.put(scene + 0x188, '<QQ', children, children + 8)
    machine.call(0xadac8, scene, 0x32b, 0)
    assert shown == [child]
    assert machine.read(scene + 0x318, '<I') == (0x32b,)
    assert machine.read(child + 0x211, '<B') == (1,)
    return {'missing_child_fault': '0x9f5430', 'registered_child_opened': True}


def verify_event_top(binary, snapshot):
    machine = Machine(binary, snapshot, None)
    machine.put(machine.base + 0x1090768, '<Q', machine.allocate(8))
    scene = machine.allocate(0x350)
    children = machine.allocate(8)
    state = machine.allocate(0xb0)
    event_data = machine.allocate(0x30)
    event_rows = machine.allocate(16)
    machine.put(scene, '<Q', machine.base + 0x10c0850)
    machine.put(event_rows, '<QQ', event_data, event_data + 8)
    shown = []

    # Leave the original event routing, factory allocation, vtable install,
    # child lookup and visibility logic intact. Supply the native service/UI
    # boundaries used by the code under test.
    returns = {
        0x10b3c: state, 0x900c: 460401, 0x412e74: event_rows,
        0x40a6a8: event_data, 0x4d83e4: 0, 0x664b2c: 1,
        0x554060: event_data, 0x688978: event_data, 0x2c466c: 1,
    }

    def hook(cpu, pc, size, _):
        offset = pc - machine.base
        if offset == 0x2c5c54:
            shown.append(cpu.reg_read(UC_ARM64_REG_X0))
        elif offset in returns:
            cpu.reg_write(UC_ARM64_REG_X0, returns[offset])
        elif offset not in (0xa47970, 0xb6a9d8, 0x4159a4, 0x68b3dc):
            return
        machine.finish_host()

    machine.u.hook_add(UC_HOOK_CODE, hook)
    try:
        machine.call(0xad928, scene)
    except AssertionError as failure:
        cause = failure.__cause__
        assert cause and cause.errno == UC_ERR_READ_UNMAPPED
        assert machine.u.reg_read(UC_ARM64_REG_PC) == machine.base + 0xadfbc
    else:
        raise AssertionError('The missing event top should reproduce the iPad crash')

    panel = machine.call(0xaadf4)
    assert machine.read(panel, '<Q') == (machine.base + 0x1155da8,)
    machine.call(0x9f5438, panel, 0)
    machine.put(panel + 0x1b0, '<I', 0x32c)
    machine.put(children, '<Q', panel)
    machine.put(scene + 0x188, '<QQ', children, children + 8)
    machine.call(0xad928, scene)
    assert shown == [panel]
    assert machine.read(scene + 0x318, '<I') == (0x32c,)
    assert machine.read(panel + 0x211, '<B') == (1,)
    return {'missing_child_fault': '0xadfbc', 'original_factory': '0xaadf4',
            'event_top_opened': True}


def native_map(machine, fields):
    address = machine.allocate(40)
    machine.put(address + 32, '<f', 1)
    key = machine.allocate(24)
    for name, (tag, value) in fields.items():
        machine.string(key, name.encode())
        cell = machine.call(0x16014, address, key)
        if tag == 9:
            string = machine.allocate(24)
            machine.string(string, value.encode())
            value = string
        machine.put(cell, '<Qi4x', value, tag)
    return address


def verify_board(binary, snapshot):
    machine = Machine(binary, snapshot, None)
    machine.put(machine.base + 0x1090768, '<Q', machine.allocate(8))
    host, guest = 100000111, 100000222
    local_board = machine.allocate(0x70)
    wrapper, ok, code = (machine.allocate(size) for size in (16, 8, 8))
    machine.put(wrapper + 8, '<Q', machine.api)
    machine.put(ok, '<B', 1)
    machine.put(code, '<i', 200)
    observed = []

    def hook(cpu, pc, size, _):
        offset = pc - machine.base
        if offset == 0x4026a4:
            observed.append(cpu.reg_read(UC_ARM64_REG_X3))
        elif offset == 0x19e58:
            # The validated quest master lives outside this reply contract.
            machine.put(cpu.reg_read(UC_ARM64_REG_X0) + 0x80, '<I', cpu.reg_read(UC_ARM64_REG_X1))
        elif offset == 0xbbac6c:
            machine.string(cpu.reg_read(UC_ARM64_REG_X8), b'fixture')
        elif offset not in (0x40223c, 0x402528, 0xbbb428):
            return
        machine.finish_host()

    machine.u.hook_add(UC_HOOK_CODE, hook)

    def payload(user, rival, status):
        row = native_map(machine, {
            'id': (3, 71), 'user_id': (5, user), 'pvp_rank': (3, 5),
            'status': (3, status), 'room_name': (9, 'test-room'), 'room_key': (9, 'test-key'),
            'master_event_id': (3, 460401), 'quest_key': (3, 4604001), 'quest_level': (3, 1),
            'opponent_user_id': (5, rival), 'opponent_pvp_rank': (3, 0 if not rival else 5),
        })
        return native_map(machine, {'data': (11, row)})

    machine.call(0x443884, wrapper, payload(host, 0, 1), ok, code)
    board = machine.read(machine.api + 0xb48, '<Q')[0]
    assert machine.read(board + 0x14, '<B') == (1,)
    assert machine.read(board + 0x64, '<B') == (1,)
    party = machine.read(machine.api + 0xb8, '<Q')[0]
    assert machine.read(party + 0xa0, '<Q') == (host,)

    machine.call(0x443d58, wrapper, payload(host, guest, 3), ok, code)
    assert machine.read(machine.api + 0xb48, '<Q') == (board,)
    assert machine.read(board + 0x14, '<B') == (3,)
    assert machine.read(party + 0xa0, '<QQ') == (host, guest)
    assert machine.string_bytes(party + 0x38) == b'test-room'
    assert machine.string_bytes(party + 0x50) == b'test-key'

    machine.call(0xc8848, local_board, machine.map(machine.lookup(payload(guest, host, 3), 'data')))
    machine.put(machine.api + 0xb48, '<Q', local_board)
    machine.put(machine.api + 0xb8, '<Q', 0)
    machine.call(0x443d58, wrapper, payload(guest, host, 3), ok, code)
    guest_party = machine.read(machine.api + 0xb8, '<Q')[0]
    assert guest_party and machine.read(guest_party + 0xa0, '<QQ') == (host, guest)
    assert observed == [1, 1, 1]
    return {'host_board_created': True, 'host_poll_kept_host_slot': True,
            'guest_poll_created_matching_roster': True}


def verify_battle_room(binary, snapshot):
    identities = (100000111, 100000222)
    key = 'e3bf5481-7158-4cdf-ade7-cfc87e59f9a4'
    name = 'bob-' + key
    paths = []
    for host in (True, False):
        machine = Machine(binary, snapshot, None)
        machine.put(machine.base + 0x1090768, '<Q', machine.allocate(8))
        network = machine.allocate(0x500)
        local_state = machine.allocate(0x300)
        layer = machine.allocate(0x350)
        node = machine.allocate(0x20)
        wrapper, ok, code = (machine.allocate(size) for size in (16, 8, 8))
        machine.put(wrapper + 8, '<Q', machine.api)
        machine.put(ok, '<B', 1)
        machine.put(code, '<i', 200)
        local, opponent = identities if host else identities[::-1]
        machine.put(machine.api + 0x80, '<Q', local)
        observed = []

        def hook(cpu, pc, size, _):
            offset = pc - machine.base
            x0, x1 = (cpu.reg_read(reg) for reg in (UC_ARM64_REG_X0, UC_ARM64_REG_X1))
            if offset == 0x38454c:
                cpu.reg_write(UC_ARM64_REG_X0, network)
            elif offset == 0x10b3c:
                cpu.reg_write(UC_ARM64_REG_X0, local_state)
            elif offset == 0x3fdecc:
                cpu.reg_write(UC_ARM64_REG_X0, 1)
            elif offset in (0x125dc, 0x20b84):
                cpu.reg_write(UC_ARM64_REG_X0, 0)
            elif offset in (0x15a0ec, 0xafc174):
                cpu.reg_write(UC_ARM64_REG_X0, node)
            elif offset == 0x47334:
                machine.put(x0, '<QQQ', 0, 0, 0)
            elif offset == 0x19e58:
                machine.put(x0 + 0x80, '<I', x1)
            elif offset == 0xbbac6c:
                machine.string(cpu.reg_read(UC_ARM64_REG_X8), b'fixture')
            elif offset == 0xdaf01c:
                data = bytearray()
                while (byte := machine.read(x1 + len(data), '<B')[0]):
                    data.append(byte)
                    assert len(data) < 100
                machine.string(x0, bytes(data))
            elif offset in (0x384920, 0x384f84):
                observed.append('create' if offset == 0x384920 else 'join')
            elif offset not in (0x40223c, 0x402528, 0x4026a4, 0xbbb428, 0x3885fc, 0xd2d8, 0x38b1fc):
                return
            machine.finish_host()

        machine.u.hook_add(UC_HOOK_CODE, hook)
        row = native_map(machine, {
            'id': (3, 71), 'user_id': (5, local), 'pvp_rank': (3, 1),
            'status': (3, 1 if host else 4), 'room_name': (9, name), 'room_key': (9, key),
            'master_event_id': (3, 460401), 'quest_key': (3, 4604001), 'quest_level': (3, 2),
            'opponent_user_id': (5, opponent), 'opponent_pvp_rank': (3, 1),
        })
        machine.call(0x443884, wrapper, native_map(machine, {'data': (11, row)}), ok, code)
        party = machine.read(machine.api + 0xb8, '<Q')[0]
        assert machine.read(party + 0xa0, '<QQ') == (identities[0], 0 if host else identities[1])
        machine.call(0x6d3948, layer, 0)
        assert machine.read(network + 0x321, '<B') == (int(host),)
        assert machine.read(network + 0x324, '<B') == (2,)
        assert machine.read(network + 0x334, '<IB') == (4604001, 2)
        assert machine.string_bytes(network + 0x2a0) == name.encode()
        assert machine.string_bytes(network + 0x340) == key.encode()
        machine.call(0x384e6c, network)
        assert observed == ['create' if host else 'join']
        paths.extend(observed)
    return {'room_paths': paths, 'shared_room': True, 'native_pvp_mode': 2}


def verify_match_launch(binary, snapshot):
    machine = Machine(binary, snapshot, None)
    machine.put(machine.base + 0x1090768, '<Q', machine.allocate(8))
    scene, root, children = (machine.allocate(size) for size in (0x350, 0x240, 16))
    state, network, driver, ui_table, director = (
        machine.allocate(size) for size in (0xb0, 0x500, 32, 0x570, 0xb0)
    )
    machine.put(scene, '<Q', machine.base + 0x10c0850)
    machine.put(root, '<Q', ui_table)
    machine.put(ui_table + 0x160, '<Q', machine.base + 0x9f5438)
    machine.put(ui_table + 0x560, '<Q', machine.base + 0x9f5438)
    machine.put(root + 0x1b0, '<I', 0x320)
    machine.put(driver, '<Q', machine.base + 0x112af40)
    machine.put(machine.api + 0x10, '<Q', driver)
    machine.put(machine.api + 0x80, '<Q', 100000111)
    requests = []

    def hook(cpu, pc, size, _):
        offset = pc - machine.base
        if offset == 0x1e0a94:
            x0, x1, x3, x5, lr = (cpu.reg_read(r) for r in (
                UC_ARM64_REG_X0, UC_ARM64_REG_X1, UC_ARM64_REG_X3,
                UC_ARM64_REG_X5, UC_ARM64_REG_LR,
            ))
            assert x0 == driver and x3 == 100000111 and lr == machine.base + 0x41ad24
            assert machine.string_bytes(x1) == b'pvp-board'
            callback = machine.read(x5 + 24, '<Q')[0]
            assert machine.read(callback, '<QQ') == (machine.base + 0x11bde98, machine.api)
            requests.append('pvp-board')
        elif offset == 0xbbac6c:
            machine.string(cpu.reg_read(UC_ARM64_REG_X8), b'fixture')
        elif offset in (0x6d1618, 0x38454c, 0x10b3c, 0x900c, 0x6d5abc, 0x9ccc70):
            value = {0x6d1618: 1, 0x38454c: network, 0x10b3c: state,
                     0x900c: 460401, 0x6d5abc: 0, 0x9ccc70: director}[offset]
            cpu.reg_write(UC_ARM64_REG_X0, value)
        elif offset not in (0xa47970, 0xb6a9d8, 0x409af8, 0x6d36f8, 0x3885fc,
                            0x9f6dd4, 0x6d8620, 0xd3f8, 0x997090, 0xbbb428):
            return
        machine.finish_host()

    machine.u.hook_add(UC_HOOK_CODE, hook)
    panel = machine.call(0xaea14)
    assert machine.read(panel, '<Q') == (machine.base + 0x125c550,)
    machine.call(0x9f5438, panel, 0)
    machine.put(panel + 0x1b0, '<I', 0x32d)
    machine.put(panel + 0x320, '<Q', root)
    machine.put(children, '<QQ', root, panel)
    machine.put(scene + 0x188, '<QQ', children, children + 16)
    machine.call(0xadac8, scene, 0x32d, 0)
    assert requests == ['pvp-board']
    assert machine.read(scene + 0x318, '<I') == (0x32d,)
    assert machine.read(panel + 0x211, '<B') == (1,)
    assert machine.read(network + 0x481, '<B') == (1,)
    return {'original_match_panel_opened': True, 'native_driver_dispatched': True}


def verify_live_handoff(binary, snapshot):
    machine = Machine(binary, snapshot, None)
    machine.put(machine.base + 0x1090768, '<Q', machine.allocate(8))
    local, peer = 100000111, 100000222
    scene, vtable, network, event, packet, result = (
        machine.allocate(size) for size in (0x350, 0x170, 0x500, 0x30, 0x20, 0x10)
    )
    machine.put(scene, '<Q', vtable)
    machine.put(vtable + 0x168, '<Q', machine.base + 0x125dc)
    machine.put(machine.api + 0x80, '<Q', local)
    machine.put(network + 0x3b8, '<Q', local)
    machine.put(network + 0x3d0, '<Q', peer)
    requests, updates = [], []
    sender = peer

    def hook(cpu, pc, size, _):
        offset = pc - machine.base
        x0, x1 = (cpu.reg_read(reg) for reg in (UC_ARM64_REG_X0, UC_ARM64_REG_X1))
        if offset in (0x125dc, 0x10e464):
            cpu.reg_write(UC_ARM64_REG_X0, 1)
        elif offset == 0x1b7028:
            assert x0 == packet
            cpu.reg_write(UC_ARM64_REG_X0, 0x35)
        elif offset == 0x1b7030:
            cpu.reg_write(UC_ARM64_REG_X0, sender)
        elif offset == 0x38454c:
            cpu.reg_write(UC_ARM64_REG_X0, network)
        elif offset == 0x4093c0:
            assert x0 == machine.api
            ids = machine.read(x1, '<Q')[0]
            requests.append((cpu.reg_read(UC_ARM64_REG_LR) - machine.base, machine.read(ids, '<Q')[0]))
        elif offset == 0x4026a4:
            assert machine.string_bytes(x1) == b'GameApiEvent::availablePvpEventName'
            machine.put(event + 0x20, '<Q', result)
            machine.put(result + 8, '<B', cpu.reg_read(UC_ARM64_REG_X3))
        elif offset == 0x38b550:
            assert x0 == network
            updates.append('host-board-update')
        elif offset != 0x89150:
            return
        machine.finish_host()

    machine.u.hook_add(UC_HOOK_CODE, hook)
    machine.put(event + 0x20, '<Q', result)
    machine.put(result + 8, '<Q', packet)
    machine.call(0x6d5418, scene, event)
    sender = local
    machine.call(0x6d5418, scene, event)
    sender = 100000333
    machine.call(0x6d5418, scene, event)
    assert requests == [(0x6d54d0, peer)]

    wrapper, ok, code = (machine.allocate(size) for size in (16, 8, 8))
    machine.put(wrapper + 8, '<Q', machine.api)
    for accepted in (0, 1):
        machine.put(ok, '<B', accepted)
        machine.put(code, '<i', 200 if accepted else -1)
        machine.call(0x4444c8, wrapper, native_map(machine, {}), ok, code)
        machine.call(0x6d5630, scene, event)
        assert len(updates) == accepted
    return {'refresh_uses_slotted_opponent': True, 'availability_success_advances_host_board': True}


def verify_battle_profile_refresh(binary, snapshot):
    machine = Machine(binary, snapshot, None)
    local, peer = 100000111, 100000222
    gameplay, network, members, sortie = (machine.allocate(size) for size in (0xba0, 0x500, 16, 8))
    machine.put(machine.api + 0x80, '<Q', local)
    machine.put(gameplay + 0x2d1, '<B', 1)
    machine.put(network + 0x4b0, '<QQ', members, members + 16)
    machine.put(members, '<QQ', local, peer)
    machine.put(gameplay + 0xb90, '<QQ', sortie, sortie + 8)
    machine.put(sortie, '<Q', peer)
    requests = []

    def hook(cpu, pc, size, _):
        offset = pc - machine.base
        if offset == 0x10b3c:
            cpu.reg_write(UC_ARM64_REG_X0, gameplay)
        elif offset == 0x38454c:
            cpu.reg_write(UC_ARM64_REG_X0, network)
        elif offset == 0x900c:
            cpu.reg_write(UC_ARM64_REG_X0, 4604001)
        elif offset in (0x66409c, 0x1390c):
            cpu.reg_write(UC_ARM64_REG_X0, 0)
        elif offset in (0x4093c0, 0x41e4cc):
            assert cpu.reg_read(UC_ARM64_REG_X0) == machine.api
            begin, end = machine.read(cpu.reg_read(UC_ARM64_REG_X1), '<QQ')
            size = 2 if offset == 0x4093c0 else 1
            assert end - begin == size * 8
            requests.append((cpu.reg_read(UC_ARM64_REG_LR) - machine.base, machine.read(begin, '<' + 'Q' * size)))
        else:
            return
        machine.finish_host()

    machine.u.hook_add(UC_HOOK_CODE, hook)
    machine.call(0x6bef68, 0, 0)
    machine.call(0x6bf2ac, 0)
    assert requests == [(0x6bf168, (local, peer)), (0x6bf378, (peer,))]
    return {'native_battle_refresh_uses_retained_room_members': True,
            'sortie_refresh_uses_separate_profile_cache': True}


def verify_load_scene_profile_reply(binary, snapshot):
    machine = Machine(binary, snapshot, None)
    machine.put(machine.base + 0x1090768, '<Q', machine.allocate(8))
    scene, event, response = (machine.allocate(size) for size in (0x400, 0x28, 16))
    machine.put(event + 0x20, '<Q', response)
    calls = []

    def hook(cpu, pc, size, _):
        offset = pc - machine.base
        if offset == 0x6bf424:
            calls.append(cpu.reg_read(UC_ARM64_REG_X2))
        elif offset == 0x6ba288:
            calls.append('advance')
        else:
            return
        machine.finish_host()

    machine.u.hook_add(UC_HOOK_CODE, hook)
    for consumer in (0x6b7c68, 0x6b9410):
        machine.put(scene + 0x314, '<I', 0)
        machine.put(response + 8, '<B', 0)
        machine.call(consumer, scene, event)
        machine.put(scene + 0x314, '<I', 1)
        machine.put(response + 8, '<B', 1)
        machine.call(consumer, scene, event)
        assert machine.read(scene + 0x314, '<I') == (0,)
    assert calls == [100104, 'advance', 100104, 'advance']
    return {'successful_profile_callbacks_advance_both_load_paths': True}


def verify_unavailable_result(binary, snapshot):
    machine = Machine(binary, snapshot, None)
    machine.put(machine.base + 0x1090768, '<Q', machine.allocate(8))
    wrapper, result, ok, message = (machine.allocate(size) for size in (24, 8, 8, 24))
    machine.put(wrapper + 8, '<Q', machine.api)
    machine.put(result, '<Q', 0)
    machine.put(ok, '<B', 0)
    machine.string(message, b'Results unavailable')
    delivered = []

    def hook(cpu, pc, size, _):
        if pc - machine.base != 0x4026a4:
            return
        event, data, success = (
            cpu.reg_read(reg) for reg in (UC_ARM64_REG_X1, UC_ARM64_REG_X2, UC_ARM64_REG_X3)
        )
        delivered.append((machine.string_bytes(event), data, success))
        machine.finish_host()

    machine.u.hook_add(UC_HOOK_CODE, hook)
    machine.call(0x424d9c, wrapper, result, ok, message)
    assert len(delivered) == 1 and b'QuestResult' in delivered[0][0]
    assert delivered[0][1:] == (0, 0)
    assert machine.read(machine.api + 0x50, '<Q') == (0,)
    return {'unavailable_result_uses_native_error_event': True, 'no_result_cached': True}


def verify_battle_save_dispatch(binary, snapshot):
    machine = Machine(binary, snapshot, None)
    machine.put(machine.base + 0x1090768, '<Q', machine.allocate(8))
    gameplay = machine.allocate(0xa80)
    machine.put(gameplay + 0x2d1, '<B', 1)
    seen = []
    clear = 1

    def hook(cpu, pc, size, _):
        offset = pc - machine.base
        if offset == 0x2e244:
            cpu.reg_write(UC_ARM64_REG_X0, clear)
        elif offset == 0x40ad98:
            cpu.reg_write(UC_ARM64_REG_X0, 0)
        elif offset in (0x3ff82c, 0x40e5a4):
            caller = cpu.reg_read(UC_ARM64_REG_LR) - machine.base
            seen.append((offset, caller))
        elif offset not in (0x19d4c, 0x19fd8, 0x2d48c):
            return
        machine.finish_host()

    machine.u.hook_add(UC_HOOK_CODE, hook)
    machine.call(0x19c88, gameplay)
    clear = 3
    machine.call(0x19c88, gameplay)
    assert seen == [(0x40e5a4, 0x19d1c), (0x3ff82c, 0x19d0c)]
    return {'native_multi_and_solo_save_sites': True}


def verify_bob_result_fields(binary, snapshot):
    machine = Machine(binary, snapshot, None)
    machine.put(machine.base + 0x1090768, '<Q', machine.allocate(8))
    machine.put(machine.api + 0x48, '<QQQ', machine.api + 0x50, 0, 0)
    result, wrapper, argument, ok, message = (
        machine.allocate(size) for size in (0x330, 16, 8, 8, 24)
    )
    machine.call(0x1e0d58, result)
    machine.put(result + 0x60, '<I4xIB3xf', 913, 4604001, 2, 63.979)
    machine.put(result + 0x1b8, '<I', 460401)
    opponent = 100000222
    pvp = native_map(machine, {
        'result': (8, 1), 'score': (2, 987654), 'star': (2, 2), 'pvp_rank': (2, 7),
        'opponent_result': (8, 0), 'opponent_score': (2, 654321),
        'opponent_user_id': (2, opponent),
    })
    payload = native_map(machine, {'master_event_id': (2, 460401), 'pvp_result': (11, pvp)})
    machine.call(0x3fa3c8, result, payload)
    actual = machine.read(result + 0x2c8, '<IB3xQiiB7xQQ')
    assert actual == (
        460401, 1, 987654, 2, 7, 0, 654321, opponent
    ), actual
    delivered = []

    def hook(cpu, pc, size, _):
        if pc - machine.base == 0x4026a4:
            delivered.append(tuple(cpu.reg_read(reg) for reg in (UC_ARM64_REG_X2, UC_ARM64_REG_X3)))
            machine.finish_host()

    machine.u.hook_add(UC_HOOK_CODE, hook)
    machine.put(wrapper + 8, '<Q', machine.api)
    machine.put(argument, '<Q', result)
    machine.put(ok, '<B', 1)
    machine.call(0x424d9c, wrapper, argument, ok, message)
    machine.call(0x424d9c, wrapper, argument, ok, message)
    assert delivered == [(result, 1), (result, 1)]
    _, root, count = machine.read(machine.api + 0x48, '<QQQ')
    assert count == 1 and machine.read(root + 0x28, '<Q') == (result,)
    machine.call(0x400a04, machine.api)
    assert result in machine.frees
    return {'native_result_fields': ['result', 'score', 'star', 'pvp_rank',
                                      'opponent_result', 'opponent_score', 'opponent_user_id'],
            'original_result_callback_cached_and_released': True}


def verify_bob_hud_scores(binary, snapshot):
    machine = Machine(binary, snapshot, None)
    gameplay = machine.allocate(0xc30)
    left, right = (machine.allocate(0x88) for _ in range(2))
    local, peer = 100000111, 100000222
    machine.put(gameplay + 0x960, '<Q', left)
    machine.put(left + 8, '<Q', right)
    machine.put(left + 0x20, '<Q', local)
    machine.put(right + 0x20, '<Q', peer)
    machine.put(gameplay + 0x770, '<QQ', 20000, 10000)
    # Model only the encoded-number getter. The original HUD score function
    # performs UID lookup, coefficient application, subtraction and clamping.
    values = {left + 0x28: 500, left + 0x58: 20, right + 0x28: 60, right + 0x58: 50}

    def hook(cpu, pc, size, _):
        if pc - machine.base != 0x2dda4:
            return
        address = cpu.reg_read(UC_ARM64_REG_X0)
        cpu.reg_write(UC_ARM64_REG_X0, values[address])
        machine.finish_host()

    machine.u.hook_add(UC_HOOK_CODE, hook)
    assert machine.call(0x21b5c, gameplay, local) == 500
    assert machine.call(0x21b5c, gameplay, peer) == 60
    assert machine.call(0x21d94, gameplay, local) == 460
    assert machine.call(0x21d94, gameplay, peer) == 0
    return {'original_hud_scores_use_both_damage_counters': True}


def verify_bob_result_scene(binary, snapshot):
    machine = Machine(binary, snapshot, None)
    machine.put(machine.base + 0x1090768, '<Q', machine.allocate(8))
    scene, result, gameplay, record = (
        machine.allocate(size) for size in (0x3b0, 0x330, 0xa80, 64)
    )
    master = record + 16
    machine.put(record, '<4H', 8, 16, 0, 8)
    machine.put(master, '<i', 16)
    machine.put(master + 8, '<B', 12)  # Original one-on-one event category.
    machine.call(0x1e0d58, result)
    machine.put(result + 0x64, '<B', 2)
    machine.put(result + 0x68, '<I', 4604001)
    machine.put(result + 0x1e0, '<B', 1)
    gauge = machine.allocate(0x300)
    display_values = []
    transitions = []

    def hook(cpu, pc, size, _):
        offset = pc - machine.base
        returns = {0x3ffad4: result, 0x10b3c: gameplay, 0x900c: 460401,
                   0x66409c: machine.api, 0x20380: master, 0x5407c0: machine.api,
                   0x54ad28: 0, 0x540628: 0, 0x208e4: 0}
        if offset in returns:
            cpu.reg_write(UC_ARM64_REG_X0, returns[offset])
        elif offset in (0x730a64, 0x7310fc):
            transitions.append((offset, cpu.reg_read(UC_ARM64_REG_X0)))
            if offset == 0x730a64:
                assert cpu.reg_read(UC_ARM64_REG_X1) == result
        elif offset == 0x666b68:
            display_values.append(struct.unpack('<f', struct.pack('<I', cpu.reg_read(UC_ARM64_REG_S0)))[0])
        else:
            return
        machine.finish_host()

    machine.u.hook_add(UC_HOOK_CODE, hook)
    machine.call(0x72dafc, scene)
    machine.call(0x72e8f4, scene)
    assert transitions == [(0x730a64, scene), (0x7310fc, scene)], transitions

    # Execute the native rank gauge arithmetic with the old empty snapshots
    # and with the same saved rank before and after the match.
    for rank, total, threshold in ((0, 0, 0), (6, 1206, 1500)):
        machine.put(result + 0xc0, '<iii', rank, total, threshold)
        machine.put(result + 0xf8, '<iii', rank, total, threshold)
        machine.put(gauge + 0x2b8, '<ii', *machine.read(result + 0xc4, '<ii'))
        machine.u.reg_write(UC_ARM64_REG_X19, gauge)
        machine.call(0x666b44)
    assert math.isnan(display_values[0]), display_values
    assert math.isclose(display_values[1], 80.4, abs_tol=0.001), display_values
    return {'original_score_and_continue_dispatch': True, 'empty_rank_gauge_is_nan': True,
            'rank_gauge_with_saved_profile_is_finite': True}


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('binary', type=Path)
    parser.add_argument('snapshot', type=Path)
    args = parser.parse_args()
    print(json.dumps({'panel': verify_panel(args.binary, args.snapshot),
                      'event_top': verify_event_top(args.binary, args.snapshot),
                      'match_launch': verify_match_launch(args.binary, args.snapshot),
                      'board': verify_board(args.binary, args.snapshot),
                      'battle_room': verify_battle_room(args.binary, args.snapshot),
                      'live_handoff': verify_live_handoff(args.binary, args.snapshot),
                      'battle_profile_refresh': verify_battle_profile_refresh(args.binary, args.snapshot),
                      'load_scene_profile_reply': verify_load_scene_profile_reply(args.binary, args.snapshot),
                      'unavailable_result': verify_unavailable_result(args.binary, args.snapshot),
                      'battle_save_dispatch': verify_battle_save_dispatch(args.binary, args.snapshot),
                      'bob_result_fields': verify_bob_result_fields(args.binary, args.snapshot),
                      'bob_result_scene': verify_bob_result_scene(args.binary, args.snapshot),
                      'bob_hud_scores': verify_bob_hud_scores(args.binary, args.snapshot)}, indent=2))
