"""Decode Cocos CCZ containers used by the supplied SAOMD build 555 assets.

The build's key initialization is at ARM64 VA 0xb0f1e0; the decoding
routine is at 0x1815c80. This does not modify APKs or unlock client features.
"""
import argparse
from functools import lru_cache
from pathlib import Path
import struct
import zlib

KEY_PARTS = (0xE32532DD, 0xD316D5ED, 0x365D36CC, 0xCB878271)
MASK = 0xFFFFFFFF


@lru_cache(maxsize=1)
def _key():
    words = [0] * 1024
    z = 0
    total = 0
    for _ in range(6):
        total = (total + 0x9E3779B9) & MASK
        e = (total >> 2) & 3
        for p in range(1024):
            y = words[(p + 1) % 1024]
            mix = (((z >> 5 ^ y << 2) + (y >> 3 ^ z << 4)) ^
                   ((total ^ y) + (KEY_PARTS[(p & 3) ^ e] ^ z)))
            z = words[p] = (words[p] + mix) & MASK
    return tuple(words)


def decode(data: bytes, max_output: int = 128 * 1024 * 1024) -> bytes:
    """Validate, decrypt and inflate one CCZ!/CCZp container with bounded output."""
    if max_output < 1:
        raise ValueError('max_output must be positive')
    if len(data) < 16:
        raise ValueError('Truncated CCZ header')
    magic, compression, version, checksum, _ = struct.unpack_from('>4sHHII', data)
    if magic not in (b'CCZ!', b'CCZp'):
        raise ValueError('Not a CCZ container')
    if compression != 0 or version > (0 if magic == b'CCZp' else 2):
        raise ValueError('Unsupported CCZ compression or version')
    if magic == b'CCZp':
        plain = bytearray(data)
        count = (len(plain) - 12) // 4
        key = _key()
        indices = list(range(min(count, 512)))
        indices.extend(range(512, count, 64))
        for k, i in enumerate(indices):
            offset = 12 + i * 4
            word = struct.unpack_from('<I', plain, offset)[0]
            struct.pack_into('<I', plain, offset, word ^ key[k % 1024])
        actual = 0
        for i in range(min(count, 128)):
            actual ^= struct.unpack_from('<I', plain, 12 + 4 * i)[0]
        if actual != checksum:
            raise ValueError('CCZp checksum mismatch: wrong key or corrupt asset')
        data = plain
    size = struct.unpack_from('>I', data, 12)[0]
    if size > max_output:
        raise ValueError('CCZ declared output exceeds limit')
    stream = zlib.decompressobj()
    try:
        output = stream.decompress(data[16:], size + 1)
    except zlib.error as exc:
        raise ValueError('Invalid CCZ zlib stream') from exc
    if len(output) != size or not stream.eof or stream.unused_data or stream.unconsumed_tail:
        raise ValueError('CCZ output size or stream boundary mismatch')
    return output


def encode_for_recovery(data: bytes, level: int = 9) -> bytes:
    """Recreate CCZp bytes for exact-manifest recovery, not guessed master data.

    Callers MUST compare output size and MD5 with a pinned original manifest.
    A round trip alone does not establish original content identity.
    """
    if not 0 <= level <= 9:
        raise ValueError('zlib level must be between 0 and 9')
    if len(data) > 128 * 1024 * 1024:
        raise ValueError('recovery input exceeds limit')
    output = bytearray(struct.pack('>4sHHII', b'CCZp', 0, 0, 0, len(data))
                       + zlib.compress(data, level))
    count = (len(output) - 12) // 4
    checksum = 0
    for i in range(min(count, 128)):
        checksum ^= struct.unpack_from('<I', output, 12 + 4 * i)[0]
    struct.pack_into('>I', output, 8, checksum)
    indices = list(range(min(count, 512))) + list(range(512, count, 64))
    key = _key()
    for k, i in enumerate(indices):
        offset = 12 + 4 * i
        word = struct.unpack_from('<I', output, offset)[0]
        struct.pack_into('<I', output, offset, word ^ key[k % 1024])
    return bytes(output)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('output', type=Path)
    args = parser.parse_args()
    output = decode(args.source.read_bytes())
    with args.output.open('xb') as file:
        file.write(output)
    print(f'Decoded {len(output)} bytes to {args.output}')


if __name__ == '__main__':
    main()
