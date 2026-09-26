# SAOMD Project State / Handoff

Last updated: 2026-09-27 (Singapore time)

## Purpose

Restore Sword Art Online: Memory Defrag (SAOMD) for personal use, using the original build-555 Android client where possible.

Current order of work:
1. Restore Scout / gacha with original artwork and historically verified banner rules.
2. Keep player inventory, wallet, retries, and duplicate handling persistent through the private Supabase backend.
3. Expand historical banners only when pool/rates/prices are sufficiently verified.
4. After Scout restoration is stable, connect solo online ranking to the original client.

This is the canonical cross-chat handoff. Read it first in a new SAOMD chat and update it after every meaningful milestone, device test, deployment, verified banner, important failure, or priority change.

## Current continuation — v3.3.1 (2026-09-27 Singapore)

This section supersedes the older v3.3.0 readiness/next-step notes below.

Latest user/device report, recovered from conversation context:
- Six-character pilot repeats too frequently.
- 5★/6★ duplicates show no replacement crystals.
- Result retry shows 250 while the next Step 3 banner says 200.
- Reveal animation shows a "dummy i" placeholder.
- Wants normal single Scout alongside Step-Up 11x and original Step-Up UI.

Observed live state before this continuation:
- v1 pilot is inactive, with four saved draws costing 825 total.
- v2 pilot was already active with 591 characters and no saved draws.
- Database item_inventory table already exists and denies anon/authenticated table reads.
- API was still version 8, missing the committed side-draw/item-reward implementation.
- Branch head 86b1672 had passing push/PR CI; published v3.3.0 ZIP was stale.

Completed in this continuation:
- Deployed the already CI-tested API implementation as version 9; health returned ok.
- Authenticated read checks confirmed wallet 5,450, v2 Step 1 / sequence 1 / 125, single option 25, 591 normal-rate entries, and a working item-inventory endpoint. No draws were submitted.
- Packaged the current single + Step-Up bridge, native next-price refresh, duplicate reward delivery and durable journal recovery.
- Package: downloads/SAOMD-Live-Scout-v3.3.1-StepUp-Fixes.zip; SHA-256 10571cdcf12be208abee9dada3bb11076d0973d8cacada0e82be3d8823df1638. Rebuild with python tools/package_live_scout.py; CI verifies byte-for-byte reproducibility.
- Enabled native built-in Step label via nonzero step_type; no invented external label image. Static build-555 evidence: parser c5e60c–c5e714; native renderer 113a1d4/113a210 rejects empty step_type and 113a548–113a588 renders Step{}.
- Added read-only reveal diagnostics at the two verified special-art and texture-swap call sites. Logs are bounded, asset-path-only, and never change textures.
- Captured the existing 591-character personal contract in catalog/step_up_pilot/promised_sword_21181_personal_v2.json, with an exact roster/rates/guarantee/repeat regression test.
- 20 targeted Node tests passed locally, including price transition 250 → 200.
- Removed the completed temporary CI native/base-APK extraction job. Those APKs contained no ui/lottery assets; pack1 manifest does contain ui/lottery textures and layouts.
- Corrected the published v3.3.1 ZIP from the canonical GitHub branch bytes after the reproducibility gate exposed trailing-newline drift in retrieved source files.

Current pilot identity:
- Page 22; client ID 600253; source 21181; original 21181_scout_top_s.png.
- Backend personal-stepup-pilot-21181-v2; revision 1; helper 3.3.1.
- Personal mechanics test only: 591-character pool is NOT a historical Promised Sword pool.
- Normal single: 25; does not advance the Step-Up sequence.
- 11x costs: 125, 250, 200, 250, 250, 250; Step 6 repeats.
- Synthetic normal-slot rarity totals: 2★ 65%, 3★ 25%, 4★ 4%, 5★ 3%, 6★ 3%.
- Step 3 raises total 6★ to 4.5%; Step 6 to 6%, reducing the 2★ total accordingly.
- Step 5 final slot guarantees one of 16005/26006. All 591 IDs are in the full 952 roster.
- Backend duplicate rewards now persist atomically: 2★/3★/4★/5★ -> item 2003 amounts 1/2/50/100; 6★ -> attribute-specific item 2501–2507, amount 100.
- These new credits apply to new API-v9 draws; old v1 draws have not been retroactively changed. Backend items are not yet synchronized into the Android saved item inventory.

