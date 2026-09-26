# SAOMD Project State / Handoff

Last updated: 2026-09-26 (Singapore time)

## Purpose

Restore Sword Art Online: Memory Defrag (SAOMD) for personal use, using the original build-555 Android client where possible.

Current order of work:
1. Restore Scout / gacha with original artwork and historically verified banner rules.
2. Keep player inventory, wallet, retries, and duplicate handling persistent through the private Supabase backend.
3. Expand historical banners only when pool/rates/prices are sufficiently verified.
4. After Scout restoration is stable, connect solo online ranking to the original client.

This file is the canonical cross-chat handoff. Update it after every meaningful milestone, device test, deployment, newly verified banner, important failure, or change of next-step priority.

## Source locations

Repository:
- https://github.com/TwinSky234/SAOMD_Online
- Active restoration branch: `codex/personal-backend`
- Source/original-material branch: `main`
- Working PR: #1 — "Add asset-backed personal database, gacha and solo-ranking API"

Shared Drive source folder:
- https://drive.google.com/drive/folders/1fBo2BB8QZ3bcRRl7cpH5b2Qhhpi3zEGK

Drive currently contains:
- `split_InstallTimeAssetPack.apk` (~1.41 GB)
- `split_InstallTimeAssetPack2.apk` (~894 MB)
- `split_InstallTimeAssetPack3.apk` (~525 MB)
- `Extracted.zip` (~308 MB)
- `Extracted2(001 ownards).zip` (~134 MB)
- `Extracted3(051 ownards).zip` (~174 MB)

Do not ask the user to upload these again unless a genuinely new file is required.

## Branch state

The branches are intentionally diverged because additional original/source files were later uploaded to `main` while restoration continued on `codex/personal-backend`.

Latest code milestone recorded by this handoff:
- `8a9a6cb0f4346f2dd33bbcdbf332ed6ec676e2fe` — Repair Scout art page helper regression
- GitHub Actions push run #186 completed successfully
- The handoff-document commit itself may be newer than the code milestone above

Treat:
- `main` + Drive as source/original material
- `codex/personal-backend` as the active restoration implementation

Do not replace the restoration branch with `main`.

## Backend / Supabase state

Supabase project:
- Project ref: `dwttylsjxqgpukszxayf`
- Region: Singapore
- Edge API base:
  `https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-api`

Imported master data:
- 132 decoded sources
- 155,046 top-level records
- 955 characters
- 2,810 equipment records
- 6,096 quests

Implemented backend features:
- Private player-token authentication
- Diamonds / wallet
- Atomic character draws
- Inventory ownership and duplicate copy counts
- Draw history
- Retry / idempotency handling
- Stable native inventory IDs
- Player-state snapshots
- Local build-555 roster merge
- Historical banner capability contract
- Solo ranking persistence / run history / quest clear counters

The private player token must never be committed.

## Original client / emulator

Original client:
- Package: `com.bandainamcoent.saomdeu`
- Version: 3.0.2
- Build: 555

Emulator:
- BlueStacks Pie 64-bit
- User has working offline battles

Important native findings:
- Startup selects `DummyDriver` in offline mode.
- Scout footer has a separate native lock; a blanket offline-mode toggle is not sufficient.
- Scout list/detail/draw DummyDriver handlers return immediately.
- Single and eleven Scout button paths have been identified.
- Native Scout result record layout, character hydration, wallet behavior, and artwork resolution have been traced.

## Asset state

All three original asset packs were received and verified.

Verification:
- 41,922 asset paths
- 41,925 manifest digest entries
- zero verification errors
- original 154 BIN files matched expected data

Scout artwork recovery:
- Historical Scout artwork has been indexed from supplied archives.
- Correct in-game banner art is `scout_top`.
- `scout_banner` is announcement/promotional art and should not be used as the main in-game Scout banner.
- Hundreds of original Scout-top / weapon-Scout images have been catalogued.
- Historical gallery support exists in the client helper.

Do not regenerate replacement art when original recovered artwork exists.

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

