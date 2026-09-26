# Live Scout 3.3.1 device check

Overlay `downloads/SAOMD-Live-Scout-v3.3.1-StepUp-Fixes.zip` into the existing
`SAOMD-BlueStacks-Bridge-Test` folder. Keep the existing journal and SQLite
companion files. No APK or asset-pack reinstall is needed.

The Page 22 Promised Sword entry uses original `21181_scout_top_s.png`.
Its 591-character pool is a **personal mechanics test**, not a historically
verified Promised Sword pool. The old six-character pilot is inactive; its
draw history is retained. The new pilot starts at Step 1 independently.

Changes packaged here:
- Normal 1x / 25 alongside Step-Up 11x; a normal single does not advance steps.
- Update the native banner before opening the result screen, including the
  Step 2 → Step 3 retry-price transition from 250 to 200.
- Backend-persisted duplicate rewards, also passed into native result fields.
- Enable the original built-in Step label. Exact on-screen layout needs testing.
- Bounded read-only tracing of special reveal art and native result texture swaps.

The API is deployed at version 9. Health and authenticated read checks passed;
the fresh v2 quote was Step 1 / 125 with a 25-diamond single option and 591
pool entries. No draw was submitted during these checks.

## Device sequence

Run the existing Connect-BridgeProbe launcher with `-LiveScout -ArtPage 22` and
`-Seconds 900`. Use the Gadget token file for `-TokenFile`; enter the separate
private backend player token at its hidden prompt.

1. On Promised Sword, confirm the single button is 25 and Step 1 11x is 125.
2. Draw one single. The Step-Up must remain at Step 1 / 125.
3. Draw seven 11x Scouts, checking each confirmation against this table:

| Draw | Displayed step | Cost | Next step / cost |
|---:|---:|---:|---|
| 1 | 1 | 125 | 2 / 250 |
| 2 | 2 | 250 | 3 / 200 |
| 3 | 3 | 200 | 4 / 250 |
| 4 | 4 | 250 | 5 / 250 |
| 5 | 5 | 250 | 6 / 250 |
| 6 | 6 | 250 | 6 / 250 |
| 7 | 6 | 250 | 6 / 250 |

Step 5's final slot must be either 16005 or 26006 (both 6★). The complete
fresh test costs 1,650 backend diamonds. Stop and send the capture if the
confirmation/retry price differs from the expected current quote.

Upload the JSONL and screenshots of both buttons, Step 3's 200-diamond retry,
duplicate replacement rewards, and any remaining "dummy i" reveal.

## Known remaining work

The "dummy i" issue is not yet diagnosed conclusively. This package records
`scout-special-reveal-path` and `scout-reveal-texture-request` during the affected
reveal without altering its textures. The seven-story-image animation fallback
remains; it is separate from the correct original Scout banner artwork.

Duplicate credits apply to new v9 draws. Earlier v1 rewards have not been
backfilled. Item balances persist on the backend; Android saved item inventory
sync remains separate. This package never deletes or rewrites the Android roster.

Original asset investigation: `base.apk` and `split_config.xxhdpi.apk` contain
no `ui/lottery` assets. The original pack1 manifest lists the native UI buttons,
`lottery_s` atlas and character Scout CSB layouts. Neither of the two recovered
banner archives contains `images/lottery/step_up/` label art. Do not invent those
filenames or treat a banner picture as proof of original pool/rate rules.