Device verification still required:
- v3.3.1 normal single + Step-Up layout, native Step label, result retry price, replacement rewards and Step 5/6 behavior.
- "dummy i" is NOT fixed or diagnosed conclusively. Capture scout-special-reveal-path and scout-reveal-texture-request during an affected reveal.
- Seven story-image animation stills remain a temporary fallback; recovered scout_top banner art remains original.
- Event rate multipliers are configuration facts; a short random sample cannot statistically verify them.

Immediate next steps:
1. Overlay downloads/SAOMD-Live-Scout-v3.3.1-StepUp-Fixes.zip into the existing helper folder. Preserve scout-live-journal.sqlite and its companions.
2. Run LiveScout ArtPage 22; test one 25-diamond single (step stays 1), then Steps 1–6 and one repeat of Step 6. Entire fresh test costs 1,650 backend diamonds.
3. Inspect capture/screenshots for result delivery, exact quoted/debited prices, final-slot guarantee, sequence 7 staying on Step 6, duplicate reward fields, unchanged local roster, and any dummy-art trace.
4. Resolve remaining reveal/UI asset issues from evidence; do not claim full visual restoration before device confirmation.
5. Resume verified historical bulk population after mechanics are stable; keep incomplete variants disabled and ranking afterward.

## Current continuation — v3.3.1 device verification / bulk population handoff (2026-09-27 Singapore)

This section supersedes the earlier v3.3.1 device-verification TODOs above.

Device capture:
- `scout-stepup-v331-20260927-050458.jsonl`
- User screenshots confirm the original Promised Sword Step-Up banner UI and native Step label render.
- Step-Up progression was device-verified at 125 -> 250 -> 200 -> 250 -> 250 -> 250 diamonds.
- Sequence 7 correctly remained on Step 6 at 250.
- Step 5 delivered 6★ Sortiliena (26006), satisfying the configured 16005/26006 final-slot guarantee.
- A 25-diamond side single was then drawn with `sequence: null` / `sideOption: true`; it did not advance the Step-Up sequence.
- Every delivered draw reported `localCharactersUnchanged: true`.
- Duplicate replacement rewards were emitted and persisted by the backend, including 6★ attribute replacement item rewards.

Remaining visual defect:
- The special 5★/6★ reveal still displays the gray `dummy i` placeholder.
- The new diagnostics isolated the failure boundary: affected results report `scout-special-reveal-path` with `path: null` / `empty: true`, followed by a character texture request such as `images/character/character_16005_4.png` or `character_26006_4.png`.
- This reveal-only defect does not block draw delivery, Step-Up progression, wallet charging, duplicate rewards or result-grid rendering. Keep it as a separate visual-restoration task.

Bulk historical population milestone:
- The live historical banners 20011, 20023 and 20033 were exported into canonical contracts under `catalog/historical_verified/`.
- Canonical files: `20011.json`, `20023.json`, `20033.json`.
- This makes the existing bulk compiler usable against real verified production contracts rather than an empty contract directory.
- Continue by recovering/validating historical families in bulk. Only source-backed complete contracts become executable; partial rate-up/Step-Up variants remain view-only.
- Do not restore banners by guessing missing rates, pools, guarantees, prices or repeat rules.

Immediate next objective:
1. Automate the full recovered Scout-art inventory into a research/population queue.
2. Promote complete source-backed normal and Step-Up contracts into `catalog/historical_verified/` in batches.
3. Compile validated batches through `tools/compile_historical_population.py` and populate the private backend.
4. Keep incomplete identities visible but draw-disabled.
5. Return to the `dummy i` special reveal after bulk Scout population is substantially complete, unless it begins affecting result delivery.

