"""Normalize Frida 17.24.3 Windows graft records to Darwin's packed ABI.

Windows Gum emits 24-byte records (user_data at16); iOS Gum reads packed
20-byte records (user_data at12). Rewrite both table and literal references.
Only explicit-hook/no-import grafts are supported. Run before signing.
"""
from __future__ import annotations
import struct


def normalize(raw: bytes, expected_offsets: list[int]) -> tuple[bytes, list[dict]]:
    if raw[:4] != bytes.fromhex('cffaedfe'):
        raise ValueError('Expected thin little-endian ARM64 Mach-O')
    image = bytearray(raw)
    segments = []
    at = 32
    for _ in range(struct.unpack_from('<I', raw, 16)[0]):
        cmd, size = struct.unpack_from('<II', raw, at)
        if size < 8 or at + size > len(raw):
            raise ValueError('Invalid load command')
        if cmd == 0x19:
            name, va, vsize, off, fsize = struct.unpack_from('<16sQQQQ', raw, at + 8)
            segments.append((name.split(b'\0', 1)[0].decode('ascii'), va, vsize, off, fsize))
        at += size
    base = next(s[1] for s in segments if s[0] == '__TEXT')

    def fileoff(va):
        for _, addr, _, off, length in segments:
            if addr <= va < addr + length:
                return off + va - addr
        raise ValueError(f'Unmapped address {va:#x}')

    def rewrite_literal(pc, opcode, old_target, new_target):
        offset = fileoff(pc)
        word = struct.unpack_from('<I', image, offset)[0]
        if word & 0xff00001f != opcode:
            raise ValueError(f'Unexpected trampoline instruction at {pc:#x}')
        imm = (word >> 5) & 0x7ffff
        if imm & 0x40000:
            imm -= 0x80000
        if pc + imm * 4 != old_target:
            raise ValueError('Literal does not point to the expected Windows record')
        displacement = new_target - pc
        if displacement % 4 or not -(1 << 20) <= displacement < (1 << 20):
            raise ValueError('Darwin record is outside literal range')
        word = (word & ~(0x7ffff << 5)) | (((displacement // 4) & 0x7ffff) << 5)
        struct.pack_into('<I', image, offset, word)

    reports, found = [], []
    for name, va, _, off, length in segments:
        if not name.startswith('__FRIDA_DATA'):
            continue
        abi, count, imports, _, begin, end = struct.unpack_from('<4I2Q', raw, off)
        if abi != 1 or imports != 0 or begin != 0 or end != 0 or not count:
            raise ValueError('Only unused ABI1 explicit-hook tables are supported')
        if 32 + count * 24 > length:
            raise ValueError('Hook table exceeds segment')
        records = [struct.unpack_from('<III4xQ', raw, off + 32 + i * 24) for i in range(count)]
        if any(user for _, _, _, user in records):
            raise ValueError('Refusing an active hook table')
        if [x[0] for x in records] != sorted(set(x[0] for x in records)):
            raise ValueError('Unexpected Windows record stride or duplicate hooks')
        for i, (code, trampoline, flags, _) in enumerate(records):
            old_record = va + 32 + i * 24
            new_record = va + 32 + i * 20
            enter = (flags >> 17) & 0x7f
            leave = (flags >> 10) & 0x7f
            invoke = (flags >> 3) & 0x7f
            if (enter, leave, invoke) != (0, 20, 36):
                raise ValueError('Unsupported Frida trampoline template')
            pc = base + trampoline
            rewrite_literal(pc + 4, 0x18000010, old_record + 8, new_record + 8)
            rewrite_literal(pc + 12, 0x58000011, old_record + 16, new_record + 12)
            rewrite_literal(pc + leave + 4, 0x58000011, old_record + 16, new_record + 12)
            struct.pack_into('<IIIQ', image, off + 32 + i * 20, code, trampoline, flags, 0)
            found.append(code)
        image[off + 32 + count * 20:off + 32 + count * 24] = bytes(count * 4)
        reports.append(dict(segment=name, abi=abi, count=count, host_stride=24, ios_stride=20,
                            offsets=[hex(x[0]) for x in records]))
    if sorted(found) != sorted(expected_offsets):
        raise ValueError('Graft table does not match requested hook offsets')
    return bytes(image), reports
