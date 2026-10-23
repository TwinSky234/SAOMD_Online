"""Execute native startup callbacks against isolated event/save fixtures.

Only the listed function bodies execute. Platform, event dispatch and saved
preferences are explicit boundaries; this does not prove a live playthrough.
"""
import argparse
import json
from pathlib import Path
import struct
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import (UC_ARM64_REG_X0, UC_ARM64_REG_X1,
    UC_ARM64_REG_X2, UC_ARM64_REG_X5, UC_ARM64_REG_X8, UC_ARM64_REG_SP, UC_ARM64_REG_LR, UC_ARM64_REG_PC)
from trace_original_startup_callbacks import image, PIN


def execute(path, entry, ranges, *, step=0, success=True, cleared=False, patch=False):
    u = image(path)
    scene, event, result, manager = 0x10080000, 0x10081000, 0x10082000, 0x10090000
    sentinel, preferences, getter = 0x10002000, 0x100a0000, 0x10003000
    u.mem_write(event + 0x20, struct.pack('<Q', result))
    u.mem_write(result, struct.pack('<Q', result + 0x100))  # empty libc++ error string
    u.mem_write(result + 8, bytes([success]))
    u.mem_write(scene + 0x350, b'\x0b')
    u.mem_write(manager + 0x18, struct.pack('<I', 1))
    u.mem_write(preferences, struct.pack('<Q', preferences + 0x100))
    u.mem_write(preferences + 0x100, struct.pack('<Q', getter))
    if patch:
        if bytes(u.mem_read(0xfc553c, 4)).hex() != '887aef97':
            raise ValueError('unexpected tutorial bypass instruction')
        u.mem_write(0xfc553c, bytes.fromhex('00008052'))  # mov w0, #0, local callsite only
    u.reg_write(UC_ARM64_REG_SP, 0x10060000)
    u.reg_write(UC_ARM64_REG_LR, sentinel)
    u.reg_write(UC_ARM64_REG_X0, 1 if entry == 0xfc5510 else manager if entry == 0xe90b44 else scene)
    u.reg_write(UC_ARM64_REG_X1, event)
    u.reg_write(UC_ARM64_REG_X8, result)
    if entry == 0xe913bc:
        u.reg_write(UC_ARM64_REG_X0, step)
    if entry == 0x12c8340:
        closure = result + 0x300
        u.reg_write(UC_ARM64_REG_X5, result)
        u.mem_write(result + 0x20, struct.pack('<Q', closure))
        u.mem_write(closure, struct.pack('<Q', closure + 0x100))
        u.mem_write(closure + 0x130, struct.pack('<Q', getter))
    calls, events, preference_reads = [], [], []

    def hook(uc, address, _size, _):
        nonlocal step
        if address == sentinel:
            uc.emu_stop()
            return
        if any(start <= address < end for start, end in ranges):
            return
        x0, x1 = uc.reg_read(UC_ARM64_REG_X0), uc.reg_read(UC_ARM64_REG_X1)
        value = 0
        calls.append(hex(address))
        if address == 0xe8ea18:
            value = manager
        elif address == 0xfc5758:
            value = step
        elif address == 0xfc5888:
            step = x1
        elif address == 0xb0f9f8:
            data = bytes(uc.mem_read(x0, 12))
            events.append(dict(kind=data[0], payload=list(struct.unpack('<II', data[4:12]))))
        elif address == 0x180f85c:
            value = preferences
        elif address == 0xb2aaa4:
            key = b'tutorial_clear_state_1'
            target = uc.reg_read(UC_ARM64_REG_X8)
            uc.mem_write(target, bytes([len(key) * 2]) + key + b'\0')
        elif address == getter:
            if entry == 0x12c8340:
                error = uc.reg_read(UC_ARM64_REG_X2)
                events.append(dict(success=bool(uc.mem_read(x1, 1)[0]),
                                   error=struct.unpack('<I', uc.mem_read(error, 4))[0]))
            else:
                key = bytes(uc.mem_read(x1, 64)).split(b'\0', 1)[0].decode()
                preference_reads.append(key)
                value = int(cleared)
        elif address == 0xfc5510:
            value = int(cleared)  # fetch-handler test boundary; independently executed below
        elif address == 0x97aeb0:
            if x0 > 32:
                raise ValueError('unexpected dependency allocation')
            value = result + 0x1000
        elif address == 0xba3f5c:
            # Execute the real, shared offline getter instead of faking it.
            raise ValueError('offline getter must be included in executable ranges')
        elif address not in (0xba2194, 0xd5c188, 0xd5d4c8, 0xe90374,
                              0xe901ac, 0xbed7ac, 0xd0782c, 0xbecc70):
            raise ValueError('unmodeled native boundary ' + hex(address))
        uc.reg_write(UC_ARM64_REG_X0, value)
        uc.reg_write(UC_ARM64_REG_PC, uc.reg_read(UC_ARM64_REG_LR))

    u.hook_add(UC_HOOK_CODE, hook)
    u.emu_start(entry, sentinel + 4, count=12000)
    if u.reg_read(UC_ARM64_REG_PC) != sentinel:
        raise ValueError('callback did not return')
    dependencies = []
    if entry == 0xe913bc:
        begin, end = struct.unpack('<QQ', u.mem_read(result, 16))
        if end - begin > 32:
            raise ValueError('unexpected dependency vector')
        dependencies = list(struct.unpack('<' + 'I' * ((end - begin) // 4), u.mem_read(begin, end - begin))) if end > begin else []
    return dict(step=step, scene_state=u.mem_read(scene + 0x350, 1)[0], dependencies=dependencies,
                result=u.reg_read(UC_ARM64_REG_X0), events=events,
                boundary_calls=calls, preference_reads=preference_reads)


def verify(path):
    rows = {}
    for step in range(8):
        rows['intro_step_' + str(step)] = execute(path, 0xe90b44, [(0xe90b44, 0xe90ccc)], step=step)
        rows['intro_dependencies_' + str(step)] = execute(path, 0xe913bc, [(0xe913bc, 0xe91544)], step=step)
    for success in (True, False):
        label = 'success' if success else 'failure'
        rows['name_' + label] = execute(path, 0xbea9cc,
            [(0xbea9cc, 0xbeaaf8), (0xe90410, 0xe90464), (0xe90b44, 0xe90ccc)],
            step=3, success=success)
        rows['register_' + label] = execute(path, 0xbeab8c,
            [(0xbeab8c, 0xbeacd0)], success=success)
    for patch, clear in ((False, False), (True, False), (True, True)):
        key = 'tutorial_clear_' + ('candidate_' if patch else 'baseline_') + str(clear).lower()
        rows[key] = execute(path, 0xfc5510, [(0xfc5510, 0xfc55f4), (0xba3f5c, 0xba3f64)],
                            patch=patch, cleared=clear)
    for clear in (False, True):
        rows['fetch_tutorial_' + str(clear).lower()] = execute(path, 0xbe9d94,
            [(0xbe9d94, 0xbe9de8), (0xe8f2e4, 0xe8f2ec), (0xe90530, 0xe90538)], cleared=clear)
    rows['start_tutorial_intro'] = execute(path, 0xbe9de8, [(0xbe9de8, 0xbe9ec0)])
    rows['offline_driver_acknowledgement'] = execute(path, 0x12c8340, [(0x12c8340, 0x12c83a4)])
    assert rows['name_success']['step'] == 4
    assert rows['name_failure']['step'] == 3
    assert rows['register_success']['scene_state'] == 5
    assert rows['register_failure']['scene_state'] == 11
    assert rows['tutorial_clear_baseline_false']['result'] == 1
    assert rows['tutorial_clear_candidate_false']['result'] == 0
    assert rows['tutorial_clear_candidate_true']['result'] == 1
    assert rows['fetch_tutorial_true']['scene_state'] == 14
    assert '0xe901ac' in rows['fetch_tutorial_false']['boundary_calls']
    assert '0xbed7ac' in rows['start_tutorial_intro']['boundary_calls']
    assert rows['offline_driver_acknowledgement']['events'] == [dict(success=True, error=0)]
    for step in range(8):
        assert rows['intro_dependencies_' + str(step)]['dependencies'] == (list(range(1, 4)) if step < 2 else list(range(1, 9)) if step < 4 else [])
    return dict(scope='isolated-build555-native-startup-callbacks', elf_sha256=PIN,
                cases=rows, live_game_executed=False, account_state_changed=False,
                boundary_note='Real callback bodies; fixture event data, preferences, singleton and dispatch boundaries.')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('elf', type=Path)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    report = verify(args.elf)
    args.output.write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    print(json.dumps(report, indent=2))