## Source locations

Repository:
- https://github.com/TwinSky234/SAOMD_Online
- Active restoration branch: `codex/personal-backend`
- Source/original-material branch: `main`
- Working PR: #1 — `Add asset-backed personal database, gacha and solo-ranking API`

Shared Drive source folder:
- https://drive.google.com/drive/folders/1fBo2BB8QZ3bcRRl7cpH5b2Qhhpi3zEGK

Drive contains:
- `split_InstallTimeAssetPack.apk` (~1.41 GB)
- `split_InstallTimeAssetPack2.apk` (~894 MB)
- `split_InstallTimeAssetPack3.apk` (~525 MB)
- `Extracted.zip` (~308 MB)
- `Extracted2(001 ownards).zip` (~134 MB)
- `Extracted3(051 ownards).zip` (~174 MB)

Do not ask the user to upload these again unless a genuinely new file is required.

## Branch / recent milestone state

The branches are intentionally diverged because additional original/source files were later uploaded to `main` while restoration continued on `codex/personal-backend`.

Recent restoration commits:
- `8a9a6cb0f4346f2dd33bbcdbf332ed6ec676e2fe` — repair corrupted Scout art page helper
- `bc697a35b9a93ce9439afb65bd13a0509e47276a` — prepare ALfheim Reborn 20023 device verification
- `2bc091487dd5c347eb72e22b8790b5b5a76b1785` — correct Live Scout historical-capability guidance
- `97a5af6451f31f11af89650c9ff08ef4c41536d1` — add Live Scout v3.2.5 ALO 20023 overlay package
- `2c2112edb10dc339c10539a0ea58f568224321f3` — lock the full ALO 20023 pool and host capability test
- `21b20353c0166da49e7c7c5dc08677a98d89ae7c` — record device-verified ALO 20023
- `bb3a3016afae4b5c80f70fa689eb92c9b843e7d0` — recover verified base Refreshing Wind Scout 20033
- `4cca2674e3622f05dd1bb07cd76bd3e7c988262f` — bump Live Scout helper to v3.2.6 for 20033 device verification
- `cf58812eeb0c06d2665356e89ddbb7794e73a237` — expose generic validated historical Step-Up capabilities and add native Step-Up pilot tests
- `cb1ff9cf4eaf0aa09e2ec3b221e827f92efbc364` — harden Step-Up durable retry after a committed response is lost

Known CI:
- repair commit push run #186: SUCCESS
- v3.2.5 package commit push run #194: SUCCESS
- latest 20023 pool-capability commit push run #196: SUCCESS (pytest, client/Node checks, asset verification, DB export/import, and Edge API tests all passed).
- Refreshing Wind recovery commit push run #204: SUCCESS.
- v3.2.6 helper bump push run #206: SUCCESS.
- bulk compiler fix / Step-Up integration push #236 and PR #237: SUCCESS.
- Step-Up retry-hardening push #244 and PR #245: SUCCESS.

Treat:
- `main` + Drive as source/original material
- `codex/personal-backend` as the active restoration implementation

Do not replace the restoration branch with `main`.

## Backend / Supabase state

Supabase:
- project ref: `dwttylsjxqgpukszxayf`
- project name: `SAOMD`
- region: Singapore / `ap-southeast-1`
- status observed: active / healthy
- Edge API: `https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-api`
- `saomd-api` deployed active at version 9 on 2026-09-27 for normal single side draws and atomic duplicate-item rewards; existing private token authentication is preserved
- API uses the private player bearer-token hash; never expose or commit the player token.

Imported master data:
- 132 decoded sources
- 155,046 top-level records
- 955 characters
- 2,810 equipment records
- 6,096 quests

Implemented backend features:
- private player-token authentication
- Diamonds / wallet
- atomic character draws
- inventory ownership and duplicate copy counts
- draw history
- retry / idempotency handling
- stable native inventory IDs
- player-state snapshots
- build-555 local roster merge
- historical banner capability contract
- solo ranking persistence / run history / quest clear counters

