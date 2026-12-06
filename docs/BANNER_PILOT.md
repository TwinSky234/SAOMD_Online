# Original in-game Scout artwork preview (v4)

The earlier pilot used announcement `scout_banner` art. v4 replaces it with the user's original `scout_top` PNGs, copied byte-for-byte from the two supplied archives. No resizing or generated images are used. Three character pages are enabled:

| Preview ID | Artwork | Exact source file | Size |
|---|---|---|---|
| 556001 | Start Dash Scout (HF & LS) | 20013_scout_top.png | 680 × 850 |
| 556091 | Through the Sunlight — Comeback | 21091_scout_top_s.png | 680 × 850 |
| 556109 | Catnap on a Starry Night — Return | 21511_scout_top_s.png | 680 × 760 |

These IDs are private preview IDs, not original lottery IDs. The newer Defiant June Bride and Seeker of Arcana pilot entries are replaced pending exact artwork matching. Catnap's supplied art is explicitly a Return variant, not proof of its original release offers. The `_s` suffix does not mean announcement art: inspected images are full portrait layouts.

`catalog/banner_pilot/scout_top_manifest.json` records archive members, hashes and visible featured names. These names are NOT verified full draw pools. Rates, off-banner entries, historical dates, prices and guarantees are not inferred from filenames. The 25-diamond native button is a nonfunctional placeholder: drawing and details are disabled in this preview. Live personal Scout remains a separate mode.

## Install and test

Extract `downloads/SAOMD-Scout-Top-v4.zip` over the existing helper directory, replacing its files. Run `tools/Run-BannerPreview.ps1 -Adb <Google adb.exe>`. The wrapper copies the three PNGs to the selected app's external-files folder, verifies local hashes, and starts a 120-second art preview. Defaults: test instance 127.0.0.1:5575 and Gadget token C:\SAOMD-Bridge-Build\bridge\gadget-token.txt. It does not need a backend player token or APK reinstall. Follow the launch/Enter prompt, open Scout, and swipe all three pages. Return the `scout-top-v4-*.jsonl` capture and screenshots.

The native resolver fix from v2/v3 is unchanged: only these three IDs at the two verified Scout UI call sites can replace the native-owned image path. Earlier device logs confirmed PNG/JPEG path routing and accessible external files; the three new PNG layouts still need device verification.

## Archive inventory

The two supplied ZIPs contain 1,665 PNG entries: 546 scout_top, 257 weapon_top, 563 announcement images, and 299 other graphics. These are file counts, not distinct banners or complete historical coverage. `catalog/extracted_art_index.json` records each member, dimensions, byte count and SHA-256. `tools/index_scout_art.py` reproduces that inventory and extracts only the three selected originals for this pilot. Source ZIPs and all unselected art remain in the user's supplied archives. Weapon artwork is indexed but weapon draws are not enabled by this change.