The live bridge merges this as the personal-server baseline:
- additive only
- does not delete server-only rows
- does not overwrite Android save
- preserves existing backend copy counts
- level only increases to max(existing, local)

The 952-character merge was confirmed working.

## Personal live Scout

The personal build-555 Scout bridge is working on-device.

Personal banner:
- backend/banner identity: `personal-client555`
- compatible pool: 896 client-present characters
- personal-server rates, not historical official rates
- single: 25 diamonds
- 11x: 275 diamonds

Confirmed behaviors:
- Scout menu entry works through the helper
- backend initialization works
- wallet sync works
- single draw works
- 11x draw works
- prepared results are delivered to the original client
- durable SQLite journal protects retry/idempotency flow
- local character objects are preserved rather than rewritten

Journal:
- `scout-live-journal.sqlite`
- Do not delete it to resolve an interrupted draw.

## Historical Scout system

Historical gallery is capability-gated:
- artwork may be shown without enabling a draw
- a historical banner becomes drawable only when the backend exposes a verified capability
- the draw request binds:
  - client gallery ID
  - original source target ID
  - exact art filename
  - backend banner ID
  - rule revision
  - exact configured cost

Historical result handling now preserves historical rarity and launch-era duplicate presentation.

### Start Dash family

Recovered variants:
- 20011 — Start Dash Scout — Launch Event
- 20012 — SAO Saga Rate-Up
- 20013 — HF & LS Saga Rate-Up
- 20014 — ALO & GGO Saga Rate-Up

#### 20011 — device-verified playable

Backend ID:
- `historical-start-dash-20011-v1`

Verified pool:
- 64 total characters
- 13 x 4-star
- 30 x 3-star
- 21 x 2-star

Rates:
- 4-star: 4%
- 3-star: 25%
- 2-star: 71%

Prices:
- single: 25
- 11x: 250

Device result:
- historical 11x was confirmed working
- balance observed after test: 7,350
- displayed "1 Extra Try" did not charge an additional 25
- launch-era duplicate presentation as Hacking Crystals was added and working

#### 20012 / 20013 / 20014 — not playable yet

Their original art identity and featured 4-star groups are known, but exact featured/non-featured redistribution has not been independently verified.

Do not activate them by guessing the missing rate-up weights.

## ALfheim Online Reborn family

Recovered variants:
- 20021 — Kirito & Asuna Rate-Up
- 20022 — Silica / Lisbeth / Sinon Rate-Up
- 20023 — Water ALO Characters

### 20021 / 20022

Artwork identity and featured groups are verified.

Still disabled because the exact extra rate-up redistribution is not yet verified.

### 20023 — repository-marked playable, not yet device-confirmed

Backend ID:
- `historical-alo-reborn-20023-v1`

Verified reconstructed pool:
- 69 total characters
- 5 new ALO 4-star characters
- 13 existing 4-star characters
- 30 3-star characters
- 21 2-star characters

New ALO 4-star masters:
- 34002 — [Skill Connect] Kirito
- 164002 — [Undine Healer] Asuna
- 84003 — [Fairy Dragon Tamer] Silica
- 104002 — [Fairy Blacksmith] Lisbeth
- 144001 — [Cool-Headed Sniper] Sinon

Rates:
- total 4-star: 4%
- total 3-star: 25%
- total 2-star: 71%
- within 4-star:
  - new group: 40%
  - existing group: 60%

Derived per-character weights recorded in:
- `catalog/historical_research/alo_reborn_variants.json`

Prices:
- single: 25
- 11x: 250

Important:
- This is committed/researched state.
- It has NOT yet been confirmed end-to-end by the user in BlueStacks.
- 20021 and 20022 remain disabled.

## Recent repository repair — resolved

The accidental `tools/scout_art_pages.py` corruption was repaired in:
- `8a9a6cb0f4346f2dd33bbcdbf332ed6ec676e2fe` — `Repair Scout art page helper regression`

