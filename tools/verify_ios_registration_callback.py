"""Execute build609's registration callback clone/invoke/destructor, offline.

The actual callback moves its string argument and persists a registration flag
before dispatching success. UserDefaults and event delivery are observation
boundaries, not disk writes or a simulated online login. No player save is read.
"""
import argparse
import json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine, NATIVE_SHA


def check(binary, snapshot):
    reports = []
    for success, message in [(True, b''), (False, b''),
                             (False, b'Synthetic registration failure exceeds inline string capacity')]:
        m = Machine(binary, snapshot, None)
        original, flag, text, code = [m.heap + n for n in (0xa000, 0xa100, 0xa200, 0xa300)]
        defaults, table = m.heap + 0xb000, m.heap + 0xb100
        setter, flush = m.stack + 0x300, m.stack + 0x304
        writes, events, order = [], [], []
        m.put(defaults, '<Q', table)
        m.put(table + 0x38, '<Q', setter)
        m.put(table + 0x60, '<Q', flush)
        m.put(original, '<QQ', m.base + 0x11b8818, m.api)
        m.put(m.api + 0x80, '<Q', 77)
        m.put(m.api + 0x60, '<Q', m.heap + 0xc000)
        m.put(m.heap + 0xc000 + 0x90, '<I', 2)
        before = bytes(m.u.mem_read(m.api, 0x700))

        def observe(u, address, size, _):
            off = address - m.base
            if off == 0xbbb428:
                u.reg_write(UC_ARM64_REG_X0, defaults)
                m.modeled.add('UserDefaults_singleton')
            elif address == setter:
                assert u.reg_read(UC_ARM64_REG_X0) == defaults
                pointer = u.reg_read(UC_ARM64_REG_X1)
                key = bytes(u.mem_read(pointer, 128)).split(b'\0')[0].decode()
                writes.append(dict(key=key, value=u.reg_read(UC_ARM64_REG_X2)))
                order.append('persist_registration_flag')
                m.modeled.add('observe_UserDefaults_setBool_boundary')
            elif address == flush:
                assert u.reg_read(UC_ARM64_REG_X0) == defaults
                order.append('flush')
                m.modeled.add('observe_UserDefaults_flush_boundary')
            elif off == 0x3fc8c8:
                # String construction helper only; the original callback still
                # selects the real event symbol and success/error branch.
                pointer = u.reg_read(UC_ARM64_REG_X1)
                value = bytes(u.mem_read(pointer, 256)).split(b'\0')[0]
                m.string(u.reg_read(UC_ARM64_REG_X0), value)
                m.modeled.add('event_name_string_constructor')
            elif off == 0x4026a4:
                events.append(dict(name=m.string_bytes(u.reg_read(UC_ARM64_REG_X1)).decode(),
                    success=bool(u.reg_read(UC_ARM64_REG_X3)),
                    message=m.string_bytes(u.reg_read(UC_ARM64_REG_X2)).decode(),
                    code=u.reg_read(UC_ARM64_REG_X6) & 0xffffffff))
                order.append('dispatch_result')
                m.modeled.add('observe_event_dispatch_boundary')
            else:
                return
            m.finish_host()

        m.u.hook_add(UC_HOOK_CODE, observe)
        assert m.rva_read(0x11b8818 + 16, '<Q')[0] == m.base + 0x4272d4
        assert m.rva_read(0x11b8818 + 48, '<Q')[0] == m.base + 0x42732c
        clone = m.call(0x4272d4, original)
        assert clone != original and m.read(clone, '<QQ') == (m.base + 0x11b8818, m.api)
        # The original stack functor has gone before the asynchronous reply.
        m.u.mem_write(original, bytes(16))
        m.put(flag, '<B', int(success))
        m.put(code, '<i', 200 if success else -1)
        m.string(text, message)
        backing = m.read(text, '<Q')[0] if len(message) > 22 else None
        m.call(0x42732c, clone, flag, text, code)
        assert bytes(m.u.mem_read(text, 24)) == bytes(24), 'By-value string not moved'
        assert len(events) == 1 and events[0]['success'] == success
        assert events[0]['message'].encode() == message
        assert events[0]['code'] == (200 if success else 0xffffffff)
        assert order == (['persist_registration_flag', 'flush', 'dispatch_result'] if success else ['dispatch_result'])
        assert len(writes) == int(success)
        if success:
            assert writes[0]['value'] == 1
        if backing:
            assert backing in m.frees, 'Moved long message leaked'
        assert bytes(m.u.mem_read(m.api, 0x700)) == before, 'Registration changed profile/formation'
        assert m.read(m.heap + 0xc000 + 0x90, '<I')[0] == 2
        destroy = m.rva_read(0x11b8818 + 40, '<Q')[0] - m.base
        m.call(destroy, clone)
        assert clone in m.frees
        reports.append(dict(success=success, long_message=bool(backing), events=events,
            flag_writes=writes, callback_order=order, clone_destroyed=True,
            profile_and_formation_unchanged=True, modeled=sorted(m.modeled)))
    return dict(native_sha256=NATIVE_SHA, callback='0x42732c', clone='0x4272d4',
        cases=reports, actual_network=False, actual_UserDefaults_or_save_writes=False,
        physical_device_test=False)


if __name__ == '__main__':
    p = argparse.ArgumentParser()
    p.add_argument('binary', type=Path)
    p.add_argument('snapshot', type=Path)
    p.add_argument('--out', type=Path)
    a = p.parse_args()
    result = json.dumps(check(a.binary, a.snapshot), indent=2) + '\n'
    if a.out:
        a.out.write_text(result)
    print(result)
