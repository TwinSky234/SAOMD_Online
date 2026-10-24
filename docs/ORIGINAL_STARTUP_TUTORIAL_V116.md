# Isolated original startup and tutorial checkpoint V116

24 October 2026. Experimental MuMu Android user 10 only. This supersedes the V109/V110 installed-state notes; it does not certify complete original-online restoration.

## Verified runtime progress

- A reconstructed, explicitly lab-only `3/0` master row now matches build 555's content selector `3.0.2`. Native logging reports `asset master row found=1`. This is compatibility metadata for 13 recovered startup resources, not a recovered official complete release.
- The installed split assets contain no local `.manifest` file. The original manifest reader now falls back, only for an eligible fresh profile and a missing relative project manifest, to that profile's private staged original project manifest. Native logging reports `original local manifest loaded=1`; the earlier P100057 blocker no longer prevents Name Entry.
- Original Name Entry renders and accepted the isolated test name locally. The original Asuna combat tutorial, movement/quickstep/guard, boss introduction, and subsequent Klein/Kirito story scenes rendered. The current bundled 3.0.2 story tables support this observed portion; no missing original 2.4.0 story tables were recovered in this checkpoint.
- A reproducible tutorial transition crash at engine RVA `0xe386ec` was traced to the original `fetchUserParties` callback reading a null secondary vector. The dummy driver supplies a primary party vector and a null secondary vector. V115 normalizes only that absent secondary vector to a valid empty vector for the eligible fresh profile. It does not replace the primary list, select formation 1, copy party members, or rewrite account state. V115 continued through the story to the tutorial Scout screen.
- MuMu's original HTTPS downloader requested the hosted normal `version.manifest` and selected hashed project manifest. All seven lab metadata routes were verified against their exact local response bodies. A complete native resource-byte download with percentage/progress UI is **not yet verified**.

## V117 follow-up: blank tutorial Scout confirmed

The user completed the V116 tutorial navigation. The live MuMu capture shows a black content area with Back/Menu, and logs record `scout-original-tutorial-type4-forwarded` twice (13:21:16 and 13:21:33 on 24 October). No replacement list delivery followed those calls in the captured log. Together with the verified immediate-return dummy slot, this identifies an absent response path; routing to the original function alone is insufficient. This is not evidence of a database capacity error, a charged draw, or missing all banner artwork.

`tools/audit_tutorial_scout.py` now hash-checks both route-4 caller instructions, the empty list/draw driver slots, and exact original tutorial artwork against the APK's manifest. [Saved static audit](../analysis/saomd240/tutorial-scout-blank-v117.json). Original `image_lottery_tutorial_4005_s.png` exists and decodes successfully; its banner says Beginners Support Campaign / five-star character guaranteed. The image does **not** specify the complete server banner object, starter pool, weights, character delivery or tutorial completion receipt.

V117 also forwards draw route 4 to its original function before the regular paid-draw handler. This is staged and tested (two route fixtures; ordinary request types/routes continue), but **not installed**, because it would restart the tutorial without supplying the missing list/draw response. MuMu remains on V116 at the blank tutorial Scout screen. No charge, draw, grant, database write, account reset or formation change was made. A compatible tutorial list and free-draw response is still required; no unverified original reward rule has been invented.

## Tutorial Scout type 4

The native tutorial layer at `0xc44200` explicitly calls `GameApi::fetchLotteryActiveList` (`0xdecce0`) with request type **4**. The regular Scout adapter previously ignored that argument and injected the ordinary authenticated paid-banner list into the tutorial.

V116 captures the original list function before replacement and forwards request type 4 directly to it, returning before regular paid-list caching/delivery. Other list request types retain their existing path. This number is a **request type**, not a proven banner `info.type` or draw enum. No free banner, draw result, charge, grant, or starter character was invented.

The build tool patches only the embedded Scout module in the hash-pinned V97 boot payload, retaining all other modules, and prepends the startup bridge. Editing the repository Scout source alone would not modify that embedded payload, so both are updated. Frida's synchronous original-call chaining is the mechanism used; the routing fixture verifies type 4 forwards and ordinary types continue unchanged.

**Live free Scout completion remains pending.** The V97 dummy driver's original list slot `+0x298` at `0x12c7790` is an immediate `ret`, and its draw slot `+0x2a8` is also empty (see CLIENT_TRACE.md). Restoring the original request route therefore does not establish that a tutorial response or free draw exists. A verified tutorial response/delivery implementation may still be required. V116 was installed successfully and reached Name Entry and Asuna training again; automated swipes were rejected by Android with INJECT_EVENTS errors, and manual advancement to Scout was requested.

## Preserved state and remaining limits

- No BlueStacks APK installation, database account/formation write, account-cap change, account deletion, wallet grant, or paid Scout draw was made in this checkpoint. Existing BlueStacks account/formation preservation is by leaving them untouched.
- MuMu user 10 reuses its already registered isolated credential. Four registered accounts were observed; no fifth registration was attempted. MuMu owner user 0 remains separate.
- Name Entry submission is local only so far: a database check found zero persisted `MuMuTest` display names. Name persistence and tutorial completion acknowledgement are not integrated. Relaunch currently repeats Name Entry and Asuna training.
- Exact missing original resources remain 1,102 main and 17 preload. The 13 publicly hosted resources total 2,252,808 bytes. Public import remains disabled. Lab metadata explicitly declares `official_release=false` and `complete_tutorial=false`; no full release was published through account bootstrap.
- Full startup download UI, free tutorial Scout, tutorial completion/persistence, server reward rules, and a complete onboarding replay remain unfinished. Existing general crash limitations are not declared solved.

## Reproducible artifacts and validation

Source APK 2.4.0: 772,584,084 bytes; SHA-256 `604fd7eef72410fe6d33d891571c19c93d3accb6e43e52645895948b03e743d8`.

MuMu V116 signed ARM split SHA-256: `65e36e506bdaed61fff05c39aee5b5fe14b4ac6a07fb5e73e229a7b13d15f64a`. Base remains V106 (`bc4c1a361604e0019371a302d77632438aa2f2982857bcd185446a4725c2dfa0`). Seven installed splits retained, app data preserved through inherited PackageInstaller session. Android user 10 is selected, game left in the tutorial.

The game engine (`16a644657ea2f563145cc84427fdef892720b61f034413e02d61ed23e03de3c6`) and Gadget loader remain unchanged. The candidate changes only the boot script and native bridge library. The compiled native bridge SHA-256 is `eedee28af877ea3dc14182e2d09e0fcd6e00583bcffd3dd4d92352494ed1592f`.

Validation: 15 Python startup/metadata integration checks, 15 JavaScript startup/routing/asset checks, compiled native mode/URL/manifest and empty-secondary-vector emulation checks, APK alignment/signature verification, and exact public response verification for seven metadata routes. Native emulation checks are isolated fixtures, not a substitute for a completed live tutorial.

Local private diagnostics/screenshots and signed candidates are under `outputs/mumu-first-login-v111` through `v116` outside this repository. Raw logs, backup tar, credentials and account data are not committed. Stable rollback artifacts remain V95 Java/V97 ARM as documented in V109.
