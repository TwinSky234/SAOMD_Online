# Build 555 asset container decoding

The supplied ARM64 library initializes all four Cocos PVR/CCZ encryption key
parts at virtual addresses `0xb0f1e0`–`0xb0f21c`, calling the setter at
`0x1815f78`. The values are `e32532dd d316d5ed 365d36cc cb878271`.
The container routine at `0x1815b2c` calls the word decoder at `0x1815c80`.
These addresses apply only to the previously fingerprinted build 555 library
(SHA-256 `1028e0a87d64ab64ee1c2156e7fbcec93972e65ed653513ad661d82a67a4e9cc`).

`tools/ccz.py` implements the observed Cocos algorithm: generate a 1,024-word
key with six mixing rounds, XOR the first 512 words and then every 64th word
starting at word 512, verify the XOR checksum, and inflate the zlib payload.
The encrypted region starts at byte 12 and includes the declared output size.
Header fields are big endian; encryption words are little endian.
The corresponding engine reference is
[Cocos ZipUtils.cpp](https://github.com/cocos2d/cocos2d-x/blob/v3/cocos/base/ZipUtils.cpp).
The tool enforces a 128 MiB decoded-size limit and checks stream boundaries.

To decode an individual asset already extracted from an APK:

```powershell
python -m tools.ccz path/to/asset.csb decoded.csb
```

The output must not already exist. Source APKs and assets are never modified.
`tools.decode_assets` now unwraps CCZ containers automatically before applying
the supplied FlatBuffers schema and retains the original container source hash.

## Verification

All seven previously unsupported CCZp BIN containers decoded with valid
checksums and their supplied schemas: 290 additional top-level records.
The complete original 154-file conversion now yields 139 decoded files and
155,336 records, with 13 missing schemas and the same two schema errors.
Unknown schema fields remain explicitly omitted; these counts do not imply
complete semantic understanding. The hosted database import remains unchanged.

The complete APKs also yielded 123 verified English lottery assets: 12 CSB
layouts, 105 PNG images, and six other resources. Each passed the container
checksum, zlib integrity, and declared output size checks. Hashes and entry
paths are recorded in `ccz-asset-verification.json`; decoded art is not committed.
The character scout layout decodes to 136,428 bytes, SHA-256
`b859652d6452a9571f5d2a12fdd647c731eb5dc389be737e5d0635eb37a3e067`.
It contains the `button_lottery`, `button_crystal`, and `button_selection` nodes.

This resolves asset access, not the runtime scout lock. The offline driver
still has no-op scout methods, and the original client's request/response
adapter and translated BlueStacks execution remain unverified. No APK patch
or working in-game scout is claimed by this change.
