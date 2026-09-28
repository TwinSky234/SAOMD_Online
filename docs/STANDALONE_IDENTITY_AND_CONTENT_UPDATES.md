# Standalone v0.3+ — player enrollment and in-game content delivery

Status: architecture in implementation; bootstrap tables and a disabled-by-default registration endpoint are deployed. Android integration is source-only. Last discussed 2026-09-28 (SGT). Preserve the working bridge and installed standalone test copies.

## Device-verified prerequisite

On the fresh Pie64 test instance at `127.0.0.1:5595`, standalone v0.2 reached Town. Its startup log confirmed the Java startup marker, embedded-script initialization, native-library visibility, and an HTTP 200 response to the project's public health endpoint, all without running a PC bridge. This is a read-only connection check; it is not player authentication or Scout integration.

## A. App launch is the enrollment boundary (before Link Start)

At ordinary Android app-process startup, after a valid application Context exists and without blocking the title-screen UI, load existing app-local identity first. If absent, generate a cryptographically random 256-bit credential on-device, save it durably **before** the network request, and POST it over HTTPS to the deployed limited `saomd-bootstrap/register` endpoint. Registration is background work and does not depend on a tap. Never use hardware IDs or show the credential in-game.

The backend should hash the credential using the existing `token_sha256` convention, create one player with a distinct public `player_code` and internal UUID, and return the same account for retries with an identical credential. Implement registration atomically on the unique token hash and player code. Add rate limiting / abuse controls and return no secrets in error messages. Start new accounts with server-configured balance; never import or overwrite the existing manually provisioned test account silently.

Persist `player_id`, public code and encrypted credential in Android app-private no-backup storage (Android Keystore AES-GCM if compatible). On subsequent application starts, reuse and verify identity and authenticate to existing read-only routes such as `/v1/me`, `/v1/player-state` and `/v1/banners`. Maintain existing request-key idempotency for future writes; do not enable draws in the first enrollment build. Surface a short, readable player code in an appropriate Profile/Account display while keeping the bearer credential private. Failure to reach the backend should allow retry with the **same** saved credential rather than creating another player.

Lifecycle: restart, ordinary game/content updates and an APK update with the *same package name, compatible signing identity and retained app data* must preserve the player. Uninstall or Clear Storage normally removes it; store credentials under no-backup storage to prevent silent Auto Backup restoration after reinstall. A player may lose access after deletion, so account recovery/transfer can be a separate optional feature. Do not rely on device identifier or the public code for authentication. Pin one stable private signing key for future APK updates; current diagnostic signing is not the final release-signing strategy.

Before wiring enrollment, identify a verified Android application/activity startup hook that has a valid Context (not a class static initializer) on a copied build-555 APK. Do not attach account creation to the Link Start button, which remains an ordinary transition into the original game. Preserve the existing native-local game profile/save without changing its IDs or state. The backend identity is additional and native-save association requires separate verification. Verify restart and retry behaviours using a disposable player, leaving the existing manual account untouched.

## B. In-game content downloads (small/medium compatible updates)

Introduce a versioned delivery manifest at `/v1/content/manifest` backed by Supabase Storage/CDN. It should be distinct from the game APK. On login/bootstrap, the client compares its last fully installed content revision with the published compatible revision and prompts through the game's native download/progress UI *if the required callback and route can be traced*. A supported overlay is the fallback if the original UI cannot be reused.

Proposed manifest fields: `revision`, `min_client_build`, `max_client_build` (when required), `files: [{logical_path, byte_size, sha256, url, content_type}]`, `total_download_bytes`, and `required: true/false`. Validate remote file paths (no traversal), use approved HTTPS Storage hosts and never log signed URLs/credentials. Publish an immutable revision and explicit compatibility contract; make downloads resumable if supported. Verify file size and SHA-256 into a temporary staging area, then atomically activate the completed revision; do not partially activate when offline, interrupted or storage is exhausted. Keep a last-known-good revision and retry individual failures. Include an update-size/free-space prompt.

The existing repository contains `fb/manifest_master.schema`, `fb/asset_hash.schema`, and `fb/tips_download.schema`, and its `docs/CLIENT_TRACE.md` covers some original game networking. These are useful research inputs, **not proof** that original download URLs, handshake, encryption, manifest response format, progress callback or asset-cache precedence are mapped. The current build does not yet perform a new file-manifest check automatically. Investigate the real client download/bootstrap route before claiming the stock bar works.

Differentiate:
- Server-only banner release dates, pools and draw rules are still controlled by the database and can be changed without an APK. Never let downloaded client metadata override server-side charged-draw authority.
- New artwork, sound, compatible data tables and optional bundles may be delivered as content, once original format/path decoding and cache lookup are verified. The game must resolve downloaded files before old packaged fallback files.
- Changes to Java/native binaries, loaders, manifest permissions, installed Play Asset Delivery splits or incompatible data formats require a newly signed complete APK set. A large file by itself can still be a content download if supported; APK versus content is chiefly a code/format boundary rather than just a byte threshold.

Release order: upload immutable assets -> validate sizes/hashes and native loadability -> publish manifest revision -> optionally enable the matching scheduled banner when artwork is available -> client downloads/stages/activates -> refresh visible banners. Test old-version compatibility and rollback. Never point unmodified official payment, telemetry or unrelated requests at the personal service.

## Acceptance gates

1. v0.3 enrollment: first app launch creates one durable local installation credential and attempts to register one server player before Link Start; show public code; a timeout/retry yields the same ID; restart and a same-signature update keep the ID; Clear Storage creates a new identity; logs redact secret; existing manually provisioned account unaffected.
2. Read-only integration: on-device private `GET /v1/me`, `GET /v1/player-state` and scheduled `GET /v1/banners` succeed; no draw POST.
3. Content manifest pilot: add one small optional Scout image and one revision; detect on next boot, show size/progress, verify SHA-256, stage and activate; cleanly recover from interrupted download; no APK rebuild. Do not turn on original native asset-cache claims until traced.
4. Larger compatible content packs only after the pilot passes. Charged draws require durable device journal and native reconciliation first.
