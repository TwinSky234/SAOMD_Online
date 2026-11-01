"""Run the unchanged iOS banner parser and position filter on synthetic data."""
import argparse
import json
from pathlib import Path
from unicorn import UC_HOOK_CODE
from unicorn.arm64_const import *
from verify_ios_character_hydration import Machine, NATIVE_SHA

def verify(binary, snapshot):
    m = Machine(binary, snapshot, None)
    payload = m.map(m.lookup(m.snapshot['map'], 'town_promos'))
    carrier, callback, table, status = [m.heap + n for n in (0x1000, 0x1800, 0x1900, 0x4800)]
    trap = m.stack + 0x300
    m.put(carrier + 40, '<Q', callback)
    m.put(callback, '<Q', table)
    m.put(table + 48, '<Q', trap)
    m.put(status, '<i', 200)
    m.put(m.base + 0x1090768, '<Q', m.heap + 0x9000)
    m.put(m.heap + 0x9000, '<Q', 0x17263548abcdef00)
    results, pointers = [], []
    def hook(u, address, size, _):
        if address == m.base + 0x89150:
            m.finish_host()  # diagnostic logging only
        elif address == trap:
            vector, ok = [u.reg_read(r) for r in (UC_ARM64_REG_X1, UC_ARM64_REG_X2)]
            assert m.read(ok, '<B') == (1,)
            start, end, cap = m.read(vector, '<QQQ')
            assert end - start == 16 and cap >= end
            for at in range(start, end, 8):
                obj = m.read(at, '<Q')[0]
                pointers.append(obj)
                results.append((m.read(obj, '<I')[0], m.read(obj + 4, '<B')[0], m.read(obj + 8, '<i')[0]))
            m.finish_host()
    m.u.hook_add(UC_HOOK_CODE, hook)
    before = bytes(m.u.mem_read(m.api, 0x700))
    m.call(0x5d0afc, carrier, 0, payload, status)
    assert results == [(10, 2, 1900000000), (15, 2, 1900000100)], results
    assert bytes(m.u.mem_read(m.api, 0x700)) == before
    # Verify the original Town caller's request and real filter, not a guessed layout.
    assert m.rva_read(0x14132c, '<I')[0] == 0x52800041  # mov w1,#2
    registry = m.allocate(16)
    m.put(registry, '<QQ', *pointers)
    m.put(m.api + 0x4b8, '<QQQ', registry, registry + 16, registry + 16)
    filtered = []
    for position in (1, 2, 3):
        output = m.allocate(24)
        m.u.reg_write(UC_ARM64_REG_X8, output)
        m.call(0x4127e0, m.api, position)
        start, end, _ = m.read(output, '<QQQ')
        filtered.append((position, (end - start) // 8))
    assert filtered == [(1, 0), (2, 2), (3, 0)], filtered
    # The Widget copies pointers, not records. Run that unchanged copy helper
    # with immutable presentation copies, then run the real GameApi deletion.
    assert m.rva_read(0x6137e4, '<I')[0] == 0x97f84d40  # bl426ce4
    owned = [m.allocate(12) for _ in pointers]
    for dst, src in zip(owned, pointers):
        m.u.mem_write(dst, bytes(m.u.mem_read(src, 12)))
    presentation = m.allocate(16)
    m.put(presentation, '<QQ', *owned)
    widget = m.allocate(24)
    m.call(0x426ce4, widget, presentation, presentation + 16)
    m.call(0x41294c, m.api)
    assert all(p in m.frees for p in pointers)
    for p in pointers:
        m.u.mem_write(p, b'\xdd' * 12)  # allocator reuse must not affect Widget
    begin, end, _ = m.read(widget, '<QQQ')
    retained = [m.read(at, '<Q')[0] for at in range(begin, end, 8)]
    assert retained == owned and not any(p in m.frees for p in retained)
    assert [(m.read(p, '<I')[0], m.read(p + 8, '<i')[0]) for p in retained] == [(10, 1900000000), (15, 1900000100)]
    return {'native_sha256': NATIVE_SHA, 'parser': '0x5d0afc',
            'native_banner_records': results, 'original_position_filter': filtered,
            'parser_account_memory_unchanged': True, 'real_account_used': False,
            'widget_pointers_survive_original_registry_delete': True,
            'physical_ui_verified': False, 'network': False, 'modeled': sorted(m.modeled)}

if __name__ == '__main__':
    p = argparse.ArgumentParser()
    p.add_argument('binary', type=Path)
    p.add_argument('snapshot', type=Path)
    p.add_argument('--out', type=Path, required=True)
    a = p.parse_args()
    a.out.write_text(json.dumps(verify(a.binary, a.snapshot), indent=2) + '\n')
    print('PASS: original banner parser/position filter; no real account or network.')
