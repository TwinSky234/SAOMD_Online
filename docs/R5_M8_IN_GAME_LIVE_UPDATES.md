# R5 M8 — in-game Scout updates, default banner FIRST (2026-09-30 SGT)

User decision: after **one substantial initial Scout-client update**, routine banner and pool changes should be delivered **inside the running game through Supabase**, not by repeatedly reinstalling ARM64/BASE APKs. Additional APK changes are reserved for genuinely new native/API capabilities or necessary compatibility/security fixes. The real currently installed R5 on BlueStacks 5595 remains unchanged and playable with only Kirito LV70.

## Default-first initial release

The unique first playable slot is **the existing backend personal banner** `personal-client555`, mapped to the original game's custom client banner ID **555001**, `displayOrder:0`, `isDefault:true`. Do **not** start by loading the 546 unverified original historical artwork banners, guessing 25/275 for their unknown rules, or importing the offline 952. The current source uses the known locally bundled `dream_stage_default.jpg` fallback asset, not a claim that this is an official original title graphic. Backend default banner's display name is supplied by the server, not frozen as a client title. The initial currently planned default rate/cost is the configured backend's 25 diamonds for one pull, 275 for eleven; if the server changes, the displayed quote changes on the next Scout-menu open.

## Live content protocol (implemented SOURCE/Edge, not yet deployed/installed)

Authenticated **GET `/v1/scout/catalog`** in `supabase/functions/saomd-api/index.ts` returns:
- `version:1, build:555, scope:"registered-live-scout-catalog"`, `refresh:"on-every-scout-open"`, `cachePolicy:"no-store"`;
- `defaultBannerId:"personal-client555"`, `defaultClientId:555001`, exactly one initial active playable banner in `banners[0]`;
- the current DB-backed `name`, normal 1/11 quoted prices, `art:{kind:"bundled-default",key:"dream_stage_default.jpg"}`, actual distinct pool count and weights/rarity;
- a 64-digit lowercase SHA-256 `catalogDigest` of the **canonical, original-game-master-sorted** banner name + price + pool/weight/rarity. Same DB rows in a different SELECT order produce the SAME digest. Any meaningful server update changes it. No user ID, code, token, private inventory or script asset is included in the digest.

The current player must be registered, the selected DB banner must be personal/active/normal, price and cumulative weights bounded, pool nonempty with unique game master IDs. The registered host `tools/r5_registered_scout_backend.py` checks original game catalogue support independently; **it no longer requires an unowned character to be part of the currently owned player roster, nor hardcodes today's 896 weights as an APK upgrade gate**. First successful deploy should not mutate live banner DB state simply to exercise the endpoint.

`client/r5_registered_scout_live.js` exposes `bannerEntries()`, constructing the original native C++ banner map fresh from the validated server banner title/price whenever `refresh(api)` runs. In registered mode, `client/scout_preview.js` invokes this live list directly, default banner first, rather than building an APK-hardcoded Dream Stage price list or borrowing the historical 952 offline characters. The feature is **not installed in the existing signed APK yet**.

## Paid confirmation bound to the exact displayed content

A confirmed original in-game character Scout sends `expected_catalog_digest` alongside `banner_id, count, request_key`. The existing atomic Supabase `POST /v1/gacha/draw` now:
- accepts the new optional field for backwards-compatible legacy calls; **new registered Scout MUST always send it**;
- after player/banner/pool locks and BEFORE any new wallet/inventory/draw/ledger writes, reconstructs and re-hashes the exact personal banner catalogue in the SAME database transaction;
- refuses an out-of-date quote with HTTP 409, **without charging**;
- includes the confirmed digest in the saved draw response. A replay of the same key with different digest/parameters is 409; the matching key returns its one saved result (including after a network timeout).
- The local durable journal persists `before`, account, player device, count, price, pool, catalogue digest and request key BEFORE the POST; a failed/uncertain POST is NOT silently discarded or replaced with a new charged key. No auto-retry of native animation. Once a real same-account original native N-owner readback passes, a separate trusted acknowledgement can clear the pending request.

## What can change without another APK, after initial engine integration

Supabase's active default-banner display name, normal price, and verified character pool membership/weights (restricted to original game master IDs) can be updated on the server. When Scout reopens, the game GETs the current catalogue and renders it. The Backend's own draw sampler and server-determined wallet/ownership stay authoritative. No separate PC download of a new banner list and no reinstallation for normal metadata edits.

**Not enabled by this milestone:** downloading arbitrary `.js`, `.so`, `.dex` or APK files from Supabase and executing them at runtime; accepting a character absent from original client master data; unverified historical banner rates; remote image ingestion without a SHA256/size-checked app-private asset cache; changing native hook offsets or game binary without an explicitly tested APK. Default artwork stays local until a safe content-only image cache exists. A future original historical banner can appear server-side only after its complete rule/pool/art contract and client presentation mode are independently supported; it is not silently treated as the normal default.

## Remaining integration / actual Android tests

1. One-time Scout-capable native update must implement a scoped original character Scout footer/list/confirmation and a **secure app-local Android HTTPS gateway** using the existing encrypted installation identity. The current signed Gadget is autonomous `interaction:script`; old `Connect-BridgeProbe.ps1 -LiveScout` assumes `listen` and legacy 952/account and is INCOMPATIBLE. The initial gateway and durable per-account draw journal are the substantial justified update; subsequent banner metadata edits use the API above.
2. Need a freshly completed original same-account v0.5a `/v1/owned-profile` receipt AFTER a draw, followed by the original pinned C++ `UserCharacter` constructor/append path for genuinely newly owned characters. Native Kirito LV70 and temporary valid native default/max level are accepted.
3. OFF-DEVICE CI validates default menu reorder/dynamic update, quote hashing, wallet-safe stale revision in the real hosted Edge request handler against disposable PostgreSQL, one/eleven receipt and durable journal. This is not proof that the user's live server is deployed or that Scout is functional in their present signed APK.
4. QA: first read-only default menu/price/art capture with **zero draws**; then separately authorized one single draw, verify one wallet debit+new native hero visible in Inventory/Selection and surviving app restart; then a duplicate draw and eleven. No package clearing, no guessed 952 ownership and no blind retry on uncertain outcomes.

Trace: `supabase/functions/saomd-api/scout_live_catalog_contract.mjs`, `supabase/functions/saomd-api/scout_live_catalog_contract.test.mjs`, `tools/r5_registered_scout_backend.py`, `client/r5_registered_scout_live.js`, `client/scout_preview.js`, `tests/test_backend.py`, `tests/test_r5_registered_scout_backend.py`, `tests/test_r5_registered_scout_live.test.cjs`, and `.github/workflows/r5-scout-core-tests.yml`.