## Original client / emulator

Original client:
- package: `com.bandainamcoent.saomdeu`
- version: 3.0.2
- build: 555

Emulator:
- BlueStacks Pie 64-bit
- offline battles are working

Important native findings:
- startup selects `DummyDriver` in offline mode
- Scout footer has a separate native lock; a blanket offline-mode toggle is not enough
- original DummyDriver Scout list/detail/draw handlers return immediately
- single and eleven Scout button paths are identified
- native Scout result layout, character hydration, wallet behavior, and artwork resolution are traced

## Asset state

All three original asset packs were received and verified.

Verification:
- 41,922 asset paths
- 41,925 manifest digest entries
- zero verification errors
- original 154 BIN files matched expected data

Scout artwork:
- correct in-game Scout banner art is `scout_top`
- `scout_banner` is announcement/promotional art, not the main in-game banner
- recovered historical Scout art is indexed in the repository
- do not generate substitute art when original recovered art exists

## Runtime roster / inventory sync

Verified build-555 runtime capture:
- 952 unique local character objects
- owned IDs 1–952
- 952 unique character masters
- levels:
  - 896 at level 100
  - 32 at level 90
  - 22 at level 80
  - 2 at level 70

Static roster file:
- `client/client555_roster.json["masters"]` = full 952 build-555 masters
- `client/client555_roster.json["pool"]` = 896 Personal Scout-compatible masters only

Important:
- historical capability validation must use the full runtime/local 952 set, not the 896 Personal Scout pool.

Inventory merge:
- additive only
- does not delete server-only rows
- does not overwrite Android save
- preserves existing backend copy counts
- level uses max(existing, local)
- the 952-character baseline merge was confirmed working

## Personal Live Scout

Personal banner:
- backend ID: `personal-client555`
- compatible pool: 896 client-present characters
- personal-server rates, not official historical rates
- single: 25 diamonds
- 11x: 275 diamonds

Device-confirmed:
- Scout entry works through helper
- backend initialization works
- wallet sync works
- single draw works
- 11x draw works
- native results are delivered to original client
- local offline character objects stay unchanged
- durable SQLite journal protects retries/idempotency

Journal:
- `scout-live-journal.sqlite`
- never delete it merely to recover from an interrupted draw

## Historical Scout capability system

Historical gallery entries are identity-bound by:
- client gallery ID
- original source target ID
- exact `scout_top` art filename
- backend banner ID
- rule revision
- configured draw option / exact total cost

An art entry can be visible but remains view-only unless the hosted backend exposes an exact verified capability.

Client behavior:
- base gallery entries are generated with price 0
- verified hosted capabilities decorate only matching entries with valid 1x/11x prices
- unverified historical entries remain blocked
- host verifies the historical pool is a subset of the full local runtime roster

Historical duplicate presentation currently used for verified early 2★/3★/4★ duplicate results:
- item ID 2003 (Hacking Crystal)
- 2★ duplicate -> 1
- 3★ duplicate -> 2
- 4★ duplicate -> 50

## Start Dash family

Recovered:
- 20011 — Launch Event
- 20012 — SAO Saga Rate-Up
- 20013 — HF & LS Saga Rate-Up
- 20014 — ALO & GGO Saga Rate-Up

### 20011 — DEVICE VERIFIED

Backend ID:
- `historical-start-dash-20011-v1`

Pool:
- 64 total
- 13 x 4★
- 30 x 3★
- 21 x 2★

Rates:
- 4★: 4%
- 3★: 25%
- 2★: 71%

Prices:
- 1x: 25
- 11x: 250

Confirmed on BlueStacks:
- historical draw flow works
- 11x charges 250 rather than the Personal Scout 275
- displayed `1 Extra Try` does not add another 25 charge
- historical rarity preservation works
- duplicate Hacking Crystal presentation was added and tested

### 20012 / 20013 / 20014 — VIEW ONLY

Artwork identities and featured groups are known, but exact featured/non-featured redistribution is not independently verified.

