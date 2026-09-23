import json
import pytest
from tools import split_upload


def test_roundtrip_and_corruption_never_publishes_partial_file(tmp_path, monkeypatch):
    monkeypatch.setattr(split_upload, 'CHUNK_BYTES', 8)
    original = tmp_path / 'assets.zip'; original.write_bytes(bytes(range(25)))
    parts = tmp_path / 'parts'
    manifest = split_upload.split(original, parts)
    assert len(manifest['parts']) == 4
    output = tmp_path / 'restored.zip'
    split_upload.join(parts, output)
    assert output.read_bytes() == original.read_bytes()
    (parts / 'part-00002.bin').write_bytes(b'corrupt!')
    damaged = tmp_path / 'damaged.zip'
    with pytest.raises(ValueError, match='Damaged'):
        split_upload.join(parts, damaged)
    assert not damaged.exists()
    assert not list(tmp_path.glob('.saomd-join-*'))


def test_manifest_cannot_read_arbitrary_paths_or_overwrite_files(tmp_path):
    original = tmp_path / 'assets.zip'; original.write_bytes(b'original')
    parts = tmp_path / 'parts'; manifest = split_upload.split(original, parts)
    with pytest.raises(FileExistsError):
        split_upload.join(parts, original)
    assert original.read_bytes() == b'original'
    manifest['parts'][0]['name'] = '../assets.zip'
    (parts / 'manifest.json').write_text(json.dumps(manifest))
    with pytest.raises(ValueError, match='Invalid part'):
        split_upload.join(parts, tmp_path / 'new.zip')
