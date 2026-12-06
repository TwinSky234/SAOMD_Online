"""Execute build609's original tutorial-clear getter, with synthetic preferences.

Only the offline predicate, preferences service and formatting are host-bound.
The original offline shortcut, native exempt-type mask and saved-clear branch
execute unchanged. No phone, real save, account or network is accessed.
"""
import argparse
import json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import UC_ARM64_REG_X0, UC_ARM64_REG_X1, UC_ARM64_REG_X2, UC_ARM64_REG_X8
from verify_ios_character_hydration import Machine, NATIVE_SHA


def check(binary, snapshot):
    m = Machine(binary, snapshot, None)
    prefs, table = m.heap + 0xa000, m.heap + 0xb000
    getter = m.base + 0xd3f8
    m.put(prefs, '<Q', table)
    m.put(table, '<Q', getter)
    offline, saved, kind = True, False, 1
    queries = []
    manager,scene=m.heap+0xc000,m.heap+0xd000
    startup_requests=[]

    def cstring(address):
        out = bytearray()
        while len(out) < 100:
            byte = m.u.mem_read(address + len(out), 1)[0]
            if not byte:
                return bytes(out)
            out.append(byte)
        raise AssertionError('Unterminated synthetic preference key')

    def host(u, address, size, _):
        off = address - m.base
        if off == 0x554060:
            u.reg_write(UC_ARM64_REG_X0,manager)
            m.modeled.add('synthetic_tutorial_manager_singleton')
        elif off in (0x410468,0x411380):
            assert u.reg_read(UC_ARM64_REG_X0)==m.api
            startup_requests.append(hex(off))
            m.modeled.add('original_startup_request_boundary')
        elif off == 0x665198:
            assert u.reg_read(UC_ARM64_REG_X0) == m.master
            u.reg_write(UC_ARM64_REG_X0, int(offline))
            m.modeled.add('scoped_offline_predicate')
        elif off == 0xbbb428:
            u.reg_write(UC_ARM64_REG_X0, prefs)
            m.modeled.add('synthetic_preferences_singleton')
        elif off == 0x50194:
            assert cstring(u.reg_read(UC_ARM64_REG_X0)) == b'tutorial_clear_state_{0}'
            assert u.reg_read(UC_ARM64_REG_X1) == 0
            assert m.read(u.reg_read(UC_ARM64_REG_X2), '<I')[0] == kind
            m.string(u.reg_read(UC_ARM64_REG_X8), f'tutorial_clear_state_{kind}'.encode())
            m.modeled.add('format_preference_key')
        elif address == getter:
            assert u.reg_read(UC_ARM64_REG_X0) == prefs
            assert u.reg_read(UC_ARM64_REG_X2) == 0
            key = cstring(u.reg_read(UC_ARM64_REG_X1)).decode()
            assert key == f'tutorial_clear_state_{kind}'
            queries.append(key)
            u.reg_write(UC_ARM64_REG_X0, int(saved))
            m.modeled.add('synthetic_read_only_preference_getter')
        else:
            return
        m.finish_host()

    m.u.hook_add(UC_HOOK_CODE, host)
    original_api = bytes(m.u.mem_read(m.api, 0x1000))
    original_prefs = bytes(m.u.mem_read(prefs, 0x2000))
    exempt = {0, 10, 13, 16}
    cases = []
    for offline in (True, False):
        for saved in (False, True):
            for kind in range(20):
                queries.clear()
                result = m.call(0x4fdad4, kind)
                automatic = offline or kind in exempt
                assert result == int(automatic or saved), (offline, saved, kind, result)
                assert len(queries) == int(not automatic)
                cases.append(dict(offline=offline, saved_clear=saved, tutorial_type=kind,
                                  returned_clear=bool(result), preference_reads=len(queries)))
    assert bytes(m.u.mem_read(m.api, 0x1000)) == original_api
    assert bytes(m.u.mem_read(prefs, 0x2000)) == original_prefs
    # Execute InitializeScene's actual phase continuations. The offline
    # shortcut skipped both the tutorial fetch and the opening setup, even
    # though the original saved preference was false.
    startup=[]
    kind=2
    for offline in (True,False):
        for saved in (False,True):
            for continuation,initial,skipped,request in ((0x722234,11,14,'0x410468'),(0x7221f0,9,10,'0x411380')):
                startup_requests.clear();m.put(scene+0x308,'<B',initial)
                m.call(continuation,scene)
                skip=offline or saved
                assert m.read(scene+0x308,'<B')[0]==(skipped if skip else initial)
                assert startup_requests==([] if skip else [request])
                startup.append(dict(continuation=hex(continuation),offline=offline,saved_clear=saved,
                    next_phase=m.read(scene+0x308,'<B')[0],original_requests=startup_requests.copy()))
    assert bytes(m.u.mem_read(m.api, 0x1000)) == original_api
    return dict(native_sha256=NATIVE_SHA, getter='0x4fdad4', offline_return_site='0x4fdaf0',
                cases=cases, startup_continuations=startup,native_exempt_types=sorted(exempt), account_or_formation_accessed=False,
                synthetic_preferences_unchanged=True, physical_device_test=False,
                modeled=sorted(m.modeled))


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('binary', type=Path)
    p.add_argument('snapshot', type=Path)
    p.add_argument('--out', type=Path)
    a = p.parse_args()
    text = json.dumps(check(a.binary, a.snapshot), indent=2) + '\n'
    if a.out:
        a.out.write_text(text)
    print(text)