Do not activate these by guessing missing rate-up weights.

## ALfheim Online Reborn family

Recovered:
- 20021 — Kirito & Asuna Rate-Up
- 20022 — Silica / Lisbeth / Sinon Rate-Up
- 20023 — Water ALO Characters

### 20021 / 20022 — VIEW ONLY

Original art identity and featured new 4★ groups are known.

Keep disabled until their additional rate-up redistribution is recovered exactly.

### 20023 — DEVICE VERIFIED PLAYABLE

Identity:
- client gallery ID: `600006`
- source target ID: `20023`
- art file: `20023_scout_top.png`
- installed art path:
  `/sdcard/Android/data/com.bandainamcoent.saomdeu/files/historical-assets/images/lottery/002/20023_scout_top.png`
- backend banner ID: `historical-alo-reborn-20023-v1`
- backend provenance: `historical_verified`
- backend active: true
- rules revision: 1

Live Supabase row was directly verified.

Draw options:
- 1x = 25 diamonds
- 11x = 250 diamonds

Pool:
- 69 unique characters
- 5 new ALO 4★
- 13 existing 4★
- 30 3★
- 21 2★
- all 69 IDs are present in the full 952 build-555 roster

Full verified pool IDs are now recorded in:
- `catalog/historical_research/alo_reborn_variants.json`

New 4★:
- 34002 — [Skill Connect] Kirito
- 164002 — [Undine Healer] Asuna
- 84003 — [Fairy Dragon Tamer] Silica
- 104002 — [Fairy Blacksmith] Lisbeth
- 144001 — [Cool-Headed Sniper] Sinon

Live database weights:
- 5 new 4★: weight 4,368 each
- 13 existing 4★: weight 2,520 each
- 30 3★: weight 11,375 each
- 21 2★: weight 46,150 each
- total denominator: 1,365,000

Equivalent rates:
- overall 4★ = 4%
- 3★ = 25%
- 2★ = 71%
- within 4★: new group = 40%, existing group = 60%

The host-side test added in `tests/test_live_scout_backend.py` constructs the full 952 roster and verifies the exact 600006/20023 capability can be exposed for this 69-character pool.

BlueStacks device capture:
- file: `scout-alo20023-20260926-230651.jsonl`
- helperVersion: `3.2.5`
- startup capability exposed exactly:
  - clientId 600006
  - sourceTargetId 20023
  - art `20023_scout_top.png`
  - backend `historical-alo-reborn-20023-v1`
  - revision 1
  - poolCount 69
  - options 1x/25 and 11x/250
- banner file was available and image routing completed for client 600006
- initial backend balance: 7,100
- 1x draw succeeded:
  - draw ID `7d9b4582-530c-44b9-94d5-39916b0c3878`
  - charged 25
  - balance 7,075
  - rolled 2★ Klein (12002), duplicate
- 11x draw succeeded:
  - draw ID `7b466def-02f9-44ea-9d3b-d5309dc90098`
  - charged 250
  - balance 6,825
  - all 11 results were valid 2★/3★ pool members and duplicates
- both draws reported `replayed: false`
- both draws reported `localCharactersUnchanged: true`
- backend/server inventory remained 952 rows after initialization
- a later re-initialization reported the persisted 6,825 balance
- 20012, 20013, 20014, 20021 and 20022 remained draw-disabled as intended

Animation-art limitation observed:
- the 20023 banner art itself was found/routed correctly
- the Scout animation still-vector used the known seven bundled story-image fallback
- capture emitted `originalScoutArtwork: false` for those animation stills
- this is a known temporary animation fallback, not a missing 20023 banner image
- do not treat it as a 20023 capability failure

## v3.2.5 ALO 20023 test overlay

Repository package:
- `downloads/SAOMD-Live-Scout-v3.2.5-ALO20023-Update.zip`

Package commit:
- `97a5af6451f31f11af89650c9ff08ef4c41536d1`

Local exported package SHA-256:
- `07b8342c855ec286634d4dd4103cfddc1b241179deadef437c5e0634f440edec`

