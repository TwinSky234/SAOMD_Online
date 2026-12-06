# Build-555 offline roster and scout integration

The offline character loader and the private backend allocate owned character IDs independently. Both can start at 1. Combining their inventories without reconciliation can make a scout response update the wrong character, because the native completion callback looks up characters by owned ID.

This investigation produces a **static roster candidate, not an exported save**. It does not import characters, alter the hosted scout pool, patch an APK, or change the emulator. The original Android app is still disconnected from the backend.

## Reproduce

From the repository root, with the analysis dependencies used by `tools.trace_arm64_client`:

```sh
python -m tools.trace_offline_roster /path/to/split_config.arm64_v8a.apk --output docs/native-offline-roster.json
python -m tools.build_offline_roster --decoded decoded --output docs/offline-roster-candidate.json
python -m pytest tests/test_offline_roster.py -q
```

The native trace rejects APKs whose SHA-256 differs from the supplied ARM64 build. The roster builder checks each decoded JSON against the conversion manifest. Its inputs are `infinity_used_ids`, `character`, and `character_max_level_rarity`.

## Evidence and limits

| Native location | Observation |
| --- | --- |
| `0x12be088` / `0x12be08c` | Offline loader calls selector with type 1. |
| `0x12bde14` | Selector uses master-data member `+0xa00`. |
| `0x12bdeb8` / `0x12bdef8` | Entry type is compared; object IDs are collected in source order. |
| `0x12be0f0` / `0x12be0f4` | Owned ID counter starts at 1. |
| `0x12be104` / `0x12be10c` | Character master lookup; missing master skips construction. |
| `0x12be148` | Counter is written to owned ID at character `+0x10`. |
| `0x12be16c` / `0x12be170` | Offline limit-break count is set to 4. |
| `0x12be1ec` / `0x12be1f8` | Computes then sets offline level. |
| `0xc6f994` / `0xc6f998` | Level formula is rarity base maximum plus five per limit break. |
| `0x12bec2c`–`0x12bec34` | Counter increments after successful construction. |

The filename pointer table maps `character.bin`, `character_max_level_rarity.bin`, and `infinity_used_ids.bin` to slots `0x21d58f0`, `0x21d5c00`, and `0x21d5dc8`. Their spacing matches master-data offsets `0x50`, `0x670`, and `0xa00` respectively. Identification of `+0xa00` as the infinity roster remains a static layout inference; it has not been verified on the running emulator.

The candidate has 954 type-1 references, of which 952 have character masters. Missing IDs `8464002` and `8464003` do not consume owned IDs. Candidate owned IDs therefore span 1–952. The reconstructed offline levels are 70, 80, 90, or 100 depending on rarity. These are **offline roster defaults**, not the level of a newly scouted character.

Of the 899 characters in the current personal rarity-4-plus pool, 896 already occur in this candidate. The other three need separate compatibility review:

| Master ID | Decoded name | Observation |
| --- | --- | --- |
| 90272116 | LLLL COLONQ | Sinon sprite; HP and attack fields all 4096. |
| 99999996 | Kirito | Rarity 6, Kirito sprite. |
| 99999997 | Sinon | Rarity 5, Sinon sprite. |

These observations do not prove that any entry is safe to scout or that it is an official scout entry. The current pool is a personal all-4-plus selection, not a reconstruction of an official banner.

## Required before merging inventories

A future client adapter must establish one owned-ID mapping before applying scout results. Simply offsetting new server IDs does not resolve duplicate masters, party references, equipment references, or already persisted responses. The backend currently represents one inventory row per player and master character, whereas the offline loader reconstructs objects independently.

Equipment is read from saved `DummyDriver::UserCharacterEquipment::{0}::{1}` keys. This roster report omits equipment, party selections, skill state, and other save data. Do not use it as a complete save or overwrite device state with it. A read-only runtime capture and a tested reconciliation strategy are still needed before installing a client bridge.
