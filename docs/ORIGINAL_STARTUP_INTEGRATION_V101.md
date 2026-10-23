# Original startup integration checkpoint — 24 October 2026

The original username/download UI resources and the persisted fresh-install
handoff are now prepared together. **Original onboarding is not enabled or
validated end to end.** The game candidate was not installed; both SAOMD
clients retain their V95 bases/V97 ARM splits. No database, ownership, reward,
party-member or selected-formation changes were made.

## Additional recovery

An archived package from [Gacha Games Archive](https://archive.org/details/gacha-archive-2)
was downloaded and checked against its published size and SHA-1:
893,516,549 bytes; `a9cbf1b2f5c1bbfe6635168c5d8d85bc69ace018`.
Its inner asset pack provided one additional exact original-manifest match:
`data/bonus_mission.bin`, 2,140 bytes, MD5
`9dad75bfa45558f1c7e213b68e72bb14`, SHA-256
`132ad975fa371cb6362076b0b82c3213f7735584d2ad7943a2849266bb3683c6`.
The stored object was read back and verified. No bonus rewards were enabled.

Combined main-manifest recovery is **26,042 records**, alongside 17,241
bundled records; **1,102 main records remain missing**. Preload remains 144
bundled / 1 recovered / 17 missing. Stores now contain 24,634 unique recovered
objects / 2,904,873,963 bytes. The new store is
`outputs/original-resource-recovery/archived-offline`.

Additional repository trees and the public asset repository's quest-table
history were checked. The latter has only one quest-table revision, and the
other resource tree had no basename candidates among the unresolved files.
This search did not recover original quest, stage or story-content tables.
See [source and object evidence](../analysis/saomd240/archived-resource-recovery-v101.json).

## Username and downloading graphics

`tools/prepare_original_startup_ui.py` follows declared CSB resource-path
strings, checks sprite frames against their referenced atlas dictionaries,
then resolves atlas textures and bitmap-font pages. It stages 13 exact original
resources covering name_input_s, download_s and download_bar_s. There are no
missing declared references in those layouts.

This closes a gap in the earlier preload-only staging: the name/download
layouts also use `ui/common_atlas_s/common_atlas_s.plist` and its texture from
the main manifest. Both are now included. The original font files and
progress-bar font page are included as well.

The staged folder is `outputs/original-startup-ui-v101`. This is static declared
UI dependency evidence, not a rendered screen or closure for dynamic native
resources, loading-character animations or tutorial battles.

The resource mirror now accepts manifest-pinned original `/assets/en/...`
CDN paths, including normalized package `/./` paths and preload host aliases.
It keeps the existing hash checks and range/resume behavior. Unknown URLs,
missing resources and corrupt payloads never become successful downloads.
All 13 real original UI resources passed full and resumed HTTP delivery at
their original CDN paths on a temporary loopback server, which was then stopped.
TLS/host routing and the live native asset-manager callback are **not wired**.

[Declared dependencies](../analysis/saomd240/startup-ui-dependencies-v101.json) ·
[Full/resume HTTP evidence](../analysis/saomd240/startup-ui-cdn-checks-v101.json)

## Persistent fresh-player handoff

`SaomdFirstLoginLedger` records an empty-install observation before native
loading, then binds it to the credential fingerprint and authenticated account
UUID. It persists atomically and rejects existing account/native/party state,
mismatched credentials/accounts, corrupt metadata and ambiguous registration
replies. Completion is a separate state; scene entry does not mark it complete.
The credential itself is never written to this ledger or logged.

`SaomdOriginalFirstLogin` provides the Android AtomicFile adapter and a cached
JNI-readable eligibility result. Existing installations without a previously
recorded fresh-install ledger return before creating new onboarding metadata.
Bound incomplete enrollments can resume with the same credential/account.
If the first successful registration response was lost before its creation
acknowledgement was saved, `created=false` remains ambiguous and is rejected;
a durable server enrollment acknowledgement is still needed for that case.

The experimental native gate now correctly expects the account **UUID** from
registration. It previously expected a numeric multiplayer ID. The separate
Photon/game ID is not written or changed by this work.

The installed identity handler is v0.4; its checked-in Java source is older.
`tools/build_original_first_login_observer.py` therefore decodes the pinned
V95 base and inserts three targeted hooks into that implementation: before
native loading, after fresh credential persistence and after validated
registration. It does not rebuild the old identity Java source. The builder
checks the base SHA-256, rejects unknown/already-patched methods and restricts
the support DEX to the four intended helper classes.

The unsigned observer candidate is in
`outputs/first-login-v101/observer-candidate-final.apk`.
Only `classes.dex` changes; `classes5.dex` is added. All other original payloads
are byte-for-byte preserved, apart from removed signing entries. Native
libraries, UI activation and gameplay code are unchanged. This candidate is
metadata integration, **not a complete onboarding build**.

## Tests and live limit

27 Python regressions, 3 JavaScript regressions and 28 host-Java ledger
assertions pass. The helpers compile against Android 35 and convert to DEX.
The targeted base candidate assembles and passes payload-difference checks.

A separate Android instrumentation probe used package
`com.saomd.onboardingprobe.v101`, its own data directory, no game/native
libraries and no network permission. 5595 went offline after its installation;
after the user reopened it, the probe package was not present and no test
result was available. A second installation was followed by another
disconnect. No further probe installs were attempted. **The Android probe
is unconfirmed; no emulator/hardware crash cause is established.** The probe
manifest's version metadata was added afterward and has not been retested.

After the first reopen, 5595's selected-party file retained its before-test
SHA-256 `56835c90767cc23561d8d5276a1212576ae7c729aa09d0728c27567a93aa5cad`.
The gameplay candidate was never installed and the current account was never
initialized or reset. See [candidate/test evidence](../analysis/saomd240/first-login-observer-candidate-v101.json).

Remaining integration includes authenticated name persistence, routing the
native downloader to verified delivery, original tutorial API/model responses,
missing story/quest resources, and an isolated fresh-profile Android playthrough.
Do not activate the native reset/name/tutorial sequence over either existing
account merely because the graphics are available.
