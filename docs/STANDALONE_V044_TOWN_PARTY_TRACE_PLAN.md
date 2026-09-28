# v0.4.4: Town and party native-reference mapping — read-only design

## Entry gate, verified on real BlueStacks

Device: existing Android Pie 64-bit `127.0.0.1:5595`, SAOMD EU build/versionCode 555. User explicitly confirmed **Town continues to display normally after installing v0.4.3**. Uploaded `SAOMD-v0.4.3-Kirito-Live-ID.log` (chat ref `turn434file0`) contains `native-kirito-master-confirmed`, original DummyDriver-generated vector **952** entries, unique masters **952**, one master **11001** at **local offline owned ID71**, generated offline level **70** (NOT server-authoritative player level). Read-only script `v0.4.3` completed after three stable full-vector returns at about 02:13:47 SGT, `noNativeChanges:true`; Java loader remains v0.4, authenticates existing installation, sees one server-owned character. No Scout/draw or save write.

Registered main backend account public code `SAO-0A3A7E7FB70EE041F5A9` owns master11001 Kirito at character level1 and rank1/EXP0, default favourite/party slot1. Legacy manual `TwinSky234` account remains parked. **Distinct ID namespaces**: master11001 / DummyDriver-owned ID71 / unrelated globally assigned backend-owned ID. Never pass backend-owned ID into native owned-ID lookup.

## What the v0.4.3 evidence does and does not establish

- The build-555 GameApi factory `libcocos2dcpp.so+0xdce210` returns a readable DummyDriver/character vector **only transiently inside native onLeave**. At startup first 16 samples are uninitialized; later three valid complete vector observations. Do not retain GameApi pointer for later timer dereference (v0.4.1 already failed this way).
- Native characters reside in pointer vector `api+0xe0/+0xe8`. Protected master getter `+0xb2c9d0` accepts `character+0x18`; protected level getter `+0xb2d224` accepts `character+0x70`, and local owned ID is `character+0x10`. This is now live-device verified for Kirito by the bounded synchronous scan.
- It **DOES NOT** establish that reducing the central vector to one pointer is safe: Town model, party selection scene, equipped-character links, cached list objects and/or save layer may retain other pointer or owned-ID references. Also, protected master getter callsites are not guaranteed to cover all direct pointer users.

## Next native investigation (planned; no v0.4.4 APK built at the time of this file)

Create only an **observe-only, fail-closed one-ARM64 diagnostic** to reveal actual native character readers when visiting Town and Party. A candidate method is a bounded native `Interceptor.attach` to the verified *read-only* protected master getter at `+0xb2c9d0`, installed AFTER the v0.4.3 full-vector/Kirito detection. During the getter call, count return-address-relative callsites and group successes into Kirito-vs-other-master reads by a coarse time window; emit only aggregate and callsite RVAs, not native pointers, bearer credentials or raw party/save data. Avoid probing callsites with unverified signatures. Cap samples, unique sites, memory and duration, and detach probe when finished. Verify this instrumentation's runtime performance in tests and actual Town before asking the user to open Party; abort on increased crashes, hangs or abnormal UI. Logcat timestamps and explicit opt-in user actions may be used to correlate Town/Party transitions, but *absence* of master getter activity does not prove there are no cached pointers. No native/game/save/API writes, no scout or draw. Keep old .so, Gadget, base APK, signer certificate and eight inherited splits unchanged.

Before an actual user APK build, prepare source ZIP, mock native getter/caller-site tests, pinned **previous v0.4.3 signed ARM64 SHA256 `483b4da140f3b54894819916a3d67e1d35503e6f9dbc8908fa86ffa3c428d2c1`**, exact signed v0.4 base SHA256 `c61b4267f49bb1a0adad3db3b11a8c91ed2a4e3b0baa088158c89d290dbee38b`, cert SHA256 `1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`. Require separate Windows sign, `-PreflightOnly` hash check of ACTUALLY INSTALLED original base+v0.4.3 ARM64, and ONLY THEN guarded inherit-existing one-split update on **5595**. Do not touch 5575/5585. No uninstall, new emulator, Clear Storage or disabled checks.

## Separate required v0.5 prerequisites

1. Update Android Java read-only profile loader (currently GET `/v1/me` + `/v1/player-state`) to also fetch and verify authenticated `GET /v1/owned-profile` with the installation Keystore credential; validate scope/build/version/complete/UUID/public code/one Kirito/party+favourite/rank as fail-closed. Do not print bearer/credential.
2. Use the registered-only pure planner `client/registered_owned_roster_policy.mjs`: mapping by **master ID** and strict cross-account ownership. Native ID71 must never become backend-owned ID. Do not merge all 952 offline entries into the registered account; merge-local route already 409 for registered accounts.
3. Identify validated Town, party and equipment reference ownership/lifecycle and gate visibility from the complete server-owned snapshot. Avoid raw deletion/splicing/freeing 951 native character objects, or setting Kirito's full DummyDriver character state level70 into a level1 account. Preserve last known good authenticated snapshot and fail safely when offline.
4. Verify Town/party UI, restart persistence, switching menu screens, failure/retry and exactly one initial Kirito on the real emulator **before** enabling Scout or charged draws.

This file is a design checkpoint, not a claim that native party references or a v0.4.4 install are already proven.

## Source overlay ready for user's Windows build — 2026-09-29 SGT

