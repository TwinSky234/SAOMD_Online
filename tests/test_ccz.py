from pathlib import Path
import struct
import zlib

import pytest

from tools.ccz import decode

ROOT = Path(__file__).resolve().parents[1]


def plain(payload, size=None):
    return struct.pack('>4sHHII', b'CCZ!', 0, 2, 0,
                       len(payload) if size is None else size) + zlib.compress(payload)


def test_plain_container_and_bounded_output():
    payload = b'layout' * 1000
    assert decode(plain(payload)) == payload
    with pytest.raises(ValueError, match='limit'):
        decode(plain(payload), max_output=20)
    with pytest.raises(ValueError, match='mismatch'):
        decode(plain(payload, size=2))
    with pytest.raises(ValueError, match='mismatch'):
        decode(plain(payload) + b'trailing')
    with pytest.raises(ValueError, match='mismatch'):
        decode(plain(payload)[:-2])


def test_real_encrypted_container_integrity():
    path = ROOT / 'split_InstallTimeAssetPack/assets/preload_announcement_policy.bin'
    if not path.exists():
        pytest.skip('Source asset not present')
    source = path.read_bytes()
    result = decode(source)
    assert len(result) == 320
    assert result[:4] == b'\x0c\x00\x00\x00'
    assert source == path.read_bytes()  # Decoder leaves input intact.
    damaged = bytearray(source)
    damaged[20] ^= 1
    with pytest.raises(ValueError, match='checksum'):
        decode(damaged)


@pytest.mark.parametrize('data', [b'', b'CCZp' + bytes(11), b'NOPE' + bytes(20)])
def test_invalid_header(data):
    with pytest.raises(ValueError):
        decode(data)
