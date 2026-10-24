# SAOMD_Online

**24 October V129 progression candidate:** V127 confirmed quest_clear=1 but checked the cached result before the asynchronous result consumer ran; no automatic Quest 2-1 receipt was verified. V129 waits for both original save and matching result callbacks, projects authenticated story clears through the original map/vector helpers, and removes the specific chapter offline-enable override. Installed only on MuMu user 10; 300 startup frames and 25 focused tests passed. Live chapter/clear testing is pending. Rewards, missions and gifts remain unfinished. Accounts/formations are unchanged. [Evidence and limits](docs/QUEST_PROGRESSION_REPAIR_V127.md).

**24 October V125 isolated tutorial update:** V124 did not resolve the live loop. A separate Town profile refresh applies an empty tutorial snapshot and clears local completion state. V125 ignores only that empty snapshot for the authenticated fresh test profile; nonempty responses and existing profiles retain the original consumer. Compiled gate checks and eight Scout tests pass; MuMu user 10 passed the live return-to-Town and restart persistence tests for introduction/Scout/Party guides. Quest progression remains unfinished. The second-Scout Gadget crash remains unresolved. BlueStacks accounts/formations are untouched. [Evidence and limits](docs/FREE_TUTORIAL_SCOUT_V121.md).

**24 October isolated startup update (V116):** MuMu user 10 now reaches original Name Entry, Asuna training and intro story; lab `3/0` metadata and private manifest fallback removed the earlier startup blocker. A fresh-only secondary-party-vector fix allowed the story to reach tutorial Scout. Type-4 Scout now forwards to the original handler; the live follow-up confirmed a blank screen because its offline list response is absent. A draw-route safeguard is staged, with the tutorial response/delivery still unfinished. Name/tutorial persistence and full resource download remain unfinished. BlueStacks accounts and formations were left untouched. [Current evidence and limits](docs/ORIGINAL_STARTUP_TUTORIAL_V116.md).

**24 October asset-host update (V110):** Supabase now hosts 13 exact original startup UI resources (2,252,808 bytes), all verified by full/range downloads. Import access is disabled. A fresh-profile-only native URL adapter passed compiled CPU/thunk checks and is staged, not installed. P100057 still has a missing `3/0` release-metadata row before downloader creation; tutorial resources and end-to-end startup remain incomplete. Accounts and formations were not modified. [Evidence and next steps](docs/ORIGINAL_ASSET_HOSTING_V110.md).

**24 October MuMu update:** SAOMD is installed on MuMu `127.0.0.1:16384` with all seven splits. The isolated new-player test rendered the original Name Entry layer, but asset initialization still reports `P100057`; submission, downloading and tutorial completion remain unverified. MuMu was returned to stable V95/V97 with data preserved. The Android guard passed 13 checks; BlueStacks installations and formations are unchanged. Exact resource recovery remains 26,042 main, with 1,102 main / 17 preload missing. [Current evidence and next steps](docs/MUMU_ORIGINAL_STARTUP_V109.md).

**Original first-login audit (23 October):** Original name-entry factory, download UI and tutorial API surface are mapped. Hash checks verified 17,241 full-manifest payloads; 27,144 are absent, including tutorial/reward masters. Audit tooling and [evidence](docs/ORIGINAL_FIRST_LOGIN_AND_DOWNLOAD_AUDIT.md) are saved separately. No new APK or account changes were made.

**Latest (23 October): V95 Java bases/V97 ARM splits are installed on both clients. Native item construction/readback passed per account (2003 ×25 on 5595, ×4 on 5555; five keys at zero), and a V96 completed co-op produced matching results on both clients. Formation 2 remains selected on 5595. Reward fields are still zero; their original decoder offsets are now verified. Only verified original rules are allowed, so new reward/key/progression writes remain disabled. A targeted analytics guard is installed; GLThread/Houdini crashes remain unresolved. See [current evidence and limits](docs/QUEST_RESULT_AND_STABILITY_V97.md).**

Personal-use SAO Memory Defrag data recovery and backend work.

**Historical V64 checkpoint â€” 19 October 2026:** V64 is installed on both test clients. Logs proved that the host's original Party record was absent, blocking slot assignment despite distinct connected player IDs. V64 reconstructs that record with the game's original parser; live readback passed. A two-client join/avatar test remains pending. The recreated-render-thread crash remains unresolved; V62 is still rejected.

**[Read the current handoff](docs/CURRENT_HANDOFF.md)** and [V64 evidence](docs/QUEST_COOP_HOST_RECORD_V64.md) before testing. Co-op avatars, battles and complete original-online restoration are not certified. Older milestone documents below are historical checkpoints.

## What works

- Decode FlatBuffers and XXTEA strings using the uploaded `fb/fb.py` key and repository schemas.
- Import **132 decoded files / 155,046 top-level records** into PostgreSQL, preserving JSON and source/schema hashes.
- Query **955 characters, 2,810 equipment records, 6,096 quests**, and all other decoded collections.
- Authenticated personal currency, weighted character draws, inventory, saved draw details, and currency ledger.
- Solo ranking submissions, best results, full run history, and quest-clear counters.
- Atomic writes, retry protection, private database schema, and player isolation.