Purpose:
- small overlay for the already-working v3.2.4/current helper setup
- does NOT reinstall the APK
- does NOT reinstall the large asset packs
- does NOT contain the private backend token
- reports `helperVersion: 3.2.5`

Expected startup capability event for 20023:
- event: `scout-historical-capability`
- clientId: 600006
- sourceTargetId: 20023
- artFile: `20023_scout_top.png`
- backendBannerId: `historical-alo-reborn-20023-v1`
- revision: 1
- poolCount: 69
- options: 1/25 and 11/250

## Refreshing Wind Bonds family

Historical Japanese family:
- `爽風がつなぐ絆`
- working English label: `Refreshing Wind Bonds`

Recovered original artwork:
- 20031 — Asuna & Leafa Rate-Up
- 20032 — Yuuki / Silica / Lisbeth Rate-Up
- 20033 — All Wind Characters
- 20034 — Asuna 4x Rate-Up
- 20035 — Lisbeth 4x Rate-Up
- 20036 — Yuuki 4x Rate-Up
- 20037 — Leafa 4x Rate-Up
- 20038 — Silica 4x Rate-Up

Research file:
- `catalog/historical_research/refreshing_wind_variants.json`

### 20031 / 20032 / 20034–20038 — VIEW ONLY

Original artwork identifies the featured groups/characters, but the exact normalized redistribution for the additional rate-up is not independently recovered.

Keep these variants draw-disabled.

### 20033 — DEVICE VERIFIED PLAYABLE

Identity:
- client gallery ID: `600010`
- source target ID: `20033`
- art file: `20033_scout_top.png`
- backend banner ID: `historical-refreshing-wind-20033-v1`
- backend provenance: `historical_verified`
- backend active: true
- rules revision: 1

Historical contract:
- single: 25 diamonds
- 11x: 250 diamonds
- 4★ total: 4%
- 3★ total: 25%
- 2★ total: 71%
- within 4★:
  - five new Wind 4★: 40%
  - eighteen existing 4★: 60%

New Wind 4★:
- 64002 — [Gale Dancer] Asuna
- 164004 — [Priestess of the Winds] Leafa
- 24005 — [Zeppu] Yuuki
- 104003 — [Stormbringer] Lisbeth
- 84004 — [Cait Sith Cyclone] Silica

Pool:
- 74 unique characters
- 5 new 4★
- 18 existing 4★
- 30 3★
- 21 2★
- all 74 IDs are present in the full 952 build-555 roster

Live Supabase verification:
- pool rows: 74
- total integer weight: 105,000
- rarity counts: 23 x 4★ / 30 x 3★ / 21 x 2★
- weight groups:
  - 5 new 4★ × 336
  - 18 existing 4★ × 140
  - 30 3★ × 875
  - 21 2★ × 3,550

Equivalent per-character rates:
- each new 4★: 0.32%
- each existing 4★: 0.1333333333%
- each 3★: 0.8333333333%
- each 2★: 3.3809523810%

Repository/device safeguards:
- page-one manifest locks client 600010 to source 20033 / `20033_scout_top.png`
- host test verifies the 74-character pool is a subset of the complete 952 build-555 roster
- only the base 20033 capability is active; rate-up variants remain view-only

BlueStacks device capture:
- file: `scout-wind20033-20260926-233025.jsonl`
- helperVersion: `3.2.6`
- startup capability exposed exactly:
  - clientId 600010
  - sourceTargetId 20033
  - art `20033_scout_top.png`
  - backend `historical-refreshing-wind-20033-v1`
  - revision 1
  - poolCount 74
  - options 1x/25 and 11x/250
- original 20033 banner file was available and image routing completed for client 600010
- initial backend balance: 6,825
- 1x draw succeeded:
  - draw ID `9b02dab2-4f2d-4afc-89b6-f39feafa86cd`
  - charged 25
  - balance 6,800
  - rolled 3★ [Spriggan Seeker] Philia (143003), duplicate