Repair performed:
- restored the complete `_TOP` regex:
  `_TOP = re.compile(r'^(\\d+)_scout_top(?:_s)?\\.png
## Latest device-verified point vs latest committed point

Do not confuse these:

Latest device-verified historical banner:
- Start Dash 20011

Latest committed historical reconstruction:
- ALfheim Online Reborn 20023

Therefore, the next historical on-device validation target is 20023. CI is repaired and green; the remaining work is to verify/package/deploy the exact 20023 backend capability and client mapping before device testing.

## Immediate next steps

1. Verify the hosted historical capability/backend row for 20023.
2. Ensure the client historical gallery maps the correct:
   - source target ID 20023
   - `20023_scout_top.png`
   - backend ID `historical-alo-reborn-20023-v1`
   - 25 / 250 prices
3. Build/update the Live Scout helper package.
4. Test 20023 in BlueStacks:
   - banner appears with correct art
   - single draw
   - 11x draw
   - exact wallet deductions
   - rarity presentation
   - duplicate/Hacking Crystal behavior
   - retry/restart behavior
5. Record the capture and update this file with the device result.
6. Continue recovering historical banners one family at a time.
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
- Start Dash 20011 historical reconstruction
- distinction between `scout_top` and `scout_banner`

## Rules for future continuation

When starting a new SAOMD chat:
1. Read this file first.
2. Check the current `codex/personal-backend` head and recent CI.
3. Check whether this file is older than the latest relevant commits.
4. Distinguish "committed/researched" from "device verified".
5. Do not claim a banner works on BlueStacks unless there is an actual user/device confirmation or capture.
6. Do not invent missing historical rates, pools, guarantees, pity, step-up rules, or duplicate rules.
7. Prefer recovered original assets over generated substitutes.
8. Update this file after each meaningful milestone.
)`
- removed the stray `)`
- removed the duplicated older copies of `_rows`, `_selected`, `page_entries`, and `page_manifest`
- preserved the verified Start Dash / ALfheim artwork labels
- retained view-only price 0 behavior for gallery entries until a verified backend capability decorates them

Validation:
- GitHub Actions push run #186: SUCCESS
- Python pytest: SUCCESS
- client / Node historical Scout checks: SUCCESS
- actual asset decode + verification: SUCCESS
- master database export/import: SUCCESS
- artifact upload: SUCCESS
- hosted Edge API typecheck/tests against PostgreSQL: SUCCESS

This blocker is closed. Do not redo this repair unless the file regresses again.

## Latest device-verified point vs latest committed point

Do not confuse these:

Latest device-verified historical banner:
- Start Dash 20011

Latest committed historical reconstruction:
- ALfheim Online Reborn 20023

Therefore, the next historical on-device validation target is 20023 after CI is repaired and the helper/backend capability is packaged/deployed correctly.

## Immediate next steps

1. Repair `tools/scout_art_pages.py`.
2. Get GitHub Actions green again.
3. Verify the hosted historical capability/backend row for 20023.
4. Ensure the client historical gallery maps the correct:
   - source target ID 20023
   - `20023_scout_top.png`
   - backend ID `historical-alo-reborn-20023-v1`
   - 25 / 250 prices
5. Build/update the Live Scout helper package.
6. Test 20023 in BlueStacks:
   - banner appears with correct art
   - single draw
   - 11x draw
   - exact wallet deductions
   - rarity presentation
   - duplicate/Hacking Crystal behavior
   - retry/restart behavior
7. Record the capture and update this file with the device result.
8. Continue recovering historical banners one family at a time.
9. After Scout restoration is sufficiently complete, continue original-client solo ranking integration.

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
- Start Dash 20011 historical reconstruction
- distinction between `scout_top` and `scout_banner`

## Rules for future continuation

When starting a new SAOMD chat:
1. Read this file first.
2. Check the current `codex/personal-backend` head and recent CI.
3. Check whether this file is older than the latest relevant commits.
4. Distinguish "committed/researched" from "device verified".
5. Do not claim a banner works on BlueStacks unless there is an actual user/device confirmation or capture.
6. Do not invent missing historical rates, pools, guarantees, pity, step-up rules, or duplicate rules.
7. Prefer recovered original assets over generated substitutes.
8. Update this file after each meaningful milestone.