A personal experimental banner contains 899 imported rarity-4+ character records with equal weight. It costs 25 personal diamonds per pull. This is explicitly **not a recovered official scout pool**: there are no verified official rates, pity, guarantees, duplicate exchange, or step-up rules. Equipment catalog data is imported; weapon draws are not implemented.

## Setup locally

Requires Python 3.12 and Docker Compose (or an existing PostgreSQL database).

```bash
python -m venv .venv
source .venv/bin/activate
pip install -r requirements-dev.txt

docker compose up -d db
export DATABASE_URL='postgresql://saomd:local-development-only@127.0.0.1:5432/saomd'
python -m backend.manage init-db
python -m tools.decode_assets --output decoded --allow-partial
# Read decoded/manifest.json before explicitly accepting the known gaps:
python -m backend.manage import-assets --directory decoded --allow-incomplete
python -m backend.manage seed-personal
python -m backend.manage create-player --name 'Personal player' --diamonds 10000
python -m uvicorn backend.app:app --host 127.0.0.1 --port 8000
```

Save the token printed by `create-player` privately. The database stores only its SHA-256 hash. Open `http://127.0.0.1:8000/docs`, choose **Authorize**, and enter the token. This is a test interface for the custom backend, not the game client.

`docker compose up --build api` is an alternative after initialization. Local Docker credentials are development-only. The API and database bind to localhost in Compose.

### Try a scout

Set `SAOMD_TOKEN` privately in your terminal, then:

```bash
curl http://127.0.0.1:8000/v1/gacha/draw \
  -H "Authorization: Bearer $SAOMD_TOKEN" \
  -H 'Content-Type: application/json' \
  -d '{"banner_id":"personal-all-4plus","count":10,"request_key":"my-first-scout-001"}'
```

Reuse the same request key only when retrying that exact operation. It returns the original draw without charging again; a different request with that key is rejected. Use a new key for another scout.

The admin-only CLI can add personal currency:

```bash
python -m backend.manage credit PLAYER_UUID 10000 --request-key manual-credit-001
```

There is no purchase or billing integration.

## Supabase

The existing **SAOMD** project now hosts both the database and API:

`https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-api`

Use this base URL in place of `http://127.0.0.1:8000` in the examples. Your private player token is delivered separately and is never committed here. The personal account starts with 10,000 diamonds. Python hosting is optional for local development.

See [deployment results](docs/DEPLOYMENT.md) and [Supabase operations](docs/SUPABASE.md). Client integration is now active for restored Scout/story/Town flows; multiplayer work is currently focused on the original Photon client/session lifecycle before room creation.

## Conversion gaps

Of 154 `.bin` files: 139 now decode (including the seven CCZp containers), 13 lack a matching schema, and two fail their supplied schema. The additional 290 preload records are verified locally; the live database remains at its previous 155,046-record import. See [docs/ASSET_REPORT.md](docs/ASSET_REPORT.md) and the machine-readable [conversion report](docs/conversion-report.json).

Unknown schema fields are omitted from JSON and listed in each report entry. Original `.bin` files are retained. `fNNN` fields retain their original names; no meaning is invented. The supplied converter remains available for JSONÃƒÂ¢Ã¢â‚¬Â Ã¢â‚¬â„¢BIN, but schema gaps mean round-tripping arbitrary assets is not guaranteed lossless.

## Original app integration

The base APK and native libraries are available and substantial build555 integration work has now been device-verified. The original MULTI front-end, Quest Board, event selection, and quest/difficulty selection are reachable. The Photon `Client*` investigation remains the multiplayer blocker, but it is temporarily paused while P4.48.61 maps the original disabled Menu controls and Town Shop so they can be restored safely with narrow/static changes. See [docs/CLIENT_INTEGRATION.md](docs/CLIENT_INTEGRATION.md), [docs/CLIENT_TESTING.md](docs/CLIENT_TESTING.md), and [docs/P44860_MULTIPLAYER_HANDOVER.md](docs/P44860_MULTIPLAYER_HANDOVER.md). Custom `/v1/` endpoints do not impersonate unverified original endpoints.

## Verification and downloadable data

```bash
# Converter tests only:
python -m pytest tests/test_decoder.py -q
# Full suite: use a DISPOSABLE PostgreSQL database; it resets the saomd schema.
TEST_DATABASE_URL='postgresql://...' ALLOW_TEST_DB_RESET=1 python -m pytest -q
```

The GitHub Actions workflow runs the full suite against PostgreSQL 17, converts/imports the actual assets, checks the committed gap report, and uploads decoded JSON plus a compressed SQL export as `saomd-personal-data`. This export contains master data and personal banner/event definitions, with no player tokens or accounts. Download it from a successful workflow run's **Artifacts** section. Import the SQL into a fresh database; do not overwrite an existing deployment with it.
