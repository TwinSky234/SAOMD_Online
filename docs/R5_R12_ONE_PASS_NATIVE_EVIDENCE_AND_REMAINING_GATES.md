# R5 R12 — One-pass pinned ORIGINAL ARM64 evidence for final screen/Level investigation

**Source-only checkpoint, 29 September 2026 SGT.** No original user APK was modified, no ADB/BlueStacks accessed, no player save touched, no Supabase call/deployment and no Scout/draw. Existing signed v0.5a BASE and R4.4 ARM64 on the user's nine-split emulator `127.0.0.1:5595` remain untouched.

## Why this is necessary and what it replaces

R5 R11 now has TWO independently scoped original-local-vector call paths into receiver `0x11ABC4C`:
- original observed Member Selection virtual call `0x11AC6DC` (return `0x11AC6E0`);
- original DIRECT local-copy/filter call `0x11B9DB4` (return `0x11B9DB8`) if nine actual original machine opcodes match at runtime.

The existing 24 KiB receiver-neighbourhood evidence and 1,937-line focused builder disassembly **do NOT contain the full original native Level getter body or a full callgraph of Town/Inventory/Party/Detail/Favourite**. Source-only mocks also cannot prove gameplay Level1, which is still locally generated Level70. Avoid more R4 reruns, repeated tiny receiver traces, guessing native screen identities or signing an unverified R5.

## Concrete new source tooling

`tools/r5_one_pass_original_elf_evidence.py` (commits `ed45ee2d`, `92706c93`, `cd0e219a`), tests `tests/test_r5_one_pass_original_elf_evidence.py` (commits `dac4d5b1`, `cfaecfcb`, `21180ee8`).

The script takes the ONE pinned historical **ORIGINAL** full ARM64 `libcocos2dcpp.so` (or a historical signed ARM64 split APK CONTAINING it); exact content SHA256 MUST be:
`71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952`.

One local, static, read-only pass rejects incorrect build/ELF/architecture/hash and compares known original direct BL instructions. It collects all whole-executable direct BL references to original native character master getter `0xB2C9D0`, **Level getter `0xB2D224`**, Level UI setter `0x1020C84`, shared roster getter `0xDDA7F0`, local-list copy `0xCB060C`, filters `0xFA14BC`/`0xFA697C`, sorter `0xFA6208`, common receiver `0x11ABC4C`, candidate row builder `0x13B8BD0`, nearby candidate native character loops and known original Member Selection / unproven direct wrapper entrypoints. It writes bounded executable HEX source windows around EVERY target and up to 192 BL callers per target. It mechanically correlates adjacent Level-getter → Level-UI-setter pairs and original global-getter → local-copy → filter → DIRECT receiver sequences, but explicitly labels **proximity only, not proof of a particular screen or Level1 gameplay**. It enforces the two original direct receiver BL xrefs from the one-time R5 manifest.

No third-party disassembler, ADB, Frida, signer, network, API token, native memory writer or installation functionality is used. Output must be a NEW JSON file: refuses overwriting earlier evidence.

**For the eventual single original-library evidence collection, NOT a request to run anything now:**

```powershell
python .\tools\r5_one_pass_original_elf_evidence.py `
  --original-arm64-split-apk "PATH_TO_EXISTING_ORIGINAL_ARM64_SPLIT.apk" `
  --output-json ".\reports\r5-one-pass-original-$(Get-Date -Format yyyyMMdd-HHmmss).json"
```

Alternatively supply `--original-elf "PATH_TO_EXISTING_ORIGINAL_libcocos2dcpp.so"`. The original historical lib's content is pinned by hash, so a recently re-signed or R4/R5-patched ARM64 binary with different ELF bytes will be REFUSED. Do not point it at the current modified v0.5a/R4.4 split.

This tool has been created/tested with synthetic AArch64 ELF fixtures and GitHub CI; **the full 40+ MB original ELF is not present in the chat's currently mounted files/repository**, so a real whole-ELF R12 report has NOT YET BEEN GENERATED. The earlier user-supplied one-time ZIP is preserved and reused; this new code is a targeted way to avoid repeated small observer runs when the original full ELF is available.

## Remaining four major gates before an R5 install is sensible

1. Prove remaining real native character-facing screen entrypoints/ownership and bind their owned-only original rendering/count paths; the two current receiver routes are not all six screens.
2. Prove and safely apply **playable**, authoritative server Level1 and stats/formation hydration, without pretending two cosmetic Level-text register overrides are enough; missing future owned native models must fail closed.
3. Wire actual original native Party/Favourite player-confirm buttons to existing single authorized `PUT` → freshly verified current account snapshot, without re-seeding starter Kirito or modifying original native saves.
4. Construct/review exact signed build-only R5, fresh read-only actual5595 nine-split and hash preflight, obtain NEW explicit user authorization for **ONE** inherited update, then run one device acceptance (the post-install six-screen gate already exists).

These are requirements, **not a reliable estimate of four messages or four test passes**. Two meaningful future external inputs at most are expected: (i) access to the ONE full original ELF/static report if needed for missing native provenance, and (ii) specific consent before any future real installation. No user download or emulator interaction is needed at this R12 source checkpoint.
