# R5 R13 — Real original 24 KiB evidence reused: both Level DISPLAY paths byte-verified

**29 September 2026 SGT. Source-only; no user action.** This reuses the one-time ZIP ALREADY uploaded in the conversation, without asking for the original receiver data again, touching BlueStacks, performing a draw, editing a native save or accessing the backend.

## Actual original bytes inspected in this turn

The exact one-time archive `SAOMD-R5-Receiver-One-Time-Evidence.zip` has SHA256:

`50b0b30c72dcbe5ec14023845071d62379edabff5b856e0100628c2f271345f4`

Its original captured receiver `0x11ABC4C + 0x6000` (24,576 bytes) has SHA256 `a51bf6d7cfc01aba4c799e9e791ccaf21588cfa56392630adc94b4266d3f9f2e`; its separate Member Selection caller `0x11AC65C + 0xD0` (208 bytes) has SHA256 `c759fe547c878c2c890ab6f066291c56e2463f846884ecb93ad5a3a1f2077b72`. Both match the original ZIP manifest. Additionally, the independently retained 208-byte caller is **exactly identical** to the corresponding overlapping bytes in the larger receiver-neighbourhood window (offset `0xA10`).

All **12 of 12 original ARM64 words** already used as two R5 Level-display source guards match the ACTUAL captured original binary:

| Original actual code | First Level display path | Second Level display path |
|---|---|---|
| Original character-level field address | `0x11AED2C: ADD X0,X22,#0x70` | `0x11AF8D0: ADD X0,X25,#0x70` |
| Direct `BL` to native Level getter `0xB2D224` | `0x11AED30` | `0x11AF8D4` |
| Transfer getter result to original UI setter's W1 argument | `0x11AED34: MOV W1,W0` | `0x11AF8D8: MOV W1,W0` |
| Direct `BL` to original UI setter `0x1020C84` | `0x11AED40` | `0x11AF8E4` |

An independent direct ARM64 BL scan of the **entire retained original 24 KiB window** finds exactly two calls to Level getter `0xB2D224`, exactly two calls to UI setter `0x1020C84`, one call to catalogue-master getter `0xB2C9D0` at `0x11AF694`, and one shared global roster getter `0xDDA7F0` at `0x11AC684`. These are counts **inside the bounded retained window only**, not whole-game counts. Actual result is recorded in `docs/R5_R13_EXISTING_ORIGINAL_BOUNDED_LEVEL_ATTESTATION.json`, commit `b8723fff`. SHA of the independently generated local JSON proof was `a6fd61d6dcb97ad14f7db65b9d39ff8fdb33ea997715a9b06a31b90339e935f9`.

Reusable source-only verifier `tools/r5_verify_existing_receiver_evidence.py` commit `faac5195`, with overlapping-original-window guard fix `4ee6289a`, explicitly checks exact outer ZIP SHA, manifest provenance, embedded receiver/caller SHA, overlapping caller byte identity, the 12 original Level opcode words, original receiver/caller instructions, and eight expected direct BL targets. Its eight offline synthetic ZIP tests `tests/test_r5_verify_existing_receiver_evidence.py` commit `70c10781` and corrected overlapping-source fixture commit `d4ceaf78` validate rejection of altered bytes/hash/manifest/missing members/oversized original ZIP fields and protect against accidentally claiming a full original ELF proof. Initial CI detected a **test fixture error only**: it filled the caller bytes separately but not their real overlap within the 24 KiB receiver buffer. The verifier was hardened to explicitly cross-check overlap, and the synthetic fixture was corrected. Check the latest CI for d4ceaf78 or later; do not claim full workflow pass before GitHub reports success.

**Key limitation:** these proven instructions establish TWO original Level-to-UI-SETTER sequences, not gameplay Level1. The full actual getter body `0xB2D224`, all native combat/stat consumers, remaining five original screen entrypoints, and original direct wrapper at `0x11B9DB4` lie outside the retained 24 KiB binary. The `original_elf_sha256` in the bounded ZIP is a manifest claim, not an independent fresh rehash of the full historical ELF. R5's existing server Level1 may be reflected by the two guarded display-register overrides in source, but native DummyDriver Kirito remains generated Level70 for gameplay until a safe verified hydrator is built. Do not install an incomplete candidate or claim six-screen/native gameplay completion.

## One-pass original full ELF collector readiness

`tools/r5_one_pass_original_elf_evidence.py` is now bounded before use: commits `bf9f7d3e` / `dd294359` switched large Level/roster BL proximity analysis to bisect-indexed output capped at 512 examples per group and reject oversized ELF/APK ZIP entries. All **14 synthetic scanner tests passed** in GitHub Actions run `36548200848` on commit dd294359. This is ready for one read-only full original ELF pass **if/when its already-existing historical full ARM64 split is available**; no more tiny R4 receiver traces are useful. It does not accept an R4/R5-patched ELF whose full SHA differs.

**Unchanged remaining four release gates:** full original-screen attribution/rendering/counts; actual playable server Level1 and future model hydration; real explicit native Party/Favourite button→authenticated PUT→fresh verified profile; one pinned signed candidate with fresh read-only nine-split preflight, NEW explicit single-install approval, and acceptance. Existing v0.5a BASE and R4.4 ARM64 installation on 5595 untouched. Scout and charged draws OFF.