Implemented six-file source-only `SAOMD-v0.4.4-Town-Party-ReadOnly-ARM64-Overlay.zip` in the active conversation. **Exact ZIP:** 21,552 bytes; SHA256 **`120ea0c36035ebee45d0a851d874037f7943de24b8295c1c730090d111c7660e`**. ZIP CRC, member ordering and all six byte-for-byte source comparisons passed. It is an **overlay, not a signed/installable APK**. Files:

1. `client/standalone_boot_v044.js` — 12,835 bytes: v0.4.3-style verified immediate GameApi factory return at RVA `0xdce210`, protected master getter `0xb2c9d0`, level getter `0xb2d224`, one Kirito local owned ID71 expected but reads it live. After 3 stable complete vector samples and exactly one Kirito master11001, installs an **observe-only** Frida hook on the protected master getter and aggregates callsite RVAs + Kirito/non-Kirito/invalid counts in 10-second windows. Synchronous factory vector watch max16 status samples. Caps: 120s startup / 320 samples / max1024 character scan / 120s reader trace / 20,000 getter calls / up to 24 named callsites (+ overflow). Logs are aggregate, omit native pointer addresses/credentials. If the getter has no activity, log explicitly calls result inconclusive about cached pointers. No memory/save/party/backend writes, no Scout.
2. `tools/build_standalone_v044_reader_trace.py` — 9,067 bytes: strict prior v0.4+v0.4.1+v0.4.2+v0.4.3 signed lineage; pins v0.4 signed base SHA256 `c61b4267f49bb1a0adad3db3b11a8c91ed2a4e3b0baa088158c89d290dbee38b`, v0.4.3 signed ARM64 SHA256 `483b4da140f3b54894819916a3d67e1d35503e6f9dbc8908fa86ffa3c428d2c1`, same signing certificate `1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`, old original Game/Gadget hashes. Creates/signs exactly ONE ARM64 split in new output directory, preserves native/manifest/config/base, no install.
3. `tools/Upgrade-Standalone-v044-On5595.ps1` — 11,448 bytes: PS5.1 syntax, distinct `Known*Sha` constants and `*File` objects (no casefold name collision), validates local signed reports/files/certs, target only `127.0.0.1:5595`, requires nine installed build555 package splits, pulls and byte-hashes actual installed v0.4 base and **v0.4.3** ARM64, then safe `-PreflightOnly` no-write stop or separately approved Android inherit-existing single-ARM64 update. Does NOT delete data or replace base APK.
4. `tests/test_standalone_v044_reader_trace.py` — 9,192 bytes: mocked signature lineage, byte preservation, safety static checks and PS guard tests, includes regression that actually installed ARM64 is compared to **v0.4.3 hash, not v0.4.2 hash**.
5. `tests/test_v044_town_party_reader.test.cjs` — 7,512 bytes: mocked native GameApi and Frida listener, transient factory pointer invalid after onLeave, verified unique Kirito and per-callsite Town/Party classifications; malformed/duplicate/uninitialized guards, absent getter activity logged inconclusive, cap-detach, external caller categorization and synchronous vector watch.
6. `docs/STANDALONE_V044_TOWN_PARTY_READER.md` — 7,066 bytes: Windows build-only command, separate preflight, only-then install, ~2-minute user Town/Party navigation and logcat capture instructions.

**Tests completed locally:** with earlier v0.2 CLI/binary-manifest source hotfixes layered into disposable test fixture, 59 Python legacy+new tests **PASS**, 13 Node native/mock tests **PASS**, Node syntax + Python compile **PASS**, ZIP member CRC and byte equality **PASS**. The early attempt using the superseded v0.2 binary-manifest source failed one unrelated legacy decoding test; reapplying the already-existing v0.2 manifest hotfix to the disposable fixture made the complete suite pass (do not ignore failures or ship altered v0.2 into v0.4.4 ZIP). Actual Windows signing/PowerShell preflight and on-device v0.4.4 trace are **NOT yet performed**.

**NEXT USER STEP:** Extract source ZIP over existing `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test`, then **BUILD ONLY**:

```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
python -X utf8 -m tools.build_standalone_v044_reader_trace `
  --v04 "C:\SAOMD-Standalone-v0.4-Profile-Delta-r2" `
  --v041 "C:\SAOMD-v0.4.1-LateRoster-Delta" `
  --v042 "C:\SAOMD-v0.4.2-Return-Delta" `
  --v043 "C:\SAOMD-v0.4.3-Kirito-Mapping-Delta" `
  --bundle "C:\SAOMD-Bridge-Build" `
  --output "C:\SAOMD-v0.4.4-TownParty-Delta"
```

Ask for the full actual Windows one-APK signing output before giving the separate `-PreflightOnly` guarded updater. Once that preflight checks ACTUALLY INSTALLED bytes, and only then, separately instruct single split install. After successful install: clear ONLY Logcat, Town 25s → Party 25s → open one member selector without saving party 20s → return Town 20s, wait ~2m, capture `SAOMD_AUTOSTART`/identity/profile tags to `SAOMD-v0.4.4-TownParty-Trace.log`, and ask if all screens stayed functional. No Scout or charged draws, no new instance, no uninstall, no Clear Storage. See source overlay's included `docs/STANDALONE_V044_TOWN_PARTY_READER.md` for exact commands.
