"""Execute the original ARM64 quest-level comparator against shipped data.

This tests the comparator and catalog mismatch, not live quest entry.
"""
import argparse, hashlib, io, json, struct, sys
from pathlib import Path
from p436_story_master_contract import FB

def main():
    p = argparse.ArgumentParser()
    for name in ['game', 'levels', 'deps', 'report']:
        p.add_argument('--'+name, type=Path, required=True)
    a = p.parse_args(); sys.path.insert(0, str(a.deps.resolve()))
    from elftools.elf.elffile import ELFFile
    from unicorn import Uc, UC_ARCH_ARM64, UC_MODE_ARM
    from unicorn import arm64_const as R
    raw = a.game.read_bytes(); digest = hashlib.sha256(raw).hexdigest()
    assert digest == '76c67502ba8fac19d931c11bbfeaa3bbbbf83ead826c5ba6670b2ffe2ec72b44'
    levels = a.levels.read_bytes(); fb = FB(levels)
    quests = [t for t in fb.table_vector(fb.root(), 0) if fb.scalar_u32(t, 0) == 4202021]
    assert len(quests) == 1
    rows = fb.table_vector(quests[0], 1)
    assert len(rows) == 1 and fb.scalar_u8(rows[0], 1) == 2
    u = Uc(UC_ARCH_ARM64, UC_MODE_ARM)
    for s in ELFFile(io.BytesIO(raw)).iter_segments():
        if s['p_type'] == 'PT_LOAD':
            start = s['p_vaddr'] & ~4095
            end = (s['p_vaddr']+s['p_memsz']+4095) & ~4095
            u.mem_map(start, end-start); u.mem_write(s['p_vaddr'], s.data())
    heap = 0x50000000; data = 0x51000000; stop = heap+0xf000
    u.mem_map(heap, 0x10000); u.mem_map(data, (len(levels)+4095) & ~4095)
    u.mem_write(data, levels)
    slot = heap+0x100; key = heap+0x200
    u.mem_write(slot, struct.pack('<I', data+rows[0]-slot))
    cases = []
    for difficulty in [1, 2, 255]:
        u.mem_write(key, bytes([difficulty]))
        u.reg_write(R.UC_ARM64_REG_X0, key); u.reg_write(R.UC_ARM64_REG_X1, slot)
        u.reg_write(R.UC_ARM64_REG_X30, stop)
        u.emu_start(0xb2c908, stop, count=100)
        value = u.reg_read(R.UC_ARM64_REG_W0)
        value = value if value < 0x80000000 else value-0x100000000
        assert value == (-1 if difficulty < 2 else 0 if difficulty == 2 else 1)
        cases.append({'difficulty': difficulty, 'originalComparator': value, 'matches': value == 0})
    result = {'nativeSha256': digest, 'levelsSha256': hashlib.sha256(levels).hexdigest(),
        'questId': 4202021, 'catalogDifficulties': [2], 'cases': cases,
        'battleEntryVerified': False, 'runtimeContextReadbackPerformed': False,
        'nativeOrAccountWritten': False}
    a.report.parent.mkdir(parents=True, exist_ok=True)
    a.report.write_text(json.dumps(result, indent=2)+'\n')
    print(json.dumps(result))

if __name__ == '__main__':
    main()
