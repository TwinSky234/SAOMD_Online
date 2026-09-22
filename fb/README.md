# FlatBuffer converter

`fb.py` is the uploaded converter. Its default text mode is XXTEA, using its existing key. `-u` selects plain UTF-8 and `-x` selects hex. Schemas now resolve beside `fb.py`, with `fb/schema/` retained as a fallback; an absent schema raises a clear error.

```bash
pip install -r requirements.txt
python fb/fb.py -j split_InstallTimeAssetPack/assets/character.bin -o character.json
python fb/fb.py character.json -o character.bin
# Explicit schema:
python fb/fb.py -j input.bin -s fb/character.schema -o output.json
```

The encoder is preserved, but unknown fields and incompatible schemas mean arbitrary assets are not guaranteed to round-trip without data loss. Keep the original binaries.

For database imports, use the bounds-checked batch reader:

```bash
python -m tools.decode_assets --output decoded
```

It follows these schemas and uses the key from `fb.py`. It validates offsets and encrypted string lengths, handles schema defaults, reports null/unknown fields, writes UTF-8 JSON plus hashes and a manifest, and skips files with missing schemas or unsupported `CCZp` containers. Unexpected decode errors return a nonzero exit status; `--allow-partial` explicitly allows a partial conversion. The importer separately requires `--allow-incomplete` when the manifest has gaps.

Current results and unresolved assets: [../docs/ASSET_REPORT.md](../docs/ASSET_REPORT.md).