- 11x draw succeeded:
  - draw ID `190d46c9-e810-48a3-805f-ef385282f64c`
  - charged 250
  - balance 6,550
  - valid pool results included two 4★ duplicates:
    - [Gale Dancer] Asuna (64002)
    - [Treasure Hunter] Philia (84002)
  - remaining results were valid 2★/3★ pool members
- both draws reported `replayed: false`
- both draws reported `localCharactersUnchanged: true`
- startup and later re-initialization both reported 952 synced/server inventory rows
- later re-initialization reported the persisted 6,550 balance
- historicalPlayableCount was 3 (20011, 20023, 20033)
- rate-up variants remained draw-disabled because no capability was exposed for them

Duplicate-presentation note:
- all 12 rolled characters were backend duplicates
- under the already-tested early historical duplicate mapping, these rarities correspond to Hacking Crystal replacement amounts
- this JSONL capture does not log the per-item `character_replace_item_id` / `replace_item_amount` fields, so do not claim those individual UI fields were directly observed here

Animation-art limitation observed:
- as with 20023, the banner art itself was available/routed correctly
- Scout animation stills used the known seven bundled story-image fallback
- `originalScoutArtwork: false` refers to those animation stills, not to the recovered 20033 banner image

## v3.2.6 Refreshing Wind 20033 test overlay

Code commit:
- `4cca2674e3622f05dd1bb07cd76bd3e7c988262f`

Exported overlay:
- `SAOMD-Live-Scout-v3.2.6-RefreshingWind20033-Update.zip`
- SHA-256: `3ef9404c235c459d309319b85dc1161af52d56ca847863548d670bdc97832877`

Purpose:
- overlay the existing helper folder
- updates page-one historical labels/identity
- reports `helperVersion: 3.2.6`
- does not reinstall the APK or large asset packs
- does not contain private tokens

Expected startup capability for 20033:
- clientId 600010
- sourceTargetId 20033
- artFile `20033_scout_top.png`
- backendBannerId `historical-refreshing-wind-20033-v1`
- revision 1
- poolCount 74
- 1x/25 and 11x/250

## Initial Step-Up mechanics pilot v1 — SUPERSEDED (history retained)

Pilot identity:
- recovered original artwork: `21181_scout_top_s.png`
- recovered family: Promised Sword
- gallery page: 22
- client gallery ID: `600253`
- source target ID: `21181`
- backend ID: `personal-stepup-pilot-21181-v1`
- helper version: `3.3.0`
- hosted Edge API: version 8

This pilot is deliberately **not** marked historical:
- backend provenance is `personal`
- the original Promised Sword artwork is used only to exercise the native Step-Up flow
- the six-character pool and absolute integer weights are synthetic test values
- do not reuse the pilot pool/rates as historical evidence

Test pool:
- 15001 — 5★ [Blue Rose Integrity Knight] Eugeo
- 15002 — 5★ [Howl at the Moon] Eugeo
- 15003 — 5★ [Intrepid Detective] Eugeo
- 15004 — 5★ [Strong Mind] Klein
- 16005 — 6★ [Aincrad-Style] Kirito
- 26006 — 6★ [Serlut-Style Inheritor] Sortiliena
- all six are present in the build-555 runtime roster

Pilot sequence:
- Step 1: 11x / 125 diamonds; 4% total 6★ test weighting
- Step 2: 11x / 250; same test weighting
- Step 3: 11x / 200; 6% total 6★ test weighting
- Step 4: 11x / 250; base test weighting
- Step 5: 11x / 250; final slot guaranteed to one of the two 6★ pilot characters
- Step 6: 11x / 250; 8% total 6★ test weighting; repeats Step 6 indefinitely

Generic Step-Up bridge behavior now implemented:
- client receives a versioned live Step-Up quote with sequence, displayed step, count and exact cost
- draw request binds client/source/art/backend identity plus revision, sequence, step and cost
- hosted API rejects stale sequence/cost/revision before charging
- successful draw refreshes the next quote
- validated `historical_verified` Step-Up rows can use the same bridge later
- normal historical Scouts remain on their existing capability path

Durable retry hardening:
- `scout-live-journal.sqlite` now migrates in place by adding a persisted request-context column
- existing journal data is preserved; do not delete the journal
- if a Step-Up server transaction commits but the host loses the response, restart/retry reuses the original sequence/cost rather than submitting the next step
- dedicated restart-after-commit regression coverage passed in CI

Live database state before device testing:
- pilot active: true
- prior pilot draws: 0
- therefore first device quote should be sequence 1 / step 1 / cost 125

Device verification is still pending. Do not call this pilot device-verified until a BlueStacks JSONL capture proves the sequence, costs, result delivery, Step 5 guarantee, Step 6 repeat behavior and unchanged local roster.

## Resolved repository regression

The accidental corruption of `tools/scout_art_pages.py` was fixed in:
- `8a9a6cb0f4346f2dd33bbcdbf332ed6ec676e2fe`

Repair:
- restored `_TOP = re.compile(r'^(\d+)_scout_top(?:_s)?\.png$')`
- removed stray parenthesis
- removed duplicate helper function bodies
- preserved known historical art labels
- preserved capability-gated price decoration

CI push run #186 passed completely.

Do not redo this repair unless the file regresses.

## Device-verification boundary

DEVICE-VERIFIED historical banners:
- Start Dash 20011
- ALfheim Online Reborn 20023
- Refreshing Wind Bonds 20033

Current known presentation limitation:
- verified historical draws can still use the temporary seven bundled story-image Scout-animation fallback when the original lottery animation still vector is unavailable
- this is separate from the recovered `scout_top` banner artwork, which is routed correctly

## Previous next steps (superseded by the current continuation below)

1. Device-test the Promised Sword Step-Up mechanics pilot on Page 22 through Steps 1–6 and upload the JSONL capture.
2. Verify exact costs/progression, Step 5 guaranteed 6★, Step 6 repeated ×2-rate mechanics, result delivery, wallet ledger and unchanged local roster.
3. Once the generic Step-Up flow is device-verified, use the bulk research/contract pipeline to populate all fully verified normal + Step-Up banners instead of restoring them one by one.
4. Keep incomplete historical rate-up/Step-Up variants disabled; never convert the synthetic pilot pool/weights into historical data.
5. Keep the temporary seven-story-image Scout-animation fallback documented separately from banner-art correctness.
6. Keep `scout-live-journal.sqlite`; never delete it merely to retry.
7. After Scout restoration is sufficiently complete, continue original-client solo ranking integration.

## Do not redo

Unless evidence changes, do not repeat:
- base APK request
- original asset-pack request
- Supabase project creation
- initial 155,046-record import
- build-555 identification
- Scout menu-lock investigation from scratch
- 952-character roster capture
- initial inventory merge design
- Personal Scout single/11x proof
- Start Dash 20011 reconstruction/device proof
- distinction between `scout_top` and `scout_banner`
- the repaired `scout_art_pages.py` regression
- 20023 hosted database identity/rates/pool verification
- 20023 BlueStacks 1x/11x proof from `scout-alo20023-20260926-230651.jsonl`
- 20033 historical base pool/rates/price reconstruction
- 20033 live Supabase identity and 74-row weighted pool activation
- 20033 BlueStacks 1x/11x proof from `scout-wind20033-20260926-233025.jsonl`

## Rules for future continuation

When starting a new SAOMD chat:
1. Read this file first.
2. Check the current `codex/personal-backend` head and recent CI.
3. Check whether this file is older than the latest relevant commits.
4. Distinguish researched/committed, backend/client-ready, and device-verified states.
5. Do not claim a banner works on BlueStacks without an actual user/device confirmation or capture.
6. Do not invent missing historical rates, pools, guarantees, pity, step-up rules, or duplicate rules.
7. Prefer recovered original assets over generated substitutes.
8. Keep `scout-live-journal.sqlite` for safe retries.
9. Update this file after each meaningful milestone.
