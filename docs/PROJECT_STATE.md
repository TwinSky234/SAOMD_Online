## P4.48.68 REVIEW PASS — READY FOR INSTALL (2026-10-14 SGT)

Review result:
- exact installed P4.48.67 still matches Prepare.
- candidate preserves libcocos and every non-boot payload byte-for-byte.
- P4.48.67 embedded JSON renderer remains unchanged.
- persistent fallback is pinned to captured Notices string shape: index=0, cleanCache=1, firstByte=113, size=102.
- original scene/tag-15 fallback remains as backup.
- Review performed zero installation/game-state/backend changes.

Next test after one-shot install:
1. open Notices and confirm JSON renderer.
2. close it.
3. wait >15 seconds.
4. reopen Notices.
5. confirm it still renders privately and does not return to Wright Flyer.
6. collect P4.48.68 log.

---

## P4.48.68 PREPARED — PERSISTENT NOTICES JSON BRIDGE (2026-10-14 SGT)

Problem after P4.48.67:
- first Notices open renders correctly.
- later reopen can fall back to the dead Wright Flyer WebView URL.
- cause: P4.48.67 inherits P4.48.66 one-shot 7-second fallback; after one rewrite it disarms.

Runtime signature from successful P4.48.67 log:
- wrapper entry index=0.
- cleanCache=1.
- firstByte=113 (0x71).
- libc++ size field at +8 is 102 bytes.
- 102 exactly equals the captured original announcement URL length:
  https://api-defrag-eu.wrightflyer.net/webview/announcement?phone_type=2&lang=en&user_id=1&os_version=9

P4.48.68 behavior:
- preserves P4.48.67 embedded renderer byte-for-byte.
- augments decode logging with libc++ size/capacity fields.
- persistent fallback redirects any later wrapper call matching:
  index=0, cleanCache=1, decoded raw empty, firstByte=113, size=102.
- original scene/tag-15 7-second fallback remains as backup.
- no Shop/payment/wallet/ownership/save/Scout/MULTI/story mutation.

Pinned source:
- installed P4.48.67 ARM64 SHA256 662e70e3960f788d121cb9e8ae8d46570a89acb9abd1a39ba535e35319ac94b7
- installed P4.48.67 boot SHA256 e7eb616c31930b75d901ca26ca50ff23e7a29c18fe96fd1800edf49182f14dc0
- libcocos SHA256 76c67502ba8fac19d931c11bbfeaa3bbbbf83ead826c5ba6670b2ffe2ec72b44

Package ZIP SHA256:
- 7ef7cac8123fbb865583d7f934cfc52542563e724fb27b0bcecfd9f6944335e8

---

## P4.48.67 DEVICE SUCCESS — NOTICES JSON RENDERER WORKING (2026-10-14 SGT)

User confirmed P4.48.67 renders the Notices screen successfully in-game.

Device/runtime proof:
- PackageManager updated SAOMD and retained existing app data.
- P4.48.66 wrapper fallback rewrote the Notices WebView target to embedded data:text/html content.
- Android WebView loaded the embedded renderer normally.
- renderer displayed the database-driven card "Private Server Notices Online" with SAOMD-style layout.
- visible fields include category "Normal", date, fallback banner, title and chevron.
- no raw HTML source and no Wright Flyer DNS error.

Independent backend proof:
- Supabase function_edge_logs at 2026-10-14T12:43:24.765Z show Android WebView requested:
  /functions/v1/saomd-notices/v1/notices
- response status: 200
- response Content-Type: application/json; charset=utf-8
- confirms end-to-end path: SAOMD -> embedded renderer -> Supabase JSON -> rendered notice.

Current architecture:
- notice content stays database-driven.
- image_url can provide promotional banners later without APK rebuild.
- title/body/category/dates/pinned/image_url are live content fields.
- current fallback banner appears because the test notice has no image_url.

Next optional polish:
1. upload/set a real banner image URL for the test notice.
2. verify notice detail view on tap.
3. add more notices and test schedule filtering/order.
4. continue Shop restoration separately; P4.48.67 did not change Shop behavior.

---

## P4.48.67 REVIEW PASS — READY FOR ONE-SHOT INSTALL (2026-10-14 SGT)

Device Review result:
- exact installed P4.48.66 still matches Prepare.
- candidate preserves libcocos and every non-boot payload byte-for-byte.
- P4.48.66 scene/tag-15 one-shot WebView bridge is preserved.
- bridge target is embedded SAOMD-style HTML fetching only /v1/notices JSON.
- notice images render from image_url; title/body/dates/category remain database-driven.
- Review performed zero installation, game-state or backend changes.

Prepared candidate hashes:
- source ARM64: d2e1f9ffed954238c3ce1c97b6b4f6776e9e39ef5c101e9bf84f54bb3b132514
- source boot: 54cdde71361d984aced82525b210397c18fb273c4040afc774c7e87810c2dc90
- candidate boot: e7eb616c31930b75d901ca26ca50ff23e7a29c18fe96fd1800edf49182f14dc0
- candidate APK: 662e70e3960f788d121cb9e8ae8d46570a89acb9abd1a39ba535e35319ac94b7

Next: one-shot install on 127.0.0.1:5595, clear log, launch, test MENU -> Notices only, then collect evidence.

---

## P4.48.67 PREPARED — EMBEDDED NOTICES JSON RENDERER (2026-10-14 SGT)

Reason:
- P4.48.66 successfully redirects Notices to the private Supabase service.
- Supabase hosted Edge Functions serve HTML responses as text/plain on the default domain, so literal HTML source is displayed.
- JSON responses remain suitable for dynamic data delivery.

P4.48.67 architecture:
- preserve P4.48.66 scene/tag-15 one-shot WebView bridge.
- replace the P4.48.66 notice target with an embedded data:text/html renderer.
- renderer fetches live JSON from saomd-notices/v1/notices.
- renderer visually approximates original SAOMD Notices: grey cards, blue type tab, date row, wide banner, centered title, orange chevron, in-page detail view.
- if image_url exists, the banner is loaded dynamically; if absent, a generated private-server banner is shown.
- title, body_text, category, starts_at, ends_at, pinned and image_url remain database-driven.
- future notice edits and banner URL changes require no APK rebuild.
- no Shop/payment/wallet/ownership/Scout/MULTI/story/save mutation.

Pinned source:
- installed P4.48.66 ARM64 SHA256 d2e1f9ffed954238c3ce1c97b6b4f6776e9e39ef5c101e9bf84f54bb3b132514
- installed P4.48.66 boot SHA256 54cdde71361d984aced82525b210397c18fb273c4040afc774c7e87810c2dc90
- libcocos SHA256 76c67502ba8fac19d931c11bbfeaa3bbbbf83ead826c5ba6670b2ffe2ec72b44

Package ZIP SHA256:
- 628d8010568c74e60e80384fce8d3f05db6eb27e8f4e199e0c440607a0ac478d

---

## saomd-notices v3 — HTML rendering header fix (2026-10-14 SGT)

Device reached the private Supabase Notices endpoint successfully, proving P4.48.66 bridge connectivity. However the page rendered literal HTML source because the live Edge response was logged as Content-Type text/plain.

Backend-only fix deployed:
- saomd-notices upgraded to v3 ACTIVE.
- HTML responses now use an explicit Headers object.
- content-type is explicitly text/html; charset=utf-8.
- content-disposition is inline.
- response body is a Blob typed text/html.
- cache-control remains no-store.
- no APK/game-state change required for this header fix.

Next proof: reload Notices (or open the private announcement URL with a cache-busting query such as v=3) and confirm the styled page renders instead of literal HTML source.

---

## P4.48.65 DEVICE RESULT / P4.48.66 PREPARED (2026-10-14 SGT)

P4.48.65 runtime evidence:
- all intended hooks attached successfully.
- exact WebView wrapper hook at 0x16D7D60 fired when Notices opened.
- pre-NewStringUTF hook at 0x16D7DCC also fired, but its observed x1 C string was empty.
- Android WebView then loaded the old Wright Flyer announcement URL unchanged, so no rewrite occurred.
- therefore the issue is not hook installation; it is unreliable register/string context at the interior pre-NewStringUTF hook in this BlueStacks translation environment.
- P4.48.65 bridge-health before testing showed zero web rewrites and zero Shop endpoint hits.
- no Shop layer / product-list / GREE result events were present in this specific log.

Static verification of build555 WebView wrapper:
- 0x16D7D78 moves incoming x1 std::string object into x21.
- 0x16D7DB8 reads the libc++ short/long flag byte.
- long form loads data pointer from x21+0x10 at 0x16D7DC0.
- short form uses x21+1 at 0x16D7DC8.
- JNI call sequence begins at 0x16D7DCC.

P4.48.66 design:
- keep all previous P4.48.62 Menu/Shop activation unchanged.
- perform mutation at the stable WebView wrapper argument instead of the unreliable interior hook.
- first attempt exact libc++ string decode/rewrite.
- fallback: scene/tag 15 arms a 7-second one-shot window; only the next index-0 WebView can be redirected to the private saomd-notices announcement page.
- fallback disarms immediately after one rewrite.
- controlled test is Town -> MENU -> Notices promptly, with no other WebView opened in the window.
- no Shop/payment/wallet/ownership mutation.

Pinned source required:
- installed P4.48.65 ARM64 SHA256 86f34e12e080ff230514795e7b33873de14e806e3e6c7d9097d774674516e6ba
- installed P4.48.65 boot SHA256 7df2c8da2249b0adf0d74f25c7153e1abc9178b4e36fe18661bc14447cbb5e1f
- libcocos SHA256 76c67502ba8fac19d931c11bbfeaa3bbbbf83ead826c5ba6670b2ffe2ec72b44

---

## P4.48.65 INSTALLER FIX1 — POWERSHELL $PID COLLISION (2026-10-14 SGT)

Original P4.48.65 installer stopped before installation because it assigned to `$pid`. PowerShell variable names are case-insensitive, so `$pid` collides with the read-only automatic `$PID` variable. Fix: rename the local process variable to `$gamePid`. This failure occurred before the install-attempt marker and before PackageManager installation, so the prepared/reviewed APK candidate remains unchanged and does not need to be rebuilt solely for this script correction.

---

## P4.48.65 PREPARED — EXACT NOTICES URL BRIDGE (2026-10-14 SGT)

Screenshot confirms original Notices URL still reaches Android unchanged and fails with ERR_NAME_NOT_RESOLVED. P4.48.65 moves interception to build555 RVA 0x16D7DCC, immediately before JNI NewStringUTF, so it can inspect and replace the raw URL C string without Frida Java API or libc++ string decoding. Rewrite scope remains announcement pages only and preserves query parameters. Shop remains trace-only; corrected static product-list endpoint xref is 0xE1785C inside routine 0xE17624.

Pinned source: P4.48.64 ARM64 fdb709232bb64d5ed59bd6053cc7009685ba59f28ac6e1aa5e39ded2c2021155; boot e540940df7957fe7423a049dbd0ab3f7ae8c78b2b073eeadf56cac7e4eeeea26; libcocos 76c67502ba8fac19d931c11bbfeaa3bbbbf83ead826c5ba6670b2ffe2ec72b44.

---

## P4.48.64 DEVICE TEST — NOTICES AND SHOP STILL UNRESOLVED (2026-10-14 SGT)

User confirmed P4.48.64 installed and tested both controls; neither works.

Source file: P4.48.64-NATIVE-NOTICES-SHOP-20261014-144037(1).log
- Android PackageManager updated the package and explicitly retained existing data at local 14:39:54.
- app launched around local 14:40:00.
- P4.48.64 trace records scene transition entries at 14:40:05, 14:40:09 and 14:40:12.
- original Town diamond_shop_base is visible=1 (P4.48.62 patch persisted).
- native scene request at 0xE7FDF4 with a0=15 occurs twice at 14:40:18.593 and 14:40:22.513.
- native WebView announcement rewrite marker is absent; native WebView URL observation marker is absent; native shop product list / payment callbacks absent from retained log.
- P4.48.63 Java-hook polling still times out; must not rely on Frida Java bridge.
- Cocos2dxWebViewHelper$11.run / Android WebView.loadUrl stack appears about 14:40:20, but this does not prove navigation to private service.
- numerous chatty collapses occur at process startup, so no conclusion about whether individual P4.48.64 hooks attached from missing start markers.
- P4.48.64 Review PASS verified structure, NOT end-to-end behavior.

Independent live Supabase evidence:
- saomd-notices function active at v2.
- saomd.notices has 1 published, currently scheduled notice.
- Supabase function_edge_logs for 2026-10-14 06:35-07:00 UTC contain ZERO saomd-notices path requests.
- in 06:39-06:43 UTC game activity reached other Supabase functions including saomd-api /v1/owned-profile, /v1/player-state, /v1/me, /v1/scout/catalog, /v1/story/progress, and bootstrap/content.
- Thus existing game-Supabase transport works generally, but original Notices action never reached the Notices service during this test.

Next engineering step: make narrow read-only trace at the TRUE announcement producer or native WebView JNI dispatch, record actual FULL URL irrespective of host/path, and correlate with menu tap before any new redirect; do not blindly redirect unrelated URLs.
Next Shop step: prove which callback invokes when original Town SHOP touched, then trace GREE product list / GameApi catalog separately; do not add purchasing or wallet changes.
Avoid repeated installs merely to restore button visuals; P4.48.62 visuals already done. No game/data modifications performed as part of this analysis.

---

## P4.48.62 DEVICE RESULT / P4.48.63 NOTICES BRIDGE PREPARED (2026-10-14 SGT)

P4.48.62 device result:
- original Town SHOP quick button is visibly restored.
- original MENU entries Notices, Friends, Items, Notification, Gift Box, Exchange Shop and Guild are visibly active again.
- Status / Missions / Other remain active.
- runtime proof shows diamond_shop_base resolves, is visible=1, and receives touch-state=1.
- pressing Town SHOP still produces no visible shop screen, so remaining Shop work is downstream callback/data/payment behavior, not visibility/touch.
- pressing Notices reaches enabled original announce UI but the user receives an unable-to-connect result, so remaining Notices work is server/transport content.

Notices backend now created:
- new table saomd.notices.
- fields include title, body_text, category, starts_at, ends_at, published, pinned, optional image_url and timestamps.
- RLS enabled; no direct client table policy is created.
- public game reads are through dedicated Edge Function saomd-notices.
- live Edge Function saomd-notices version 2 is ACTIVE.
- public routes:
  - /health
  - /v1/notices
  - /announcement
  - /announcement-detail?id=...
  - /announcement_maintenance.json
- active scheduling rule:
  published=true AND starts_at<=now() AND (ends_at IS NULL OR ends_at>now()).
- one temporary 7-day verification notice was inserted as id 1:
  Private Server Notices Online.

P4.48.63 client milestone:
- source must be exact current P4.48.62 activation lineage.
- preserves P4.48.62 libcocos SHA256:
  76c67502ba8fac19d931c11bbfeaa3bbbbf83ead826c5ba6670b2ffe2ec72b44
- appends only a narrow boot bridge/trace before the proven P4.48.59 anchor.
- hooks Cocos2dxWebViewHelper.loadUrl.
- rewrites only old Wright Flyer /webview/announcement, announcement-detail and announcement_maintenance.json URLs to the saomd-notices Edge Function.
- all unrelated WebView URLs are preserved.
- hooks getaddrinfo read-only for Wright Flyer / Supabase host evidence.
- Town SHOP remains trace-only in this milestone; no payment, purchase, wallet or product mutation.

Test order:
1. Prepare / Review.
2. manually close SAOMD.
3. one install on 127.0.0.1:5595.
4. launch -> MENU -> Notices and verify the temporary database notice appears.
5. return Town -> press SHOP once; do not buy anything.
6. Collect log.
7. if Notices still fails before WebView rewrite, use captured DNS/native evidence to bridge original GameApi announcement fetches next.
8. use Shop trace to identify whether the remaining blocker is callback, GameApi catalog, or Gamelib payment initialization.

Security note:
- Supabase currently reports saomd.item_inventory has RLS disabled. Do not auto-enable until required policies are designed because enabling RLS without policies would break current access.

---

## P4.48.62 — ORIGINAL MENU + TOWN SHOP STATIC ACTIVATION PREPARED (2026-10-14 SGT)

Exact native binary inspected:
- uploaded libcocos2dcpp.so SHA256:
  2c4a79131dc1846353c67a4cfa568e1870a11e373499f5c97c52bb9df3b17958
- exact size: 38,381,824 bytes.
- ELF first executable LOAD maps RVA == file offset for all patch locations below.

Static MenuPopupUI map:
- Notices:
  - node_announce lookup at 0x1238ECC.
  - callback route string: announce.
  - local offline-disable path calls menu-button state setter with 0 at 0x1238FA8.
- Items:
  - node_item lookup at 0x1238FF4.
  - callback route: itemstrage.
  - local offline-disable setter arg 0 at 0x12390CC.
- Gift Box:
  - node_gift_box lookup at 0x1239118.
  - local featureId 1 consumed at 0x123920C.
- Status:
  - node_status lookup at 0x1239368.
  - currently active; preserve.
- Friends:
  - node_friend lookup at 0x1239478.
  - callback route: friendlist.
  - local offline-disable setter arg 0 at 0x1239550.
- Notification:
  - node_notification lookup at 0x123959C.
  - callback route: notification.
  - local offline-disable setter arg 0 at 0x123966C.
- Exchange Shop:
  - node_exchangeshop lookup at 0x1239704.
  - callback route: exchangeshop.
  - featureId 15 local result consumed at 0x12397E0.
- Missions:
  - node_mission lookup at 0x1239830.
  - P4.33 local Mission release patch at 0x1239858 remains preserved.
- Guild:
  - node_guild lookup at 0x12399CC.
  - callback route: guild.
  - featureId 16 local result consumed at 0x1239AB4.
- Other:
  - node_others lookup at 0x1239B54.
  - callback route: other.
  - currently active; preserve.

Town Shop static proof:
- diamond_shop_base lookup returns at 0xFD383C.
- vtable slot 0x160 resolves to original visibility setter.
- 0xFD3890 currently sets w1=0 before that setter; runtime caller return is 0xFD389C.
- therefore Town SHOP can be restored with one local false->true instruction, without fake UI.

P4.48.62 planned static changes (8 instructions total):
- 0xFD3890: 0x2A1F03E1 -> 0x320003E1  Town SHOP visible.
- 0x1238FA8: 0x2A1F03E1 -> 0x320003E1  Notices enabled.
- 0x12390CC: 0x2A1F03E1 -> 0x320003E1  Items enabled.
- 0x123920C: 0x12000008 -> 0x320003E8  Gift Box local feature result true.
- 0x1239550: 0x2A1F03E1 -> 0x320003E1  Friends enabled.
- 0x123966C: 0x2A1F03E1 -> 0x320003E1  Notification enabled.
- 0x12397E0: 0x12000001 -> 0x320003E1  Exchange Shop local feature 15 result true.
- 0x1239AB4: 0x12000008 -> 0x320003E8  Guild local feature 16 result true.

Expected patched libcocos SHA256:
- 76c67502ba8fac19d931c11bbfeaa3bbbbf83ead826c5ba6670b2ffe2ec72b44

Scope:
- current P4.48.61.4 boot must remain byte-for-byte unchanged.
- BASE unchanged.
- Status / Missions / Other unchanged.
- Scout / MULTI unchanged.
- no backend, wallet, ownership, quest/story, save or Supabase changes.
- first device proof is SCREEN OPENING ONLY; no purchase, gift claim, exchange, friend or guild transaction yet.

---

## P4.48.61.4 RESULT — STAGED MENU/SHOP PROBE SUCCEEDED (2026-10-14 SGT)

Device proof:
- staged probe bootstrapped and all four observers attached.
- strict native entry pins at 0xDEFFB4 and 0xFB0A40 no longer match original prologue words because those addresses are already instrumented by earlier boot hooks; observed first words include 0x58000050 / 0xD65F0200 trampoline form.
- despite pin mismatch, attaching observation hooks at the live addresses worked and produced stable repeated MenuPopupUI traces.

Town evidence:
- announce_base resolved at return 0xFD36A8.
- mission_base resolved at return 0xFD3724.
- diamond_shop_base resolved at return 0xFD383C.
- original Town shop visibility call returned from 0xFD389C with value=0, directly proving the original Town SHOP quick node is explicitly hidden in current state.
- mission_base later receives visible=1; announce_base receives visible=0.

Menu release-gate evidence, repeated across opens:
- 0x1238D9C -> featureId 14 -> result 1.
- 0x1238E10 -> featureId 4 -> result 1.
- 0x123920C -> featureId 1 -> result 0.
- 0x12397E0 -> featureId 15 -> result 0. This remains the known Exchange Shop gate.
- 0x1239858 -> featureId 1 -> result 0. P4.33 separately forces the captured Mission result after this original call.
- 0x1239944 -> featureId 1 -> result 0. Mission follow-up gate remains original.
- 0x1239AB4 -> featureId 16 -> result 0.

Current interpretation:
- Exchange Shop is definitively blocked by featureId 15 in MenuPopupUI.
- Town SHOP quick button is definitively hidden by setVisible(false) at return RVA 0xFD389C.
- featureId 16 is another disabled menu feature but its visible label should not be asserted until static/callback correlation is pinned.
- other grey menu entries are not all explained by the release-gate results alone; some are likely controlled by separate button-state/callback logic.
- no broad/global release-gate bypass should be used.

Next evidence step:
- pull the exact currently installed P4.48.61.4 ARM64 split from 5595 and inspect the MenuPopupUI native windows around 0x1238C00..0x1239C00 plus Town shop 0xFD3860..0xFD38B0.
- use static instruction/literal/callback correlation to label each menu node/callback before behavioral activation.
- first activation candidate should remain narrow: original Town SHOP visibility and individually proven Menu button gates only.

---

## P4.48.61.3 REVIEW PASS — READY FOR ONE-SHOT INSTALL (2026-10-14 SGT)

User Fix2 Review result: PASS.

Pinned lineage:
- source ARM64 SHA256:
  acf00d1aeab11f29963aafb55dc913414fd6fc62a3df3438616470b9c00e6879
- source boot SHA256:
  bfe93d8e2a02a96cbbe3b2029fd88ca9592463aa9091d1c6b1d9d6e785124d55
- candidate boot SHA256:
  14567961ea9598de0f0c757409448fc45e997b90ee9e58c1aa29a8edf4b0a449
- candidate APK SHA256:
  b73116a2493f29851a82508f114d88d3a7d553590bb1662995daa786d0250e4a

Verified:
- installed P4.48.61.2 still matches captured source.
- structural verification passed using the actual report path.
- P4.48.61.3 remains read-only.
- full Menu/Shop probe is inserted before the proven P4.48.59 execution anchor.
- zero installation/game-state/backend changes occurred during Review.

Next:
1. manually close SAOMD completely.
2. from the original Fix1 kit, run Install-P44861.3-Menu-Shop-Probe.ps1 -Apply once.
3. launch -> Town -> open MENU 5-10 sec -> close -> open MENU again 5-10 sec.
4. do not tap grey buttons.
5. collect P4.48.61.3 log.

---

## P4.48.61.3 PREPARE — DEVICE LINEAGE PINNED (2026-10-14 SGT)

User Prepare result on BlueStacks 5595:
- source installed P4.48.61.2 ARM64 SHA256:
  acf00d1aeab11f29963aafb55dc913414fd6fc62a3df3438616470b9c00e6879
- source installed P4.48.61.2 boot SHA256:
  bfe93d8e2a02a96cbbe3b2029fd88ca9592463aa9091d1c6b1d9d6e785124d55
- prepared P4.48.61.3 candidate boot SHA256:
  14567961ea9598de0f0c757409448fc45e997b90ee9e58c1aa29a8edf4b0a449
- signed P4.48.61.3 candidate APK SHA256:
  b73116a2493f29851a82508f114d88d3a7d553590bb1662995daa786d0250e4a
- preparation result: PASS.
- full read-only Menu/Shop probe is inserted before the proven P4.48.59 execution anchor.
- next required gate is Review only; no installation has occurred yet.

---

## P4.48.61.2 RESULT — BOOT POSITION PROVEN; P4.48.61.3 FULL MENU/SHOP PROBE READY (2026-10-14 SGT)

P4.48.61.2 device result:
- package update succeeded and build555 launched normally.
- known-working P4.48.59 lifecycle marker emitted at startup.
- P4.48.61.2 marker emitted immediately afterward:
  - SAOMD_MENU_P448612
  - event bootstrap-before-p44859-delayed
- therefore JavaScript placed before the P4.48.59 module executes correctly.
- conclusion: the original P4.48.61 no-output failure was a boot-position/order problem, not an APK install failure and not evidence that the Menu/Shop native hooks themselves are invalid.

P4.48.61.3:
- full read-only Menu + Town Shop mapping probe is moved to the proven pre-P4.48.59 execution position.
- still observation-only; no disabled control is enabled yet.
- target evidence remains:
  - MenuPopupUI release feature IDs/results
  - node lookups
  - visibility/touch-state writes
  - known Exchange Shop featureId 15 correlation
  - Town diamond_shop_base observation
- source candidate will use the exact currently installed P4.48.61.2 ARM64 as its input and dynamically pin its source ARM64/boot hashes during Prepare.
- backup emulator 5555 remains forbidden.

Test gate:
1. Prepare against current 5595 installation.
2. Review.
3. one authorized ARM64-only install while app is manually closed.
4. launch Town.
5. open MENU 5-10 seconds, close it, open it once more.
6. do not tap grey controls.
7. collect P4.48.61.3 log.
8. only then design the activation milestone.

---

## P4.48.61 DEVICE RESULT — PROBE DID NOT EMIT; P4.48.61.1 INSTALLED-BOOT CHECK REQUIRED (2026-10-14 SGT)

Observed from uploaded P4.48.61 collector log:
- the package update completed and build555 launched normally afterward.
- the older P4.48.59 Photon lifecycle markers still execute after the update.
- ZERO `SAOMD_MENU_P44861` events were captured.
- therefore no Menu/Shop feature-gate mapping result may be claimed from this run.
- do NOT enable Shop/Menu controls yet.

Interpretation:
- either the installed boot payload does not actually contain the P4.48.61 append, or
- the append is present but its bootstrap never executes.
- the log alone cannot distinguish those cases.

Next diagnostic:
- `tools/m8/Inspect-SAOMD-P4.48.61.1-Installed-Boot.ps1`
- READ ONLY; no install, force-stop, Clear Data, backend/game-state write.
- pulls only installed ARM64 from 5595.
- records installed ARM64/boot hashes.
- checks whether installed boot contains:
  - SAOMDP44861MenuShopProbe
  - SAOMD_MENU_P44861
  - P4.48.59 / P4.48.58 / P4.48.55 lineage markers
- if the local candidate manifest is available, compares installed boot SHA with prepared candidate boot SHA.

Decision gate:
- marker absent => fix packaging/install lineage before any further runtime probing.
- marker present + candidate match => build a minimal bootstrap-only P4.48.61.2 trace to isolate execution/guard behavior.
- no activation patch until one of those paths is proven.

---

## CURRENT CHECKPOINT — P4.48.61 MENU + SHOP READ-ONLY PROBE PREPARED (2026-10-14 SGT)

Priority changed before continuing Photon multiplayer:
- pause Photon/session work temporarily.
- restore/map the original Town/Menu features first.
- user-visible target set from the original MENU screenshot:
  - Notices
  - Friends
  - Items
  - Notification
  - Gift Box
  - Exchange Shop
  - Guild
  - preserve working Status / Missions / Other
- separate Town target: restore the original left-side SHOP quick button.

P4.48.61 strategy:
- READ-ONLY mapping first; no activation yet.
- do NOT reintroduce the crash-prone P4.30 stacked Town runtime-hook design.
- reuse the proven narrow/static restoration philosophy from P4.31-P4.33.
- capture the exact currently installed P4.48.60 ARM64 split from BlueStacks 5595 during Prepare because the exact P4.48.60 boot hash/source delta was not previously archived.
- require exact build555/P4.33 native lineage:
  - libcocos2dcpp SHA256 2c4a79131dc1846353c67a4cfa568e1870a11e373499f5c97c52bb9df3b17958
  - exact BASE SHA256 edb50c502fb016ef37bcf02a6d949c8db1f3e9a783ecc514acf699b6c66116ad
  - signer SHA256 1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953

Probe coverage:
- original release gate at 0xdeffb4 for MenuPopupUI callers in RVA range 0x1239000..0x123c500.
- known Exchange Shop correlation:
  - featureId 15
  - return RVA 0x12397e0.
- known Mission correlations retained only as control evidence:
  - featureId 1 / return 0x1239858
  - featureId 1 / return 0x1239944.
- node lookup at 0xfb0a40.
- visibility observer at 0x17aeab0.
- touch-state observer at 0x16af368.
- original Town node returns tracked, including:
  - announce_base 0xfd36a8
  - mission_base 0xfd3724
  - diamond_shop_base 0xfd383c
  - banner_base_quest_selection 0xfd3960
  - banner_base_town 0xfd39b0.

Safety:
- P4.48.61 never replaces retval/registers/arguments.
- no Memory.patchCode / memory write.
- no BASE/libcocos/backend/save/wallet/ownership/quest/story/Scout/MULTI/room mutation.
- installer is one-shot, 5595-only, no uninstall/Clear Data/force-stop/blind retry.
- backup emulator 5555 must never be touched.

Repository files:
- client/p44861_menu_shop_probe.js
- tools/build_p44861_menu_shop_probe.py
- tools/m8/Prepare-SAOMD-P4.48.61-Menu-Shop-Probe.ps1
- tools/m8/Review-SAOMD-P4.48.61-Menu-Shop-Probe.ps1
- tools/m8/Install-SAOMD-P4.48.61-Menu-Shop-Probe.ps1
- tools/m8/Collect-SAOMD-P4.48.61-Menu-Shop-Probe.ps1
- tests/test_p44861_menu_shop_probe.py
- docs/P44861_MENU_SHOP_PROBE.md

Current status:
- source/build scripts are committed.
- local release ZIP has passed Python scope tests, Node syntax check, Python compile and ZIP integrity.
- P4.48.61 is PREPARED, NOT device-verified yet.
- exact installed P4.48.60 ARM64 + boot hashes will be learned from the user's Prepare output and must then become the pinned lineage for the next activation milestone.

Device proof requested:
1. run Prepare.
2. run Review.
3. only after both PASS, completely close SAOMD and perform one authorized Apply.
4. launch Town.
5. open MENU, leave 5-10 seconds, close, open once more.
6. do not tap grey controls yet.
7. collect/upload P4.48.61 log.
8. use that evidence to build the next narrow activation patch for Town Shop + individual Menu entries.

---

## CURRENT CHECKPOINT — P4.48.60 MULTIPLAYER FRONT-END RESTORED / PHOTON SESSION BLOCKER (2026-10-14 SGT)

Current device/runtime milestone:
- current milestone label is P4.48.60.
- original Town MULTI is now tappable and opens the original multiplayer Quest Board.
- original Quest Board destination is scene 27 / page 0.
- original Form Co-op Party flow reaches event selection, then quest/difficulty selection.
- selecting a multiplayer quest reaches Now Connecting.
- current blocker is before confirmed room creation.

Verified native/runtime findings:
- MULTI neighboring footer pair:
  - padlock getter return 0x1174534
  - padlock setter return 0x1174560
  - button getter return 0x1174614
  - button setter return 0x1174660
- original MULTI scene request tag is 20.
- original gate at 0xe80e30 denied tag 20 until a scoped test override allowed only that MULTI gate.
- successful original transition after that override: scene 27 / page 0.
- Form Co-op Party retains the original event and quest/difficulty selection flow.
- at Now Connecting, runtime reaches Photon getLocalPlayer() then opSetPropertiesOfPlayer(...).
- observed player number at the stalled property call: -1.
- P4.48.58 state observation reported client state 0, disconnectedCause 0, and no observed service/send/dispatch activity.
- no confirmed opCreateRoom / opJoinRoom / opJoinOrCreateRoom follows before the stall.
- the dedicated pre-room API trace did not prove quest/multi/start or another HTTP request as the immediate blocker.

Repository/source boundary:
- branch tip before the P4.48.60 handover update was P4.39 commit 23fcada6058ba0c80b95281eda1e36645a0e4eaf.
- P4.48.53-P4.48.60 artifacts were device-tested outside this branch and are not yet fully archived/reproducible from repository source.
- exact P4.48.60 implementation delta is not yet committed; do not invent it.
- detailed current handover is docs/P44860_MULTIPLAYER_HANDOVER.md.

Backend direction:
- retain the existing production Supabase/saomd-api v28 state for authenticated player/scout/story data.
- do not add a guessed REST room endpoint yet.
- first prove whether the exact Photon Client object used by MULTI was ever constructed/connected, disconnected, or replaced/reset before opSetPropertiesOfPlayer.
- next investigation should correlate Client constructor/connect/disconnect history with the exact Client* used at the SAOMD pre-opSet callsite around 0xca1760.
- only after that evidence should the project choose between restoring a compatible Photon connection lifecycle or implementing a narrowly scoped compatibility bridge.
- do not globally bypass arbitrary Photon state checks.

Milestone bridge:
- P4.48.53: MULTI footer unlock worked; original button became tappable.
- P4.48.54: original scene tag 20 and denied scene gate proved.
- P4.48.55: scoped tag-20 gate override opened original Quest Board.
- P4.48.56: Form Co-op event + quest/difficulty flow confirmed.
- P4.48.57: pre-room API trace did not prove HTTP/room-create as immediate blocker.
- P4.48.58: Photon state 0 / no service-send-dispatch observed at stall.
- P4.48.59: Photon client lifecycle correlation prepared.
- P4.48.60: current device/runtime milestone label; exact delta still needs archival.

NEXT:
1. use docs/P44860_MULTIPLAYER_HANDOVER.md as the current handover.
2. archive exact P4.48.53-P4.48.60 source/build/review/collector artifacts into codex/personal-backend as they are recovered.
3. continue as P4.48.61 only after the exact P4.48.60 lineage/source is pinned.
4. P4.48.61 should focus on Photon Client lifecycle/ownership evidence before any new backend room implementation.

---

## CURRENT CHECKPOINT — P4.36 REGISTERED STORY PROGRESSION READY TO PACKAGE (2026-10-03 SGT)

Stable device baseline:
- P4.35.2 was recovered successfully.
- current installed client is the stable recovered P4.34.1/P4.33 ARM64 lineage with exact P4.26 BASE.
- Town launches normally again.
- do NOT reinstall P4.35/P4.35.1/P4.35.2.

P4.36 server/backend is production-ready:
- production migrations are deployed:
  - 20261002204603 registered_main_story_progression
  - 20261002204613 registered_main_story_progression_guards
  - 20261002213549 story_progression_integrity
- production saomd-api is ACTIVE at version 28.
- registered main-story progression is scoped to original SAO/ALO/GGO worlds 1001/1002/1003.
- event/ranking quests do not count as main-story clears.
- backend stores first clear/read per player and computes:
  - clearedQuestIds
  - unlockedQuestIds
  - lockedQuestIds
  - unlockedStageIds
  - missionUnlocked from cleared Quest 2-1 / quest 1002001.
- battle clears are bound to original build555 quest/difficulty evidence.
- Story read completion is a separate clear_kind and advances the same prerequisite graph.
- idempotent request receipts prevent duplicate network retries from double-applying progress.

P4.36 client is source/build complete:
- `android/java/org/cocos2dx/lib/SaomdStandaloneScoutGateway.java` contains authenticated story sync/clear support.
- generated isolated DEX:
  - `generated/p436/classes2.dex`
  - SHA256 `dbff609b8237101a3a1b4afb92cc54e133464d617f33752d75b4bbf041421eed`
  - provenance source commit `75434de6d72ec7f21bb1558da8f051b173815634`.
- `client/p436_registered_story_bridge.js` bridges original build555 story/quest callbacks to the Java gateway.
- P4.36 does NOT use the failed P4.35 direct LocalStorage Mission-unlock path.
- P4.36 BASE builder changes only `classes2.dex`.
- P4.36 ARM64 builder replaces only the P4.34.1 read-only observer with the P4.36 story bridge while preserving exact P4.33 libcocos.
- wallet/ownership/Scout/roster are out of scope and remain unchanged.

Device-local signed APK generation:
- a final signed APK pair cannot be safely prebuilt in GitHub CI because the source must be the exact currently installed recovered P4.34.1 split set on BlueStacks 5595.
- `Prepare-SAOMD-P4.36-Registered-Story.ps1` pulls that exact installed BASE + ARM64, verifies hashes/signer, builds and signs:
  - `prepared/p436/p436-base.apk`
  - `prepared/p436/p436-arm64.apk`
  - `prepared/p436/P4.36-CANDIDATE.json`
- `Package-SAOMD-P4.36-Test-Bundle.ps1` verifies those candidate hashes and packages the signed APK pair plus guarded install/collector scripts into:
  - `prepared/p436/SAOMD-P4.36-REGISTERED-STORY-TEST-BUNDLE.zip`.
- actual APK binaries are intentionally not committed from CI because CI does not possess the user's exact installed proprietary source splits.

Validation:
- P4.36 registered story workflow has passed repeatedly through API v28/database-integrity guards.
- preparation PASS-output quoting was corrected at `bf2729d3073b49a2176a1123cbaf7df7b0f3be7c`.
- signed test-bundle packager added at `7bd86e461419f4c488f01834c92b340078486dd7c`.
- packager parser/contract validation added at `e1a9108a2178b7522a71d087f6872c947a175a1f`.

Next packaging step (NOT installation):
1. pull `codex/personal-backend`.
2. run `Prepare-SAOMD-P4.36-Registered-Story.ps1`; this only generates/reviews signed APK candidates locally and does not install.
3. optionally run `Package-SAOMD-P4.36-Test-Bundle.ps1` to produce one local ZIP containing the two signed split APKs + manifest/install/collector.
4. do not Apply until the generated manifest/hash output has been reviewed.

## P4.33 GUARD CORRECTION (2026-10-02 SGT)

The first P4.33 Prepare attempts failed safely before any installation due to incorrect guard constants, not due to a changed device state.

Correct exact native constants from pinned build555 libcocos:
- 0x123984C raw bytes: 71 52 ee 97 (word 0x97EE5271).
- 0x1239850 raw bytes: e1 03 00 32.
- 0x1239854 raw bytes: d8 d9 ee 97.
- 0x1239858 raw bytes: f5 03 00 2a.
- 0x123985C raw bytes: 4e a2 e5 97.
- 0x1239860 raw bytes: 01 1f 00 11.
- 0x1239864 raw bytes: e8 a3 03 91.
- Mission callback 0x123AD18 raw bytes: 68 42 40 39.
- Mission callback branch 0x123AD1C raw bytes: 28 03 00 34.

Correct P4.33 resulting libcocos SHA256 after exact P4.31 + P4.32 + one 4-byte instruction-field replacement at 0x1239858:
2c4a79131dc1846353c67a4cfa568e1870a11e373499f5c97c52bb9df3b17958

No device/backend/wallet/ownership/save changes occurred during either failed Prepare attempt.

## P4.33 MISSION CLICK — STATIC ROUTE PREPARED (2026-10-02 SGT)

Static build555 analysis:
- original Mission feature gate call remains at 0x1239854 (featureId=1).
- its boolean result is captured by 0x1239858:
  - original 0x2A0003F5 = mov w21,w0
- that captured value is reduced at 0x1239888 and stored into the Mission callback closure at 0x12398B4.
- original Mission callback operator is at 0x123ACD8.
- callback reads the captured boolean at 0x123AD18 and branches at 0x123AD1C.
- therefore the smallest click-route test is to preserve the original gate call and patch only the captured result:
  - 0x1239858: mov w21,w0 -> mov w21,#1
  - raw f5 03 00 2a -> f5 03 00 32.
- separate follow-up gate at 0x1239940 remains untouched.

P4.33 exact libcocos expectations:
- source P4.32 SHA256 611130e6238ee493207cded4db21687d7229f7c6ca6bd1bb313c0a30fbbf01f3
- patched P4.33 SHA256 2c4a79131dc1846353c67a4cfa568e1870a11e373499f5c97c52bb9df3b17958

Preserved:
- P4.31 Mission visibility.
- P4.32 Announce hidden.
- P4.20 boot agent.
- original Mission feature-gate call and callback code.
- Shop/Town promo/Scout/backend/wallet/ownership/save unchanged.

Files:
- tools/build_p433_mission_click_static.py
- tools/m8/Prepare-SAOMD-P4.33-Mission-Click.ps1
- tools/m8/Install-SAOMD-P4.33-Mission-Click.ps1
- tests/test_p433_mission_click_static.py
- .github/workflows/p433-mission-click-static.yml

P4.33 validation workflow passed (Python tests + PowerShell parser).
Do not Apply until ReviewOnly passes on the exact installed P4.32 device state.

## P4.32 ANNOUNCE HIDE — DEVICE VERIFIED (2026-10-02 SGT)

Device screenshot confirms:
- Mission button is visible in Town.
- Announce button is hidden.
- Shop remains hidden.
- Town remains stable after launch.
- P4.31 Mission visibility is preserved.
- P4.32 changed only the Announce visibility argument; Scout/promo/Mission click routing were not modified.

Milestone result: PASS.

Next one-by-one milestone:
- Mission click/open behavior only.
- Do not combine with Shop visibility, Shop routing, Town promo, or Announce relocation.
- Prefer exact original static/data-path restoration over runtime Frida Town hooks.

## P4.32 ANNOUNCE-HIDE STATIC PATCH — PREPARED (2026-10-02 SGT)

Input evidence:
- exact installed P4.31 read-only inspector around the original Announce visibility call:
  - 0xFD5108: 48 03 40 f9
  - 0xFD510C: 08 b1 40 f9
  - 0xFD5110: e1 03 00 32 = 0x320003E1 = mov w1,#1
  - 0xFD5114: f8 03 00 32
  - 0xFD5118: e0 03 1a aa
  - 0xFD511C: 00 01 3f d6 = blr x8
- this proves the original Announce setVisible call receives true in w1.

P4.32 patch:
- source must be exact P4.31 libcocos SHA256:
  32b6fd3f2251ff89b550bf33fea797a224a2200a5809e7f27f7b3ae7ca52a47f
- exact 4-byte change only at RVA/file offset 0xFD5110:
  e1 03 00 32 (mov w1,#1)
  ->
  e1 03 1f 2a (mov w1,wzr / false)
- the original call at 0xFD511C remains untouched.
- P4.31 Mission visibility NOP at 0xFD5380 must remain 1f 20 03 d5.
- exact P4.20 boot agent must remain unchanged.

Scope:
- Announce hide ONLY.
- Mission remains visible.
- Mission click routing unchanged and still must not be tested yet.
- Shop unchanged/hidden.
- Town promo unchanged.
- Scout unchanged.
- P4.26 BASE/content sync, backend, wallet, ownership and save unchanged.

Files:
- tools/build_p432_announce_hide_static.py
- tools/m8/Prepare-SAOMD-P4.32-Announce-Hide.ps1
- tools/m8/Install-SAOMD-P4.32-Announce-Hide.ps1
- tests/test_p432_announce_hide_static.py
- .github/workflows/p432-announce-static.yml

Device proof after guarded install:
1. fresh Town launch.
2. wait at least 30 seconds.
3. Mission must remain visible.
4. Announce must be hidden.
5. Shop remains hidden.
6. do NOT tap Mission yet.
7. no SIGSEGV/crash.
8. verify Scout is still healthy separately only if needed; P4.32 does not alter Scout.

## P4.31 MISSION VISIBILITY — DEVICE VERIFIED (2026-10-02 SGT)

Device result:
- P4.31 static Mission visibility patch installed successfully from exact stable P4.20 ARM64 + P4.26 BASE.
- user screenshot confirms the original Mission control is now visible in Town.
- Mission is currently partially/fully covered by the old offline Announce control because Announce was intentionally left unchanged in P4.31.
- Shop remains unchanged/hidden.
- Mission click routing remains unchanged and was not tested in this milestone.
- uploaded collector SAOMD-P4.31-MISSION-VISIBILITY-20261002-215344.log shows Town readiness/content sync continuing normally:
  - P4.26 sync started.
  - all five cached assets current.
  - revision5 sync complete.
- no P4.29/P4.30 runtime Town hook stack was reintroduced.
- the Growthbeat-thread fatal exception still appears as the known background exception, but the process continues into Town readiness/content sync afterward.

Next one-by-one milestone:
- P4.32 = hide offline Announce ONLY.
- do not change Mission visibility/click routing, Shop or Town promo.
- first use tools/m8/Inspect-SAOMD-P4.32-Announce-Bytes.ps1 to read exact installed P4.31 libcocos bytes around the original Announce setVisible(true) call at return RVA 0xFD5120.
- only after exact bytes are confirmed should a static single-instruction Announce hide patch be built.

## P4.31 MISSION-FIRST STATIC RESTORATION — PREPARED (2026-10-02 SGT)

Strategy reset after successful recovery to stable P4.20 ARM64:
- restore Town capabilities ONE AT A TIME from the exact stable baseline.
- do not stack runtime Frida Town hooks.
- first capability: Mission VISIBILITY ONLY.
- do not alter Shop, Announce, Town promo, Mission click routing, wallet, ownership or save in this milestone.

Exact native finding from original build555 libcocos2dcpp:
- Mission node is already created.
- control flow:
  - feature check returns into RVA 0xFD5374.
  - result is tested at RVA 0xFD5380:
    0x36000789 = tbz w9,#0,0xFD5470.
  - false branch leads to mov w1,wzr then original setVisible(false).
  - fall-through leads to orr w1,wzr,#1 then original setVisible(true).
- P4.31 replaces ONLY the 4-byte TBZ instruction at file/RVA 0xFD5380 with:
  0xD503201F = NOP.
- original libcocos SHA256:
  71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952.
- exact patched libcocos SHA256:
  32b6fd3f2251ff89b550bf33fea797a224a2200a5809e7f27f7b3ae7ca52a47f.
- exact P4.20 boot agent remains:
  f3117b3a4fc4708dbeb43fca2572b72d3f53111d0bbe01936b618b471a157a69.

P4.31 files:
- tools/build_p431_mission_visibility_static.py
- tools/m8/Prepare-SAOMD-P4.31-Mission-Visibility.ps1
- tools/m8/Install-SAOMD-P4.31-Mission-Visibility.ps1
- tools/m8/Collect-SAOMD-P4.31-Mission-Visibility.ps1
- tests/test_p431_mission_visibility_static.py
- .github/workflows/p431-mission-static.yml

First device proof:
1. launch from fresh process.
2. wait in Town at least 30 seconds.
3. Mission should be visible.
4. Shop should remain hidden/unchanged.
5. Announce should remain visible.
6. do NOT tap Mission yet.
7. no crash/SIGSEGV.
Only after this passes should Mission click routing be studied/restored as a separate milestone.

## P4.30 RECOVERY — EXACT P4.20 ARM64 STABLE AGAIN (2026-10-02 SGT)

Device recovery result:
- user completed the guarded inherited ARM64 recovery from the crashing P4.29/P4.30/P4.30.1/P4.30.2 Town experiment stack.
- exact proven P4.20 boot agent restored:
  f3117b3a4fc4708dbeb43fca2572b72d3f53111d0bbe01936b618b471a157a69
- exact P4.26 BASE remains installed and unchanged.
- app launches normally and reaches Town without crash.
- user visually confirmed stable Town screen after recovery.
- expected baseline UI after recovery:
  - offline Announce remains visible.
  - Mission/Shop remain unavailable/hidden.
  - no P4.29/P4.30/P4.30.1/P4.30.2 Town runtime hooks remain.
- Supabase/backend, Scout, 11x draw support, ownership/roster, wallet state, P4.26 content sync, cached artwork, and the 1109-image private source library are preserved.

Safety conclusion:
- treat exact P4.20 ARM64 + P4.26 BASE as the current known-good device baseline.
- do NOT stack additional Town-runtime Frida hooks onto the old failed chain.
- future Mission/Shop/Town-promo restoration should use a fresh architecture from this stable baseline, with one capability isolated at a time and no persistent diagnostic hook left active underneath it.

## P4.30.2 DEVICE RESULT — REPEATED CRASH; RECOVERY TO P4.20 PREPARED (2026-10-02 SGT)

P4.30.2 device result:
- capture: SAOMD-P4.30.2-TOWN-VISIBILITY-20261002-212801.log.
- P4.29, P4.30.1 and P4.30.2 startup markers appear, then GLThread hits SIGSEGV/SEGV_MAPERR at 0xdead0000 within ~0.5 seconds.
- Android restarts the process and the same crash loop repeats multiple times.
- no P4.30.2 town-shop-visible / town-announce-hidden / town-mission-visible marker appears before the crash.
- therefore do not continue stacking Town hooks on this runtime.

Recovery decision:
- return ARM64 runtime to exact proven P4.20 boot agent while preserving exact P4.26 BASE.
- recovery builder validates the currently installed Town-experiment chain contains P4.29/P4.30/P4.30.1/P4.30.2 and that its prefix SHA256 is exact P4.20:
  f3117b3a4fc4708dbeb43fca2572b72d3f53111d0bbe01936b618b471a157a69.
- recovery removes all appended Town experiment JS and changes only lib/arm64-v8a/libsaomd_boot.js.so.
- original libcocos2dcpp/Gadget/config/AndroidManifest remain byte-identical.
- P4.26 BASE, Supabase, wallet, ownership/roster, Scout content sync and cached artwork remain untouched.
- files:
  - tools/build_p430_recovery_to_p420_arm64.py
  - tools/m8/Prepare-SAOMD-P4.30-Recovery.ps1
  - tools/m8/Install-SAOMD-P4.30-Recovery.ps1

Next:
1. do not launch the crashing app again.
2. git pull.
3. run Prepare-SAOMD-P4.30-Recovery.ps1.
4. run Install-SAOMD-P4.30-Recovery.ps1 -ReviewOnly and return PASS output.
5. only after review, perform one inherited ARM64 recovery install.

## P4.30.2 PREPARE FALSE-POSITIVE FIX (2026-10-02 SGT)

- First P4.30.2 preparation failed before candidate creation because tools/build_p4302_town_visibility_arm64.py's static FORBID list rejected the literal word "restriction" appearing only in a source comment ("No release-gate hook, restriction hook...").
- This was a build-time safety-checker false positive, not an APK/runtime failure and not a device/backend mutation.
- Fix commit 33f1260db95c9172c62a788eb4cf4301f3c00b92 removes the bare prose token "restriction" from the substring blocker while continuing to forbid the actual unsafe runtime surfaces: releaseGate, bannerInitWidget, bannerMasterLookup, flatStringCopy, stringAssign, cachedPreview, refreshPreview, JNI_GetCreatedJavaVMs, draw endpoint, Interceptor.replace, and Memory.patchCode.
- Current branch verification: zero forbidden-surface hits in client/p4302_town_visibility_only.js; all required visibility-only markers are present.
- Safe next step: git pull, rerun Prepare-SAOMD-P4.30.2-Town-Visibility.ps1, then ReviewOnly. No cleanup/install rollback is required from the failed preparation because it failed in the temporary build stage before any candidate manifest/install step.

## P4.30 DEVICE RESULT — DID NOT ARM; P4.30.1 HOTFIX PREPARED (2026-10-02 SGT)

P4.30 device result:
- user screenshot remained visually unchanged: offline Announce still visible; Mission/Shop not restored.
- collector: SAOMD-P4.30-TOWN-RESTORE-20261002-203329.log.
- root cause is explicit and occurs before any restoration hook is installed:
  - P4.29 read-only probe armed first.
  - P4.30 logged town-restore-arm-failed with reason "P4.30 code pin mismatch at 0xdeffb4".
- 0xDEFFB4 is the same releaseGate function entry already intercepted by P4.29. P4.30 then compared the live, interceptor-patched function entry against the original build555 machine word and correctly failed closed.
- therefore P4.30 made ZERO Town visibility changes; subsequent P4.29 observations still show:
  - diamond_shop_base hidden
  - mission_base hidden
  - announce_base visible
  - banner_base_town visible container
  - Shop feature15 false
  - Mission feature1 false
- P4.26 content side is healthy in the same capture:
  - 20021_scout_banner.png current
  - 20091_scout_banner.png current
  - revision5 complete, downloaded0, skipped5.

P4.30.1 fix:
- do NOT change Supabase/content again.
- client/p4301_town_restore_hotfix.js:
  - explicitly calls SAOMDP429TownProbe.dispose() before arming.
  - uses a fresh SAOMDP4301TownRestore instance because original P4.30 object is permanently failed for that process.
  - removes the direct [0xDEFFB4 original-word] entry pin.
  - retains exact immutable caller pins around the Mission/Shop release-gate callsites.
  - retains exact original Mission/Shop/Announce/BannerWidget restoration behavior.
- builder validates exact installed P4.30 chain and appends only P4.30.1.
- no libcocos/Gadget/manifest changes; no overlay UI; no wallet/save/ownership mutation.
- files:
  - client/p4301_town_restore_hotfix.js
  - tools/build_p4301_town_hotfix_arm64.py
  - tests/test_p4301_town_hotfix_builder.py
  - tools/m8/Prepare-SAOMD-P4.30.1-Town-Hotfix.ps1
  - tools/m8/Install-SAOMD-P4.30.1-Town-Hotfix.ps1
  - tools/m8/Collect-SAOMD-P4.30.1-Town-Hotfix.ps1

Next:
1. git pull.
2. Prepare-SAOMD-P4.30.1-Town-Hotfix.ps1.
3. Install... -ReviewOnly and return PASS output.
4. one authorized inherited ARM64 install only after review.
5. collector + screenshot; first required runtime marker is SAOMD_TOWN_P4301 town-restore-armed, with NO town-hotfix-bootstrap-failed / town-restore-arm-failed.

## P4.29 PROBE RESULT + P4.30 ORIGINAL TOWN RESTORE CANDIDATE (2026-10-02 SGT)

P4.29 device trace:
- capture: SAOMD-P4.29-TOWN-PROBE-20261002-200155.log.
- read-only probe armed successfully on exact build555.
- original BannerWidget initialized successfully.
- original nodes were resolved:
  - announce_base
  - mission_base
  - diamond_shop_base
  - banner_base_quest_selection
  - banner_base_town
- observed original visibility:
  - diamond_shop_base -> false at return RVA 0xFD389C.
  - banner_base_quest_selection -> false.
  - banner_base_town initially false then true; Town promo slot itself is still present.
  - announce_base -> true at return RVA 0xFD5120.
  - mission_base -> false at return RVA 0xFD547C.
- original menu feature gates:
  - Shop featureId15 at return 0x12397E0 -> false.
  - Mission featureId1 at return 0x1239858 -> false.
  - Mission follow-up featureId1 at return 0x1239944 -> false.
- conclusion: offline build did not delete original Mission/Shop/Town promo widgets. It selectively hides Mission/Shop and leaves Announce visible. The Town promo container exists but is starved of live vector content.

Additional exact native analysis:
- Town Mission gate call: featureId1, return 0xFD5374.
- exact original setVisible implementation used by these nodes: RVA 0x17AEAB0.
- Diamond Shop is initially hidden by exact setVisible caller 0xFD389C.
- BannerWidget Town branch already makes banner_base_town visible; do not force it globally.
- BannerWidget::initWidget vector consumer: RVA 0xFD4D74; Town position=1.
- page population uses runtime Banner* ID then static Banner master lookup at RVA 0xC319B0.
- exact Banner.image string-copy return sites used for scoped external-path routing:
  0xFD6D2C, 0xFD7068, 0xFD716C.
- do not route 0xFD6ED0: it belongs to f005, not image.

P4.30 backend:
- town_promo_catalog now stores exact recovered original master_banner_id for all 536 source-target mappings.
- migration town_promo_master_banner_ids applied and tracked in repo.
- saomd-api production v24:
  - /v1/town/hub includes master_banner_id.
  - /v1/scout/catalog scheduled entries include townPromo {masterBannerId,sourceTargetId,imageFile,cachePath,manifestRevision,actionKind}.
- current active ready examples:
  - source target 20023 -> original Banner master ID10 -> banner-preview/20021_scout_banner.png rev4.
  - source target 20091 -> original Banner master ID220091 -> banner-preview/20091_scout_banner.png rev5.
- this reuses the already proven authenticated cached Scout catalog and P4.26 content downloader; no new BASE/DEX update is required.

P4.30 native candidate architecture:
- client/p430_town_restore.js.
- exact-callsite only; NO global release-gate override:
  - Town Mission feature1 return 0xFD5374.
  - menu Mission feature1 returns 0x1239858 and 0x1239944.
  - menu Shop feature15 return 0x12397E0.
- exact original setVisible callers only:
  - 0xFD389C: restore Diamond Shop visible.
  - 0xFD5120: hide temporary offline Town Announce.
  - 0xFD547C: restore Mission visible.
- original banner_base_town visibility path is left untouched.
- if original Town promo vector is empty, inject only validated current backend promo master IDs into the ORIGINAL BannerWidget vector.
- only exact Banner.image copies for those injected master IDs are rerouted to verified P4.26 external cache paths.
- no overlay UI, no arbitrary remote executable content, no Scout draw, no wallet/save/ownership mutation.
- do not tap Town promo during first proof; render/navigation behavior should be proved before click behavior.

P4.30 files:
- client/p430_town_restore.js
- tools/build_p430_town_restore_arm64.py
- tests/test_p430_town_restore_builder.py
- tools/m8/Prepare-SAOMD-P4.30-Town-Restore.ps1
- tools/m8/Install-SAOMD-P4.30-Town-Restore.ps1
- tools/m8/Collect-SAOMD-P4.30-Town-Restore.ps1
- migration: supabase/migrations/20261002122200_town_promo_master_banner_ids.sql
- R5 M7 isolated loader CI run 37006524603: SUCCESS for P4.30 source/builder tests and node syntax check.

First P4.30 device proof should verify:
1. Mission visible.
2. Shop visible.
3. offline Announce no longer occupies Town slot.
4. original Town promo banner renders from active scheduled backend promo(s).
5. optionally open Mission once and Shop once without claiming/buying; content inside those scenes is NOT yet assumed restored.
6. no Scout draw during this proof.

## P4.29 TOWN NATIVE TRACE PACKAGE READY — READ-ONLY (2026-10-02 SGT)

Source/art backend completion:
- user completed the expanded source seed successfully.
- production verification: content_source_catalog=1109, content_source_assets=1109, remaining=0.
- exact composition: 546 scout_top + 563 original 680x320 announcement/Town promo PNGs.
- scheduled 20023 Town promo is READY at banner-preview/20021_scout_banner.png, manifest revision4 (this is the original banner.bin mapping for source target 20023).
- scheduled 20091 Town promo is READY at banner-preview/20091_scout_banner.png, manifest revision5.
- 20033 proof schedule expired/inactive after the earlier 11x test.

Exact current ARM64 supplied by user and statically inspected:
- uploaded/installed ARM64 APK SHA256 c0b72d4102cbe94f50932e6af3a3a08f4bf1e4888801aa4566662baeb6f51fca.
- embedded P4.20 boot agent SHA256 f3117b3a4fc4708dbeb43fca2572b72d3f53111d0bbe01936b618b471a157a69.
- unchanged original libcocos2dcpp SHA256 71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952.
- original BannerWidget retains node names:
  announce_base, mission_base, diamond_shop_base,
  banner_base_quest_selection, banner_base_town.
- BannerWidget init RVA 0xFD355C resolves those exact original nodes.
- original MenuPopupUI related release gate at 0xDEFFB4:
  - Exchange Shop call: featureId15, return RVA 0x12397E0.
  - Mission visibility call: featureId1, return RVA 0x1239858.
  - Mission follow-up call: featureId1, return RVA 0x1239944.
- These MenuPopupUI checks are useful correlated evidence, but are not by themselves assumed to be the same widgets as the Town-side quick controls.

P4.29 read-only probe:
- client/p429_town_probe.js
- exact machine-word guards cover the release gate/callsites, BannerWidget init and original node lookup.
- probe observes only exact Mission/Shop gate results, BannerWidget init, exact original node resolution and subsequent native visibility calls for the captured original nodes.
- no retval replacement, register writes, game-memory writes, save/backend/wallet/ownership changes or Scout draw calls.
- tools/build_p429_town_probe_arm64.py appends the probe to the exact proven P4.20 raw boot script and preserves libcocos/Gadget/config/manifest bytes.
- tools/m8/Prepare-SAOMD-P4.29-Town-Probe.ps1: verifies actual installed P4.26 BASE + exact P4.20 ARM64, builds/signs one ARM64 candidate, no install.
- tools/m8/Install-SAOMD-P4.29-Town-Probe.ps1: ReviewOnly or one explicitly authorized inherited ARM64 session; no uninstall/Clear Data/retry.
- tools/m8/Collect-SAOMD-P4.29-Town-Probe.ps1: fresh-process logcat capture; Town -> open MENU once -> Town; no Scout draw.
- R5 M7 isolated loader CI run 37002998723: SUCCESS, including Python P4.29 builder/read-only tests and node --check of probe source.

NEXT:
1. user git pull.
2. run Prepare-SAOMD-P4.29-Town-Probe.ps1.
3. run installer -ReviewOnly and send output.
4. only after ReviewOnly PASS, run -Apply once with exact typed authorization.
5. run collector and upload SAOMD-P4.29-TOWN-PROBE-*.log.
6. use device evidence to implement the actual original Mission/Shop/Town-promo restoration, scoped to exact original nodes/data paths; do not force a global feature gate.

## P4.29 TOWN HUB BACKEND + PROMO ASSET PIPELINE — IN PROGRESS (2026-10-02 SGT)

User target:
- restore original-style Town MISSION and SHOP controls;
- restore the small rotating/current Town promo banner;
- keep the offline Announce notice separate and move it to its own announcement area in a later milestone rather than reusing the Town promo slot.

Recovered original data:
- build555 town_object_button.bin exposes original Town destinations including Quest, Co-op Quest, Scout, Base, Training Grounds, Diamond Shop, Blacksmith and Weapon Shop.
- banner.bin contains original Town/promo artwork routing for character Scout, weapon, event and announcement entries.
- scout_top is the large Scout-page artwork; scout_banner is the 680x320 Town/promo artwork class.
- extracted_art_index.json contains 563 unique announcement/promo PNGs / 43,277,567 bytes with zero filename/hash conflicts.
- recovered_banners.json provides 536 unique character source_target_id -> original promo image mappings with zero target conflicts.

Production backend now:
- migration 20261002111123 town_hub_promo_catalog applied.
- content_source_catalog expanded from 546 to 1109 allowlisted PNGs:
  - 546 scout_top
  - 563 announcement/Town promo
- town_promo_catalog contains 536 recovered character promo mappings.
- town_hub_config singleton revision1:
  - mission_visible=true
  - shop_visible=true
  - announcement_placement=separate-pending
- scheduled Town promo promotion is fail-closed: only exact source assets already present in content_source_assets are promoted to banner-preview/<promo>.png.
- GET /v1/town/hub added and saomd-api deployed as production version23.
- API response is backend-driven: MISSION/SHOP visibility + current ready promo list + exact cache path/source target.
- P4.26 can reuse its existing downloader because Town promo files are promoted into the already allowlisted banner-preview directory; no second downloader/folder is required.

Current asset boundary:
- source catalog=1109, source bytes currently seeded=546, so 563 promo PNGs still need one-time private source seeding.
- current scheduled 20023 and 20091 promo statuses are missing-source until that seed completes.
- tools/Seed-SAOMD-Scout-SourceLibrary.ps1 commit 05eb92e6d05abfdba33269eeeed0d9f9e6341745 now accepts both scout_top and announcement kinds and requires exact counts 546+563=1109.

Native boundary:
- Mission/Shop/Town promo native UI is NOT yet hooked.
- existing R5 native scene model explicitly has nativeTownScreenHooked=false.
- repository contains no original ARM64 APK/ELF artifact for static Town callback disassembly.
- next client work after promo seed is a read-only Town callback trace (or static trace if exact installed ARM64 is supplied), then one reviewed capability update that restores original controls/slot rather than drawing fake overlay UI.

## P4.28 11X SCHEDULED SCOUT — DEVICE VERIFIED (2026-10-02 SGT)

Device proof on Refreshing Wind Bonds (20033):
- global registered_live_draw_enabled was switched ON.
- target player rollout was already enabled with max_count=11.
- scheduled 20033 normal Scout quoted 1x=25 and 11x=250.
- one 11x draw was performed exactly once from the live game UI.
- backend draw id: dbc29e87-742a-476b-9d16-31a45efb0740.
- backend recorded:
  - banner_id=personal-client555 (native/backend alias)
  - pull_count=11
  - cost=250
  - scheduled_source_banner_id=historical-refreshing-wind-20033-v1
  - scheduled_source_target_id=20033
  - wallet balance 895 -> 645.
- results: 11 total, 9 new + 2 duplicates.
- inventory unique-character count after draw: 30.
- duplicate rewards: item 2003 amount=2 total from this proof state.
- client visually showed all 11 Scout results and then the updated 30-character roster.
- no crash and no duplicate submission occurred.
- post-result UI displayed the fallback/default 11x price 275 on the "Scout again" control, but the completed scheduled 20033 transaction was correctly bound and charged at 250. Treat this as a post-result presentation/quote-refresh issue, not a backend draw-cost failure.

Conclusion:
- scheduled live 11x routing, atomic wallet charge, 11-result generation, duplicate handling, ownership hydration/persistence and roster expansion are DEVICE-VERIFIED.
- 11x can remain enabled for registered live Scout testing.
- before broader feature work, optional polish is to make the post-result "Scout again" control retain/refresh the selected scheduled banner quote instead of showing fallback 275.

## P4.27 END-TO-END SCHEDULED ART AUTO-DOWNLOAD — DEVICE VERIFIED (2026-10-02 SGT)

Device proof with non-pilot historical banner 20033:
- candidate: historical-refreshing-wind-20033-v1 / Refreshing Wind Bonds.
- before proof, 20033 had no schedule and no promoted manifest asset.
- production source library already contained 20033_scout_top.png from the completed 546-image bulk seed.
- temporary schedule activation automatically promoted:
  - path: banner-preview/20033_scout_top.png
  - size: 333672 bytes
  - SHA256: edcaae9b6b95216c89e5d2972f23df88479dfdf5e4f78732e5dd76ce3df3c91c
  - manifest revision: 3
- P4.26 client then downloaded the image automatically on fresh process/Town readiness.
- device-side SHA256 matched the backend source exactly:
  edcaae9b6b95216c89e5d2972f23df88479dfdf5e4f78732e5dd76ce3df3c91c
- user visually confirmed the correct Refreshing Wind banner artwork renders in the live Scout UI.
- no APK rebuild or manual image copy was required.
- no Scout draw was required for this proof.

Conclusion:
- full chain is DEVICE-VERIFIED:
  Supabase schedule -> source library lookup -> automatic content_assets promotion -> manifest revision -> P4.26 client download -> correct in-game banner rendering.
- future recovered banners can now be scheduled from backend/Supabase and receive their artwork automatically, provided the client performs its normal P4.26 content check.
- temporary 20033 proof schedule was reverted after verification; starts_at/ends_at are null again and schedule status is inactive.
- locally downloaded/cached 20033 artwork may remain on device, which is harmless and will be reused if scheduled again.

## P4.27 BULK SOURCE LIBRARY SEED — DEVICE/PRODUCTION COMPLETE (2026-10-02 SGT)

Verified from reports/Scout-Art-BulkSeed-20261002-162418.json and live Supabase:
- server_indexed=546.
- missing_before=544.
- uploaded=544.
- uploaded_bytes=130842981.
- remaining_after=0.
- finished=true; error=null.
- private source library now contains all 546 indexed Scout PNGs.
- total source-library bytes=131362831.
- import job a0a6598f-7d05-408b-a473-ef2e42b18b29 is disabled and finished_at=2026-10-02T08:29:13.758637Z.
- production import token is no longer active.
- no public seed route was opened.
- next proof: schedule/promote one non-P4.25-pilot banner and verify P4.26 downloads its image automatically on a fresh process/Town readiness, without drawing.

## P4.27 BULK SOURCE LIBRARY SEED — READY FOR LOCAL ARCHIVES (2026-10-02 SGT)

Prepared production bulk-seed path:
- extracted_art_index.json contains exactly 546 unique scout_top PNGs / 131,362,831 bytes.
- archive split:
  - 01-Extracted2-001-ownards-.zip: 259 PNGs.
  - 02-Extracted3-051-ownards-.zip: 287 PNGs.
- zero duplicate filename/hash conflicts in the 546-image index.
- migration 20261002015204_scout_art_bulk_import_catalog is applied and tracked.
- saomd.content_source_catalog contains all 546 exact filename/SHA-256/size/archive/entry allowlist rows.
- saomd-content-import Edge Function v2 is ACTIVE:
  - custom expiring bearer import job, no public seed route.
  - GET /missing exposes only allowlisted missing source metadata to an authorized import job.
  - PUT /asset accepts only exact indexed filename, Content-Length, PNG signature and SHA-256.
  - uploads seed saomd.content_source_assets; existing scheduled-art trigger handles promotion.
  - POST /finish refuses to close while any indexed source remains missing.
  - successful finish disables the import job token.
- tools/Seed-SAOMD-Scout-SourceLibrary.ps1 is committed:
  - accepts the two local archive paths or auto-searches common Downloads/Desktop locations.
  - cross-checks server allowlist against local catalog/extracted_art_index.json.
  - reads the exact indexed ZIP entry, verifies size/SHA/PNG before each upload.
  - resumable: server lists only missing files; an interrupted run can resume safely with the same unexpired token.
  - does NOT publish all 546 images to P4.26; it only fills the private source library.
- live production status before local bulk run:
  - indexed=546
  - seeded=2 (P4.25 pilot 20023 and 20091)
  - remaining=544
- tracked commits:
  - bd54bee39706db246f85e94b3d1cca061d6b42d9 — catalog/import-job migration with 546 allowlist rows.
  - eda1dc09e7ef2aacd676dd1022d10cf3e87e2c43 / c4090d8e1a4cb74e2d0238641bc728306ff2ca9e — import Edge Function source.
  - 9ed401a3840e49d520ed313f39331fc1e8481511 — resumable Windows bulk seeder.
  - 8c534d0c092ad12fe4ffae01a7d71a13d37c2e47 — Windows PowerShell parser workflow.
- the temporary import credential is intentionally NOT committed or written into PROJECT_STATE.

Next:
1. git pull codex/personal-backend.
2. run tools/Seed-SAOMD-Scout-SourceLibrary.ps1 with the temporary token and the two archives Extracted2(001 ownards).zip / Extracted3(051 ownards).zip.
3. return the generated reports/Scout-Art-BulkSeed-*.json or terminal PASS output.
4. verify source library = 546 and import job disabled.
5. then test one newly scheduled banner whose art was not one of the P4.25 pilot files; P4.26 should download it automatically on fresh process/Town readiness.

## P4.27 BACKEND — SCHEDULED SCOUT ART AUTO-PROMOTION (2026-10-02 SGT)

Implemented after P4.26 device proof:
- production migration 20261002014322 scheduled_scout_art_promotion.
- new private source library saomd.content_source_assets stores verified original PNG bytes independently of the client manifest.
- scheduling/updating an eligible normal Scout banner automatically promotes its historical_art_file to saomd.content_assets as banner-preview/<file> when the exact source PNG exists.
- content manifest revision advances only when the promoted bytes/hash/size actually change or a new file is added.
- if the source PNG is missing, status becomes missing-source and no broken manifest entry is produced.
- saomd-api v22 gates /v1/scout/catalog scheduled entries on a ready promoted content asset, so a banner cannot enter the in-game menu with missing artwork.
- adding the source PNG later automatically re-runs promotion for already-scheduled banners; no second schedule edit is required.
- existing P4.25 sources 20023_scout_top.png and 20091_scout_top_s.png were backfilled into the source library and remain manifest revision 1.
- expired 20057 schedule is tracked inactive.
- rollback-only integration proof passed: ready source promoted, missing source blocked, transaction rolled back with no test rows retained.
- GitHub commits:
  - 6d07ffcbebe2c9c230f15dc68dd5f34f645bb4f4 — Scout menu ready-art gate.
  - 7b3b10970d4c6df287c8444af85dca8a95ec5b63 — tracked production migration.
- current content manifest backing rows remain exactly 2 assets / 519850 bytes at revision 1.

Important remaining source-library boundary:
- scheduling is now automatic, but only artwork whose actual original PNG bytes already exist in saomd.content_source_assets can be promoted/downloaded.
- currently the source library contains the two P4.25 pilot PNGs (20023 and 20091).
- catalog/extracted_art_index.json records archive/entry/hash/size metadata for many more recovered Scout PNGs, but those archive bytes still need a one-time bulk seed into content_source_assets before arbitrary future schedules can auto-publish them.
- do not reopen a public /seed route; bulk source ingestion must remain admin/offline-only.

## P4.26 SOURCE/INSTALL CANDIDATE — AUTOMATIC HASH-VERIFIED SCOUT CONTENT SYNC (2026-10-02 SGT)

P4.20/P4.21/P4.25 device/backend proof:
- P4.20 delivers all three active Scout menu entries in the original in-game menu.
- scheduled artwork rendered immediately once exact original files existed under app external files/banner-preview.
- P4.25 now hosts the two exact original pilot images on the personal backend with immutable path/size/SHA-256 metadata.
- content service revision1 is read-only to game clients; the temporary seed route was removed after both files became ready.
- paid Scout gate remains OFF during content-update work.

P4.26 capability:
- modifies ONLY BASE classes2.dex; proven P4.20 ARM64 remains byte-identical/inherited.
- SaomdStandaloneScoutGateway gains one background ContentSyncTask.
- existing P4.20 Town/readiness call to refreshPreviewCacheAsync() starts the content sync once per process; no new ARM64 hook is required.
- manifest is fetched from the read-only saomd-content service.
- build compatibility, allowlisted banner-preview path, PNG type, per-file/total byte caps, exact byte count and SHA-256 are all fail-closed.
- matching local files are skipped; missing/outdated files are streamed through Android AtomicFile and verified again after activation.
- content sync uses no player bearer and contains no wallet/ownership/draw endpoint.
- diagnostics use SAOMD_CONTENT p426-sync-start/current/downloaded/complete/failed markers without logging secrets or URLs.
- IMPORTANT: this first automatic-sync proof is tied to the already-proven Town/readiness cache prime, NOT yet to the visible pre-Link-Start original Updating progress screen. Original Updating-screen integration remains a later UI/timing milestone after automatic file delivery is device-proven.

Gateway evidence:
- reviewed source commit ada873afc2cf5fcc9586e1372b70c6a7446566e4.
- gateway compile run36949764266 SUCCESS.
- generated classes2.dex size34944, SHA256 2969cc548f0de5517b2d9f453a7cdb76f4605871f76aaca33b5ee0ba2c4b33f6.
- generated/p426/classes2.dex + hash + provenance are committed to codex/personal-backend.
- Scout core at source commit ada873... SUCCESS.
- M7 raw loader at source commit ada873... SUCCESS.
- Windows PowerShell parser run36950208788 SUCCESS for the P4.26 prepare/install/collector scripts.

Device sequence:
1. git pull.
2. run tools/m8/Prepare-SAOMD-P4.26-Content-Sync.ps1.
3. run tools/m8/Install-SAOMD-P4.26-Content-Sync.ps1 -ReviewOnly and return PASS output.
4. after review, ONE BASE-only inherited PackageManager Apply; never rerun an uncertain/successful Apply.
5. run tools/m8/Collect-SAOMD-P4.26-Content-Sync.ps1. It backs up the two exact verified pilot images, removes only those two cache files, launches the game, and asks the user to enter Town. P4.26 must automatically restore both exact hashes from backend; collector falls back to the verified backup only if automatic sync fails.
6. no Scout draw during this proof.

## P4.14 SOURCE CANDIDATE — ORIGINAL SCOUT THEN POST-SCENE RECOVERY (2026-10-02 SGT)

P4.13 real-device result:
- the attempted 1x test did NOT submit a paid draw.
- device trace reached scout-r54-precharge-gameapi-header-unverified twice and never reached scout-r5-jni-single-draw-enter.
- backend therefore remained diamonds245 / owned7 / personal draws6.
- global registered_live_draw_enabled was immediately closed again.
- the missing character in that test was not lost ownership; no new character had been drawn.

Root cause:
- P4.13 still required the active Scout GameApi+0xE0 header to match the compact authenticated roster BEFORE charge.
- real device evidence shows the Scout callback's GameApi header is not a reliable ownership-vector proof at that moment.
- the original owned vector is independently proven by the pinned original getter hooks and authenticated proof epoch, so this extra Scout-header requirement is both redundant and false-negative.

P4.14 architecture:
1. keep the existing authenticated owned proof + server quote + one-time durable native-delivery claim before charge.
2. do NOT require observeScoutApi()/Scout GameApi header verification before charge.
3. after exactly one confirmed backend draw, call the original build555 GameApiEvent::drawLotteryEventName immediately.
4. do not publish/hydrate the compact ownership recovery during the Scout scene.
5. store the exact recovery plan process-locally and mark it deferred.
6. only when the original Member Selection character-vector caller 0x11AC684 executes after leaving Scout may the deferred provider publish the compact recovery plan.
7. the pinned original factory then hydrates/reads back the authenticated owned roster and the existing durable ACK clears the journal.
8. ACK never replays the original Scout event.

Safety:
- ARM64-only; P4.11 BASE remains unchanged.
- no P4.13 rollback/uninstall/Clear Data.
- paid Scout gate remains OFF through install/readiness.
- P4.14 preparation verifies exact P4.11 BASE, historical signer, P4.13 boot-agent lineage, and protected ARM64 payloads before building.

Source commits:
- c301144cd4b60e438d7602f58d3ef083fa379a26 — defer recovery until Member Selection.
- 2ba2ad30cfab4e4116054651a6dae726fe603d09 — activate deferred provider from original getter.
- 536ad9cb1fa8ec83179cccbe8b5da9f52c98179b — original event first / no Scout-scene compact hydration.
- 965b03da36377646e04b78519ab87c0e05aae502 — fail closed on deferred-recovery capability before charge.
- 1e5fd7caebcd2b072d616f27ba420c035395535c — source guards for P4.14 ordering.
- 4f1dfc69045006973919ecfe8b2b4bea6df79d60 — raw-loader P4.14 expectations.
- 4895da74bf8d607f4c29c57a58b1de0265664042 / 1e4f333d394fe0c0d35dfa2a3145302ece3fd9ff — runtime model proves recovery stays inert until Member Selection and models pending state.
- 8b5dd734602340349525539e932535c0b6b7df27 / 1587379798f83480a357d1364217945ac0cf3a73 — deferred state overrides cached restore until activation.
- 0afafca488a8fd825d32ba9a7c30f9239f181d3d — final P4.14 controller test alignment.

CI:
- Scout core run 36924016873: PASS.
- M8 raw loader run 36924016880: PASS.
- raw loader artifact 11192394208.
- raw P4.14 agent SHA256 9840568ec41e719c598e04e1b3bffd5a6263027a7254d2a52fdc7983dab981cd.
- wider Backend workflow retains the known unrelated K2.1 packaging guard and is not treated as a Scout regression.

Next device sequence:
1. prepare/review/install ONE inherited ARM64-only P4.14 update from installed P4.13; BASE unchanged.
2. keep paid draw gate OFF.
3. fresh launch -> Town -> Scout once (NO draw) -> Town -> Member Selection once -> Town; capture P4.14 readiness.
4. if 7/7 baseline remains exact and no P4.13 precharge-header blocker appears, enable exactly one 1x proof.
5. fresh draw proof must show original result-event enter/return before any deferred recovery activation; after leaving Scout, Member Selection must activate recovery and ACK exactly once.

## P4.13 SOURCE CANDIDATE — ORIGINAL SCOUT EVENT FIRST (2026-10-02 SGT)

User hypothesis:
- keep Scout on the original game result path, then let authenticated compact/native ownership take over after Scout instead of forcing the compact recovery path before animation.

Evidence-based interpretation:
- build555 native owned identity at UserCharacter+0x10 is a local owned-ID namespace; the original offline loader starts this counter at 1 and increments only after successful construction.
- Supabase backend-owned IDs are a separate namespace and MUST NOT be substituted as native/local IDs.
- therefore P4.13 does not invent an unknown "original server ID". It preserves one consistent expected local ID in both Scout result user_data_id and the embedded result-map id, and lets the original drawLottery event process it first.
- P4.11's presentation-only local-ID1 alias is removed from fresh-draw delivery.

Fresh P4.13 draw order:
1. fail-closed precharge verification of the exact active Scout GameApi/native roster.
2. exactly one authenticated backend draw.
3. persist the one-time native-delivery claim BEFORE native callback.
4. update the active GameApi wallet.
5. call the original build555 GameApiEvent::drawLotteryEventName immediately, with no compact/native pre-hydration.
6. after the original event returns, perform READ-ONLY verification of GameApi+0xe0 against the exact authenticated master/local-ID plan.
7. if native readback matches, schedule the existing durable journal ACK.
8. ACK never emits the original result event a second time.
9. if original result verification is incomplete, keep the exact same durable request pending; never auto-replay the original event and never submit a second charge.

Old P4.11 Leafa:
- the already-paid [Flying Without Wings] Leafa request is NOT a fresh P4.13 draw and MUST NOT be replayed.
- global charged-draw gate remains OFF.
- after P4.13 installation, reconcile the old request first using the existing authenticated recovery path on a fresh process / original roster getter.
- backend must remain diamonds245 / owned7 / personal draws6 during that reconciliation.
- only after exact seven-owner native readback and durable ACK may a new one-time 1x P4.13 animation proof be considered.

Source commits:
- 0d9c49a8ada4a9ff1d184f27b9f660c577c805e9 — read-only verifier for an original Scout-created owner.
- 0020f51628ef958354c51fe312b38f2221dd8b4d — transport wrapper for original-result verification.
- 7f5c0802ea2cc19a318efc471b8a6aa98e52f31b — fresh sync/async draws call original result event before compact recovery.
- 78d3f2daabfc99288daff4b7e9f26bd529029416 — P4.13 live-controller tests.
- 81452cf9248fff22bf98dc0a6beefcf27ce90fa0 — original-event-first source guards.
- 089dbdf7019687e6406c3900ac106ff8ead8159b — raw-loader P4.13 expectations.
- cb7b2af433720eb79a7b173b39d86a4cfdd0619e — runtime mock proves original-created owner verification performs zero native writes.

CI:
- Scout core run 36918968518: PASS.
- M8 raw loader run 36918968444: PASS.
- raw loader artifact 11190593660.
- P4.13 raw agent SHA256 ce776bb6cc8fd85e4a3b1f2f74d6e46304e14be6013f65e1c850db0bcb1e285e.
- wider Backend workflow still reaches the known unrelated K2.1 packaging guard: "Frida17 agent source not generated from unchanged working K1"; this is not a P4.13 Scout regression.

Device package:
- P4.13 is ARM64-only and expects exact installed P4.11 BASE b481475e97610e983f9c2a69a89859d0e599b0827df51f0ac616f6198ddf96f2 and P4.11 ARM64 ab6193231099856d27ada8de1ced07acf513c52a0fb3cce5846f2c8a2d809406 as source.
- P4.11 BASE remains unchanged.
- prepare/review/install must be one guarded inherited ARM64 update; no uninstall or Clear Data.

## P4.12 SOURCE CANDIDATE — PRECHARGE SCOUT GAMEAPI VERIFICATION (2026-10-02 SGT)

P4.11 real-device result:
- one controlled Dream Stage 1x draw committed exactly once; backend 270 -> 245 diamonds, owned 6 -> 7, personal-client555 draw count 5 -> 6.
- result: [Flying Without Wings] Leafa, master185008, rarity5, genuinely new.
- post-draw authenticated profile reached inventoryCount7 and the recovery plan expectedNativeCount7/newMasterCount1 was published.
- immediate confirmed-callback recovery remained PENDING; there was NO native 7-owner readback, NO durable recovery ACK, and NO post-ACK presentation event.
- a later Scout interaction was same-key reconciliation-only and did not create another charge.
- therefore P4.11's top-level animation local-ID1 alias was never reached on this proof; the failure is earlier than the presentation payload hypothesis.
- global personal-client555 registered_live_draw_enabled has been closed again. Do not redraw Leafa or delete the pending journal.

Root cause supported by source + device trace:
- hydrateScoutRecovery(api, requestKey) previously accepted the active Scout GameApi only if its GameApi+0xE0 character-vector header had already been observed by one of the 21 pinned original roster getters on the same native thread.
- the live Scout callback supplied a valid GameApi, but that exact header had not yet passed one of those getter hooks, so callback hydration returned false before scout-confirmed-callback-native-hydration-enter.
- staying on Scout did not naturally execute another ownership getter, leaving the committed draw pending until a later scene/reader.

P4.12 correction:
- client/r5_owned_native_append_source.js adds observeScoutApi(api): a READ-ONLY, fail-closed scan of the exact active Scout GameApi+0xE0 vector before any charge.
- it requires the current authenticated owned plan, exact K1 boot proof, exact current owned count, exact master/local identities, and records only that verified header + current native thread.
- client/r5_registered_scout_live.js requires observeScoutApi(api) to PASS before either sync or async paid transport can start. Failure therefore blocks before debit.
- after a successful charge returns on the same Scout/GL thread, existing hydrateScoutRecovery can use the already-verified exact header immediately, construct a new owner, obtain native readback, ACK the journal, then reach presentation.
- P4.11 animation alias remains unchanged: for a genuinely new item, only the top-level presentation user_data_id can be local1; embedded result identity remains the real compact new local ID.
- current pending Leafa must be reconciled with draws OFF before any new P4.12 paid proof. On a fresh process, no old result animation is automatically replayed.
- P4.12 is ARM64-only; installed P4.11 BASE remains unchanged.

Source:
- 4e1443d98c92a19ad2788ee19ccba0603ce0dd2f prime exact Scout GameApi header before charge.
- 4fd52e59a7e999caf849914ede38e7b11b538c5d require verified Scout GameApi before charging.
- 7bffb3a7f2dcae99879285a89130680974a47e11 runtime model coverage for precharge header + recovery.
- 0074a76b73cb07a7136e4cab8fafa795f6fad21a test mock compatibility.
- 4cb0a111cd22909bad3eb19d7e8ac5a0d3eb77cc passes active Scout GameApi through init context for future pending-recovery refinement.
- R5 Scout-first registered ownership core run36913253981 SUCCESS.
- R5 M7 isolated loader run36913253882 SUCCESS; artifact11187198532.
- raw P4.12 M8 agent SHA256 64546c7fd8900cd650aa3bc709fd6d677e0bb2f0ae646b01c15c3ac1bc5d8197.

Next device sequence:
1. prepare/review/install ONE inherited ARM64-only P4.12 update; BASE must remain exact P4.11.
2. keep global charged draw gate OFF.
3. fresh launch -> Town -> Scout once -> Party/Member Selection once -> Town, with collector running; press NO draw buttons.
4. require exact 7-owner native readback + durable same-key recovery ACK; backend must remain diamonds245/owned7/draws6.
5. only after pending Leafa is reconciled may one NEW controlled 1x animation proof be considered.

## P4.11 SOURCE CANDIDATE — MULTI-SCHEDULED SCOUT MENU + PRESENTATION-ID ALIAS (2026-10-01 SGT)

User clarified that "Scout animation" means the original pre-result summon sequence (for example the clock-tower/night scene), not the banner artwork.

Multi-banner architecture:
- Dream Stage remains the permanent first native entry at client ID 555001.
- /v1/scout/catalog now prepares Dream Stage plus EVERY currently active, fully quoted normal scheduled source instead of selecting only one active schedule.
- each scheduled entry gets a stable native presentation ID 700000 + historical_source_id, its own original scout_top art, pool, 1x/11x prices and digest.
- charged backend routing remains fixed to personal-client555; the selected scheduled source is resolved server-side from the exact per-entry digest before any wallet mutation.
- Android/JS transport caches all currently displayed per-entry digests and confirms the selected one. Schedule rotation after this client capability is installed remains server-driven.
- this is a new BASE capability because SaomdStandaloneScoutGateway.java previously remembered only one preview digest. Do NOT deploy the multi-banner Edge response against the currently installed P4.10 client before the matching BASE+ARM64 client update is ready.

Animation-ID hypothesis:
- result event banner ID remains the proven/default client ID 555001.
- for a NEW pulled character only, P4.11 can present top-level result-record user_data_id as existing compact local ID1 during the native presentation event.
- the embedded result map still contains the real newly hydrated compact local ID, so ownership/result identity is not replaced by ID1.
- this happens only after authenticated native ownership readback + durable journal ACK, preserving the P4.8-P4.10 no-recharge/no-replay safety model.
- this split is a device hypothesis: native visual animation has NOT yet been proven to read the top-level ID while the final result reveal reads the embedded real ID. A successful native call is not visual proof.

Source/test evidence:
- implementation commit 65141fb058f97e80efe940ed747e147f4d2ca1ab.
- test/guard commit 908820c0d68bb7bea508f10c371503a4be2b192e.
- R5 Scout-first registered ownership core run 36890197661 SUCCESS.
- R5 M7 isolated loader run 36890198362 SUCCESS; artifact 11175309695.
- Java gateway source-compile run 36889750576 SUCCESS on implementation commit 65141fb....
- broader Backend and converter workflow still reaches the same pre-existing K2.1 working-K1 source-fingerprint packaging failure already present at pre-P4.11 head 905a3ada...; relevant Scout suites are not the cause.

Deployment safety:
- no Supabase deployment was performed for P4.11.
- no P4.11 APK/BASE/ARM64 was installed.
- paid Scout gate remains OFF; no wallet/ownership/draw mutation was made.
- next engineering step is a matched P4.11 BASE+ARM64 package/readiness pass. After that, routine scheduled banner additions/date changes should not require another APK.

## P4.10 M8 ARTIFACT AND HOST PREPARE KIT READY (2026-10-01 SGT)

- Code/test commit f9d793fc53d10e57021120333d8a7509280d632e.
- GitHub loader run 36884376734 SUCCESS, including actual Linux Gadget smoke.
- Artifact11173506655 archive SHA256 94373b892e5628a300f7b636b85622d4966f4d3d1cd03322dc3e0d788f2ee88e verified after download.
- Exact M8 raw agent SHA256 680d372eaee6d440ea06179127a871b9b5d5698224f180569f2f953acf142d23 matches smoke/provenance.
- Delivered SAOMD-M8-R5-P4.10-Active-Scout-Callback.zip: Prepare + ReviewOnly + separate one-attempt ARM64 installer; source pinned to user's verified P4.9 whole ARM64 bae083d15e10a414cf232bfdcd65b22950c3acff3fd521970fdc0060e2851be8 and P4.9 agent43f30406b87fe6146850291310fb5185a206c61a9684751389d13dff60ef2ba6.
- Package CRC/hash manifest, payload verifier and full raw-agent syntax PASS locally. Signing/preparation/installation must occur on the user's Windows host; no P4.10 installation occurred here.
- Installed app remains P4.9; Android animation NOT VERIFIED. Gate OFF; wallet0/owned5/draws4 preserved.
- Next: user runs Prepare and ReviewOnly in fresh kit folder and returns output. No new draw, refill or replay during this step.

## P4.9 DEVICE ANIMATION FAILURE; P4.10 CALLBACK HYDRATION CANDIDATE (2026-10-01 SGT)

Device log: SAOMD-P4.9-ANIMATION-FAIL-20261001-232158.log.
- Fresh charged response verified at 23:19:40; native delivery claimed and five-owner recovery plan published.
- A later same-key draw entry is logged; backend count remains four total personal-client555 draws, so do not treat that entry as another charge.
- Same-process presentation rearm logged at 23:19:55.
- Exact native five-owner roster readback at 23:20:00 through original getter caller 0xe91590.
- New master196006, compact local5, backend owned69000.
- Durable recovery ACK succeeded, then post-ACK animation dispatch ACCEPTED.
- User visually confirmed no animation or character reveal. Accepted dispatch is NOT visual success.
- Backend verified: wallet0, owned5, personal draws4. Global paid gate closed again.

Comparison: old client/scout_live.js at 609c07d invokes the same 0xdd8f04 original drawLotteryEventName event directly from the confirmed Scout flow. P4.9 instead waits for a later original roster getter before hydration/ACK/presentation. Loss of the active Scout listener is a timing hypothesis supported by this delay, not yet a proven native scene trace.

P4.10 SOURCE CANDIDATE:
- Fresh non-replayed draw passes current Scout GameApi into beginNativeRecovery after claim and presentation arming.
- Hydrator may synchronize GameApi+0xe0 immediately only if that exact header was returned by a pinned original reader on the same current native thread.
- Existing original constructor, compact-ID, epoch, native ownership readback and partial-mutation protections remain enforced.
- Durable journal ACK still precedes the original result event. No old draw replay or wallet changes.
- Unknown header/wrong thread/missing plan stays on existing recovery path.
- Registered Scout event names now reach Android logcat as well as Frida send.
- Local relevant suites: 34/34 PASS; syntax checks PASS.
- Source changes pushed to codex/personal-backend; final code/test commit f9d793fc53d10e57021120333d8a7509280d632e.
- CI/artifact, signed installer and real Android animation are NOT yet verified. Installed device remains P4.9.
- Do not enable/charge another draw, refill wallet, replay master196006, delete journal, uninstall or Clear Data during candidate preparation.

## P4.8 REAL-DEVICE ANIMATION PROOF + P4.9 POST-ACK REARM (2026-10-01 SGT)

P4.8 charged 1x proof:
- exactly one backend POST /v1/gacha/draw at 21:31:21 SGT; no second charge despite a later same-key direct-JNI recovery entry.
- wallet 50 -> 25; personal-client555 draw count 2 -> 3; owned count 3 -> 4.
- result: [Countless Swords Blessing] Rain, master 45005, rarity5, backend owned ID68999, compact native local ID4.
- authenticated postdraw owned-profile count4 verified.
- compact native roster readback passed exactly 4 owners with no offline/unowned rows.
- direct-JNI recovery journal ACK succeeded.
- game process remained alive.
- visual result animation did NOT appear.
- no post-ACK animation enter/return/failure event was emitted after the ACK.

Root cause / P4.9 design:
- P4.8 presentation state was process-local to the live Scout presenter; the same-process pending-recovery path could reach ACK without a usable/rearmed presentation state.
- Do NOT move animation before native hydration/ACK.
- P4.9 tracks presentation-eligible request keys only in current process memory.
- on same-process pending recovery, the current Scout GameApi pointer + verified delivery plan may rearm presentation.
- after durable recovery ACK, transport records accepted/declined/unavailable dispatch and removes the one-shot eligibility key.
- a process restart has an empty eligibility set, so it cannot automatically replay an uncertain result animation.

Source:
- da5c3a2f5bcf7c660302747933b4c80e4fd122d0 preserve live presentation state/rearm hook.
- f152c4e59962d97041021585c46bb65e6f505b08 transport same-process eligibility/rearm/ACK diagnostics.
- 59b584d95a51c4659bceb60fa8ce6c2853197060 static source guards.
- 734bd8c452fdd573c441f2394baaea96d5d225b1 live presenter recovery test.
- R5 Scout-first registered ownership core run 36874245299: SUCCESS.
- R5 M7 isolated loader run 36874245427: SUCCESS.
- M8 artifact 11167768935, archive digest sha256:fe311fa1c7b865742a3af8162b2ff7be964d1b8b015a5338c139d135a3d6a9d5.
- exact P4.9 raw M8 agent SHA256 43f30406b87fe6146850291310fb5185a206c61a9684751389d13dff60ef2ba6.
- broader Backend and converter run 36874245114 still fails only at the pre-existing K2.1 working-K1 source fingerprint guard.

Current safety baseline:
- registered_live_draw_enabled FALSE.
- wallet 25.
- owned count 4.
- personal Scout draw count 3.
- do not replay/recharge Rain draw.
- installed device remains exact P4.8 until explicit P4.9 inherited ARM64 update.
- P4.9 installation must be one inherited PackageManager session only; BASE unchanged.

## P4.8 FIRST READINESS — SERVER CATALOGUE 409 FOUND/FIXED (2026-10-01 SGT)

Device readiness log SAOMD-P4.8-READINESS-20261001-211408.log:
- process stayed alive;
- authenticated original owned boot rebuilt exact 3/954 compact roster;
- Scout hook entered and placeholder rendered;
- first-open cache refresh started, but bounded wait missed and placeholder was retained.
Supabase function logs at the exact 21:14:57 SGT window proved /v1/owned-profile HTTP200 but /v1/scout/catalog HTTP409 on Edge version19.
Root cause: index.ts was still calling v2 defaultScoutCatalogFromRows with the old (resolved source, pool, {drawsEnabled}) signature. v2 requires (personal-client555 gate row, selected pool, scheduled source|null). Both preview and charged-draw digest reconstruction had the mismatch.
Fix commit e1f618166edd24cc281803194771ee816e5a27eb updates both call sites and records scheduled_source_banner_id in digest-backed draw response.
R5 Scout-first registered ownership core run 36867862203: SUCCESS.
R5 M7 isolated loader run 36867862286: SUCCESS.
Supabase saomd-api redeployed as production version20, ezbr_sha256 3f6b9c9ed28a38f984efc3fc01fc806bb3875cf6de96e99115595bca083c36d9.
No APK change required; installed P4.8 remains valid.
Global registered_live_draw_enabled remains FALSE. Registered rollout remains enabled max_count=11.
Next: rerun the same non-charging P4.8 readiness collector after closing/restarting SAOMD; open Scout once, press neither button, verify live 1x+11x replaces placeholder, return Town, upload focused log.

## P4.8 DEVICE INSTALL PASS (2026-10-01 SGT)

- Fix2 Prepare verified exact installed P4.6 ARM64 + compact BASE before install.
- prepared P4.8 candidate ARM64 SHA256: 1180ec6d48b1bb5088ff2937bfdb09b5f727117ee96383ce0a77e5da76725ec2.
- one explicit PackageManager inherited session was created: 320040936.
- install-write returned valid streamed-success form and was accepted.
- install committed successfully.
- exact P4.8 ARM64 installed; BASE unchanged; exact nine split names preserved.
- DO NOT rerun P4.8 -Apply.
- paid Scout gate remains a separate server switch; next device step is non-charging readiness only: Town -> Scout once -> confirm 1x + 11x -> Town, press neither.

## P4.8 BUILT — POST-ACK SCOUT RESULT PRESENTATION + 11X + SUPABASE SCHEDULE (2026-10-01 SGT)

P4.7 actual-device closure before this build:
- one real registered 1x draw committed exactly once: new master 46011 [Integrity Knight Zekken] Yuuki;
- authenticated ownership 2 -> 3; compact native locals Kirito1 / Alice2 / Yuuki3;
- durable native recovery ACK eventually succeeded; fresh restart rebuilt accepted3/expected3/exactOriginalSourceShape=true;
- no offline 952 restoration; global charged Scout gate closed again after the pilot.

P4.8 source design:
- result presentation is no longer allowed to own/hydrate characters. Ownership hydration + exact native N-owned readback + durable journal ACK happen FIRST.
- only after ACK may the original build555 drawLotteryEventName presentation event be emitted.
- presentation failure cannot undo ownership, cannot resubmit a draw and is never auto-replayed.
- BlueStacks direct-JNI path now accepts count 1 or 11 only when current authenticated catalogue pilotMaxCount permits it.
- 11x remains the same exact journal/idempotency/reconciliation path; compact existing owners may not renumber.
- registered Scout client accepts independent server 11x prices (for early historical 25/250 rather than forcing 25*11).
- scheduled original artwork can route through the same fixed native client banner slot 555001.

Supabase schedule architecture:
- production Edge function saomd-api deployed as version19.
- /v1/scout/catalog now refreshes on every Scout open and selects ONE active, normal, fully quoted banner whose starts_at<=now()<ends_at from historical_verified/personal_standard_fallback.
- scheduled banner supplies name, recovered original scout_top art, exact quoted 1x/11x prices and pool.
- if no scheduled row is active, Dream Stage personal-client555 remains the fallback.
- native client/backend alias remains personal-client555 / client555001, so routine schedule changes need NO APK.
- catalogue digest schema2 binds selected source banner ID/target ID/rules revision/name/art/prices/pool. A schedule change after menu open fails closed before wallet mutation.
- draw transaction re-resolves/locks the same scheduled source, pool and current digest before charging.
- current DB has no active schedule window, so fallback Dream Stage remains current.
- verified schedule-ready normal sources currently include Start Dash 20011 (64 pool), ALO Reborn 20023 (69), Refreshing Wind 20033 (74).
- no dates were invented; rows remain unscheduled until explicit starts_at/ends_at are chosen.

Server rollout:
- global personal-client555 registered_live_draw_enabled remains FALSE.
- target registered player rollout is now enabled with max_count=11 while global gate is OFF. Therefore 11x capability is prepared but no charged action is currently possible.
- current wallet/ownership were not modified by the P4.8 build/deploy step.

Green source/build evidence:
- Scout core run 36863605414 SUCCESS at head 4ab8326a0918a52e741a766bc994979d8e72f46a.
- M8 raw loader run 36863605393 SUCCESS; artifact11162402377.
- final raw P4.8 M8 agent SHA256 0acec867ea259167f3658eb2e14754261b0a899bed2df25bbc3c8fbf65000e3e.
- broader backend/converter run 36863605392 reaches the known unrelated historical K2.1 packaging fingerprint failure after the relevant Scout/backend tests pass; do not treat that old package failure as a Scout regression.

Conversation package built:
- SAOMD-M8-R5-P4.8-ScoutAnimation-11x-Schedule.zip
- ZIP SHA256 32c1f69df26ecc0fa83e3f65e095cb90e6129e60133d157119fc11e4078ab1e1
- P4.8 is ARM64-only; exact installed source expected is P4.6 whole ARM64 a5c0140afb3f5b2750adaed9a5eb1b6f7cfe43435eab87bd1b070c845e34f82a and source agent 2030e5e6fc9042c83e63155f4cfbee508efbf19583fa9f019f2f6e790bae1fcd.
- installer uses explicit PackageManager inherit session (push -> install-create -p -> install-write -> install-commit), NOT adb install-multiple.
- install/readiness package itself performs no backend/wallet/ownership draw changes.

Next device sequence:
1. Prepare P4.8 and ReviewOnly.
2. One ARM64 inherited P4.8 apply; never rerun an uncertain install.
3. With global charged gate still OFF, one readiness pass: Town -> Scout once -> visually confirm 1x AND 11x shown -> Town; press neither.
4. Only after that proof, temporarily enable global draw gate. Current account has only 50 diamonds, sufficient for one 1x but NOT a normal 250/275 11x; do not alter wallet without a deliberate test decision.
5. First charged P4.8 proof should be ONE 1x to prove post-ACK animation returns safely. If successful, 11x requires separate wallet readiness but NO further APK.
6. If the presentation event crashes after ACK, acquisition is still durable; do not redraw. Preserve log and restart/reconcile only.

## P4.6 DEVICE PASS — COMPACT ROSTER SURVIVES BATTLE RETURN + RESTART; NEXT = ONE CONTROLLED 1X SCOUT (2026-10-01 SGT)

Actual P4.6 BlueStacks evidence:
- Stage1 Town alive on PID5700.
- Alice battle completed and post-battle Town remained alive on the SAME PID5700.
- app then closed normally and fresh restart/Party remained alive on PID6270.
- authenticated compact run1: attempts954, starter1, accepted2, expected2, exactOriginalSourceShape=true.
- actual battle character-vector caller 0xDAC434 observed exactly 2 native owners.
- native readback: Kirito master11001/local1/Lv70 and Alice master524019/local2/Lv100.
- no offline unowned characters entered the native owned roster.
- crucial post-battle DummyDriver generations run2 AND run3 both rebuilt attempts954/starter1/accepted2/exactOriginalSourceShape=true.
- fresh restart rebuilt the same authenticated two-owner compact roster and native readback again confirmed locals1/2.
- known growthbeat-thread exception remained nonblocking; gameplay process survived through battle return.

P4.6 root-cause closure:
- P4.5 process-global acceptedMasters bug is fixed by clearing that set at each original 0x12BEC44 generation boundary.
- compact identity architecture is now device-proven for current Kirito+Alice across Town, Party, battle, battle completion, post-battle scene reconstruction and fresh restart.
- future real Scout owner local3 remains the next device proof; source/mock coverage alone is not enough to call that acquisition proven.

Scout acquisition readiness:
- exact installed P4.6 M8 agent SHA256 2030e5e6fc9042c83e63155f4cfbee508efbf19583fa9f019f2f6e790bae1fcd already contains compact Scout reconciliation, crash-safe native hydration, pending-recovery handling and result-animation suppression.
- Android Java gateway already treats UserCharacter+0x10 as compact game-local identity: Kirito1; non-starters ordered by immutable backend-owned acquisition ID -> 2..N.
- current account backend state freshly checked: 75 diamonds, exactly 2 owned (Kirito backend68996 + Alice backend68997), exactly 1 prior registered personal-client555 draw, per-player rollout enabled with max_count=1.
- global personal-client555 registered_live_draw_enabled remains FALSE until the controlled pilot is opened.
- existing old Python reference Scout reconciliation was corrected to the same compact ID rule; regression proves Kirito1 + Alice2 + next new owner3.
- Scout-core CI is green at commit 52618c05e3c1fa464beafc9c463a753e241df74b.
- broader backend/converter workflow currently has an unrelated historical K2.1 package source-pin failure after the P4.6 K1 hash change; do not confuse that with Scout-core failure.

Next controlled device sequence:
1. no APK change;
2. enable ONLY personal-client555 global registered_live_draw_enabled; per-player rollout stays max_count=1;
3. open Scout and press 1x exactly ONCE; never press 11x;
4. capture precharge -> committed draw -> postdraw authenticated proof -> crash-safe native hydration -> exact native readback -> durable journal ACK;
5. verify authenticated server owned count changes 2 -> 3 only if result is genuinely new; if duplicate, owned count remains2 and repeat is NOT automatic;
6. if new, expected compact locals are Kirito1, Alice2, new owner3;
7. verify Inventory/Member Selection, one easy battle if selected, battle return, then fresh restart;
8. immediately close the global gate after reviewing the one draw; never retry an uncertain result.

Safety unchanged:
- never uninstall or Clear Data;
- never replay/recharge the prior Alice draw;
- never delete Scout journal to force a retry;
- 11x remains disabled by per-player max_count=1;
- if any draw outcome is uncertain, preserve journal/logs and reconcile before any new draw.

## P4.5 DEVICE FAIL — POST-BATTLE SECOND DUMMYDRIVER GENERATION EMPTIED ROSTER; P4.6 FIX READY (2026-10-01 SGT)

P4.5 compact-ID end-to-end device test result:
- Town remained alive with one process PID through Stage 1.
- Party/Member Selection opened successfully; Alice was selected as slot1 and returned to Town successfully.
- authenticated compact boot run1 completed attempts=954, starter=1, accepted=2, expectedAuthenticatedOwnedCount=2, localWriteFailures=0, exactOriginalSourceShape=true.
- compact formation bridge translated the stale Alice formation value backendOwnedId/local68997 -> compact local2 before Party/battle consumption.
- native owned readback proved Kirito master11001 local1 and Alice master524019 local2; no offline unowned characters.
- actual battle native reader 0xDAC434 observed globalNativeCount=2.
- AFTER battle, the game legitimately executed a SECOND original 954-row DummyDriver construction generation.
- P4.5 run2 logged attempts=954, starter=0, accepted=0, skipped=954, forcedNull=952, expectedAuthenticatedOwnedCount=2, exactOriginalSourceShape=false.
- about 0.8 seconds later GLThread crashed SIGSEGV fault addr 0x80.
- therefore this P4.5 failure is NOT a return of the 68997 compact-ID bug; Party and battle were already operating on Alice local2.

Root cause found in client/r5_kirito_only_dummy_bootstrap_pilot.js:
- acceptedMasters was process-global.
- run1 correctly inserted Kirito+Alice into acceptedMasters.
- on the second post-battle 954-row generation, both authenticated masters were incorrectly treated as already accepted from the previous generation and filtered out.
- the game then reached post-battle scene code with an empty second-generation native roster.

P4.6 correction:
- acceptedMasters is reset only at the original 0x12BEC44 loop-end boundary, after the completed generation is logged.
- each legitimate DummyDriver/GameApi generation can therefore rebuild the same authenticated compact owner set independently.
- compact mapping remains unchanged: Kirito local1, Alice local2, future owners local3..N.
- formation bridge, all 21 character-vector synchronization readers, both formation collections and Scout/cached restore compact-ID architecture from P4.5 remain unchanged.
- charged Scout remains OFF.

Regression proof:
- new test executes TWO complete authenticated 954-row generations in one process.
- both generations must report attempts=954, starter=1, accepted=2, wantedMissing=0, localWriteFailures=0 and exactOriginalSourceShape=true.
- this regression test passes.
- new K1 source SHA256: 2dd7f867cc67b9de86215cbc9eaede5ff789607e4979bad80845289ddefd1603.
- final P4.6 M8 raw agent SHA256: 2030e5e6fc9042c83e63155f4cfbee508efbf19583fa9f019f2f6e790bae1fcd.
- loader workflow 36834852752 passed at runtime source head c01435a8f4f565d3ab5de9db7d9dee34a00d3a3b, artifact 11149155055.
- repository head later advances only for historical K2 source-pin/test compatibility; P4.6 runtime agent bytes remain the above hash.

Conversation handoff:
- SAOMD-M8-R5-P4.6-PostBattle-GenerationFix.zip
- ARM64-only update from exact installed P4.5 agent 51b45377354b209abbe8e836882725f28995ba15fa1704b769a84d4bdbba279a.
- BASE classes2.dex remains f9d5798f9fa47a51ef18eed9cfa2116eb8bac5259bd02daec80067a44005a6c9 and is untouched.
- next device acceptance is ONE reduced sequence: fresh Town -> Alice battle -> complete battle -> post-battle Town -> full close/restart -> open Party once and verify Alice remains slot1.
- do not reopen Scout, enable charged draws, uninstall, Clear Data or retry an ambiguous install.

## P4.5 COMPACT-ID END-TO-END CANDIDATE READY — ONE CONSOLIDATED DEVICE TEST NEXT (2026-10-01 SGT)

User explicitly requested that compact native IDs be made consistent for FUTURE owned characters across Town, Party, battle and battle-return BEFORE another device test. The separate P4.4-D1 Party-only tracer is therefore superseded and must NOT be installed first.

Current device state before P4.5:
- P4.4 compact BASE is installed; classes2.dex SHA256 f9d5798f9fa47a51ef18eed9cfa2116eb8bac5259bd02daec80067a44005a6c9.
- P4.4 ARM64 agent SHA256 b844f699477c37fe72717cd5857b51cd1f7952d96eecd647b26fc171aa9d38ea.
- P4.4 boot successfully uses compact-native-local-id-v1, but opening Party crashes because secondary formation state still carries legacy Alice backend/local value 68997.
- latest P4.4 Party-open crash is SIGSEGV fault 0x28 and translated tombstone register r14 contains 0x10D85 = 68997.
- charged Scout remains OFF.

Final identity architecture:
- masterId, backendOwnedId and native localId are separate namespaces.
- Kirito11001 = native local1.
- authenticated non-starter owners sorted by immutable backend acquisition/backendOwnedId receive compact native locals 2..N.
- existing owners cannot be renumbered in-process.
- future acquisitions append at the next compact ID.
- client/source audit contains no backendOwnedId -> native localId copy.

Generic future-owner coverage completed BEFORE device testing:
1. process-wide canonical compact registry shared by boot, fresh verified owned profile, cached restore and Scout recovery/post-acquisition;
2. all 21 direct original build555 GameApi+0xE0 character-vector callers now synchronize authenticated native ownership before their original caller consumes the vector, including device-observed battle caller 0xDAC434;
3. central formation lookup 0xDDAC2C (24 direct original callers) canonicalizes returned formation records;
4. original formation get/create helpers 0xDDAC90 and 0xDDADB0 (5 direct callers each) canonicalize both GameApi formation collections;
5. original formation-vector accessor 0xDDAED0 (21 direct callers) canonicalizes BOTH GameApi+0xF8 and GameApi+0x110 collections;
6. all six formation character local-ID fields +0x10,+0x14,+0x18,+0x1C,+0x20,+0x24 are covered;
7. only an exact currently-authenticated owner's legacy backendOwnedId is translated to that owner's compact native localId; already-compact, zero and unknown/non-owned IDs are left unchanged;
8. exact original formation hook opcodes are runtime-pinned before the bridge arms;
9. earlier Party-only D1 tracer is excluded from the final agent.

Pinned original ELF audit:
- libcocos2dcpp.so SHA256 71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952.
- direct BL count to character accessor 0xDDA7F0 = 21.
- direct BL count to central formation lookup 0xDDAC2C = 24.
- direct BL count to formation vector accessor 0xDDAED0 = 21.
- actual previously observed battle routine links all relevant systems:
  - 0xDAC294 -> 0xDDAC90
  - 0xDAC2C4 -> 0xDDADB0
  - 0xDAC2F4 -> 0xDDAED0
  - 0xDAC434 -> 0xDDA7F0

Future-owner tests:
- compact registry growth stress test reaches 100 owners with shuffled inventory order and preserves every existing compact ID.
- runtime formation model verifies legacy IDs translate across BOTH +0xF8/+0x110 formation vectors while compact/zero/unknown IDs remain correct.
- native factory mock verifies a NEW third owner can hydrate first through battle reader 0xDAC434 without opening Member Selection first.
- native factory mock accepts all 21 original character-vector readers as synchronization boundaries.

Frozen executable source head:
- 3a13216cc9e80370df3d809f9cf67adfb3f045d5
- M7/raw-agent workflow 36807573972: SUCCESS
- raw artifact 11137489247
- backend/converter workflow 36807573893: SUCCESS
- Scout-core workflow 36807510991: SUCCESS on the same executable source logic (subsequent head only added runtime test coverage)
- final ARM64 agent SHA256 51b45377354b209abbe8e836882725f28995ba15fa1704b769a84d4bdbba279a

Conversation handoff:
- SAOMD-M8-R5-P4.5-CompactID-EndToEnd.zip
- ZIP SHA256 49c339a182fd95d41f7652ee5fa0f1c08613fc76fe393416679c4f9ed543690b
- ARM64-only update; installed P4.4 BASE remains byte-for-byte unchanged.
- Prepare dynamically records exact current whole-APK hashes, verifies internal BASE DEX/ARM agent/certificate/exact nine splits, patches only lib/arm64-v8a/libsaomd_boot.js.so, and verifies payload-only diff.
- ReviewOnly makes no install/backend/wallet/save changes.
- Apply is one inherited ARM64 install with no retry/uninstall/Clear Data.
- final collector is ONE consolidated sequence: fresh boot -> Party -> Alice slot1 -> Town -> battle -> COMPLETE battle -> post-battle Town -> completely close -> fresh restart -> Party -> verify Alice still slot1.

Honesty boundary:
- source/static/mock coverage is comprehensive for the identified native identity and formation boundaries.
- do NOT claim all routes are device-proven until the one consolidated P4.5 test passes.
- a later real newly acquired third character is still required before claiming future Scout acquisition device-proven, but no additional per-screen compact-ID architecture should be required.
- do NOT open Scout or enable charged draws during P4.5 acceptance.


## P4.4 INSTALLED — COMPACT BOOT PASSES, PARTY OPEN STILL CARRIES LEGACY 68997 (2026-10-01 SGT)

P4.4 compact native-ID BASE+ARM64 migration was installed after the user manually returned Party slot1 to Kirito under P4.3. Charged Scout remains OFF.

P4.4 boot proof:
- authenticated boot uses compatibilityMode `compact-native-local-id-v1`;
- original 954-row constructor completed with exactly 2 authenticated owners, wantedMissing=0 and localWriteFailures=0;
- Town remained stable before Party was opened.

New Party-open failure:
- opening Party/Member Selection crashes on GLThread at 10:09:22 with SIGSEGV SEGV_MAPERR fault addr 0x28;
- this is a NEW fault address, but the tombstone still carries `r14=0x10D85` = decimal 68997;
- therefore a secondary persisted formation/Party reference still contains Alice's legacy P4.2/P4.3 local ID 68997 even though the newly constructed P4.4 native roster maps Alice to compact local ID2;
- do NOT infer compact boot failed and do NOT revert Alice to local68997;
- do NOT raw-edit save bytes.

Original build555 evidence:
- formation-adjacent routine around RVA 0xE90FA0 copies the shared roster and compares three stored local-owned IDs in w23/w24/w25 against UserCharacter+0x10;
- this is the current narrow diagnostic target.

Read-only D1 tracer:
- source commits: 72b4a65ee92da57f125c0e35337a07c8aff0514d then e51f6226fa5ab35f3a6fddd2530a00fefa576895;
- raw-loader workflow 36805065200 SUCCESS, artifact 11136888304;
- D1 ARM64 agent SHA256 `72fa375b979bc4533780ca3cb1174bdfddb484246f3531eb28b318951a8a93d3`;
- conversation package `SAOMD-M8-R5-P4.4-D1-PartyLocalID-Trace.zip`, ZIP SHA256 `d05efdaef455fca50af0c57e8023f7c736524f74913af6bc8b60e4eb6615f1f1`;
- tracer only observes original 0xE90F80 Party-like refs and 0xE90FC8 roster candidates; no register replacement, native/save/backend write, Party mutation, Scout enablement or charge.

Next device step:
1. Prepare + ReviewOnly D1 against exact installed P4.4 compact BASE/ARM64.
2. ONE ARM64-only D1 install.
3. Fresh launch -> Town ~20s -> open Party ONCE, no selection/change.
4. Upload D1 trace; if stored refs show 68997 while roster candidate shows local2, implement a narrow generic formation legacy->compact bridge. Do not retry Party before review.

## P4.3 PARTY-SAFE ORIGINAL BOOT BUILD READY — CHARGED SCOUT OFF (2026-10-01 SGT)

Corrected P4.3 supersedes the earlier held one-open-only package. Device remains on exact successful P4.2 until the user explicitly applies this new guarded package.

Conversation package:
- `SAOMD-M8-R5-P4.3-Party-Safe-Original-Boot.zip`
- ZIP SHA256 `b13c79669155e97e88917c4562213ccec4207f11955f646f16eaeb68fb2ad1fd`

Exact installed P4.2 source payloads required:
- BASE `classes2.dex` SHA256 `0b712c92cfeac8ec4ae34c401746ffec2c9a0652f00b5920bac0608975ef0dd3`
- ARM64 agent SHA256 `9139e8ffb5a224a458c2541f1543631e4b9e25eb5d6c6853885f5fb297000ea5`

P4.3 payloads:
- BASE `classes2.dex` SHA256 `d47f380717ddb329bc351e392475e71bedc89c0603f91ea5ad7c9994cab63602`
- ARM64 agent SHA256 `cb6673e09df6f4311b2461593c0990c6935218bf2999cab4c424693c802a4f33`

Source/build:
- final corrected head `801cf6e379c24ad6d5f9e741d30e2a86a01a766a`;
- raw-loader/native run `36799701804`: SUCCESS, artifact `11134189638`;
- backend/converter run `36799701716`: SUCCESS;
- gateway DEX reused from unchanged P4.3 Java gateway, run `36792694675`: SUCCESS, artifact `11133000042`.

Party-crash diagnosis and correction:
- P4.2 restored Alice 524019 into the native roster later through the Scout/cached-owned append path; roster readback passed but selecting Alice as active Party member produced a GL-thread SIGSEGV.
- Corrected P4.3 admits authenticated cached owners during the ORIGINAL 954-row DummyDriver bootstrap instead. Alice therefore executes the game's complete original constructor/hydration/bookkeeping path before Party/battle code can consume her.
- Recovery compatibility deliberately preserves the already-persisted P4.2 Alice local reference `68997` for this first recovery build rather than clearing data or blindly rewriting Party save bytes.
- If the authenticated cached owned profile is missing/invalid, boot fails closed to the proven Kirito-only K1 baseline.
- Earlier one-open Scout Town priming/bounded cache wait remains included.
- Future registered Scout delivery remains hydration-only; the crashing native result-animation fallback stays removed.

Safety:
- Supabase global charged Scout switch `personal-client555.registered_live_draw_enabled=false`.
- One per-player rollout row may still be enabled, but global OFF prevents charging; no rollout has max_count > 1.
- Do not draw during P4.3 boot/Party recovery validation.
- Never uninstall, Clear Data, delete the Scout journal, or retry an ambiguous install.

Device sequence:
1. Prepare + ReviewOnly against exact installed P4.2.
2. One guarded BASE+ARM64 Apply only after review.
3. First collector: fresh launch -> Town ~20s -> Member Selection once -> confirm Kirito + Alice -> Town. DO NOT change Party and DO NOT open Scout.
4. Only after BOOT-RECOVERY log passes, run gated Alice Party collector and switch slot1 to Alice exactly once; no battle yet.
5. Only after Party pass, test restart/battle and then one-open Scout.
6. Charged Scout stays OFF until all recovery gates pass.

# SAOMD Project State / Handoff

## P4.3 HOLD — dynamic Alice Party switch crash discovered (2026-10-01 SGT)

User has NOT applied P4.3; only ReviewOnly passed. Device remains on successful P4.2.
Do NOT install previously generated P4.3 package `SAOMD-M8-R5-P4.3-One-Open-Safe-Scout.zip`.

New device finding: after P4.2 restart-persistence successfully restores Kirito11001 + Alice524019 into the shared native owned vector, selecting Alice as an active Party member crashes the game. This is a separate native formation/playability integration gap, not a Scout ownership failure. Existing source already labels `nativePartyFavouriteActionsIntegrated:false`; docs/R5_R8_NATIVE_FORMATION_CONFIRMATION_AND_IDENTITY_GUARDS.md explicitly states the actual Android Party/Favourite confirmation hook was not connected.

Relevant prior trace evidence does NOT provide a safe general Party commit hook: Party-B 0xe915b0 is the hard-coded Kirito11001 prerequisite lookup, not a general dynamic Party writer. Therefore do not extend hydration or mutate formation by guessing at that address.

Charged Scout remains OFF. Next step is read-only crash capture / native backtrace for the Alice Party selection, then identify the actual Party dereference/lookup that fails before preparing a replacement P4.3 candidate.

## P4.3 BUILT — one-open Scout + hydration-only future draw delivery (2026-10-01 SGT)

P4.3 package:
- `SAOMD-M8-R5-P4.3-One-Open-Safe-Scout.zip`
- ZIP SHA256 `397673f8291d0880d9ee9a8979a42025ba7ece9d57058fbc7ed0421576c4168b`
- source requires exact installed P4.2 internal payloads:
  - classes2.dex `0b712c92cfeac8ec4ae34c401746ffec2c9a0652f00b5920bac0608975ef0dd3`
  - ARM64 agent `9139e8ffb5a224a458c2541f1543631e4b9e25eb5d6c6853885f5fb297000ea5`
- P4.3 classes2.dex `d47f380717ddb329bc351e392475e71bedc89c0603f91ea5ad7c9994cab63602`
- P4.3 ARM64 agent `826803b35bd0b09182a87b2604d1043da3c06e2335286d9a60ccc7a13734d844`

P4.3 behavior:
- Town primes the read-only Scout cache plus cached/fresh ownership proof before first Scout entry.
- First Scout open can consume the Town-primed cache; if the worker is still finishing it may wait at most 1500 ms for that already-running cache. The wait itself never starts HTTPS.
- cached ownership only arms the client; `confirmedDraw()` still fetches fresh /owned-profile and fresh catalogue and requires exact equality before any new charged intent/POST.
- future registered Scout draws no longer have a native result-animation fallback. They fail closed unless the verified P4.2 native hydrator is available, then persist claim -> hydrate native owned vector -> verified readback -> ACK.
- P4.2 restart-safe authenticated owned cache remains in place.
- charged Scout global gate remains OFF pending P4.3 one-open no-draw device proof.

CI at source head `fe47365c612641e255dbc0d04fcb70f67383d202`:
- Scout core run `36792810660`: SUCCESS
- raw-loader run `36792810521`: SUCCESS
- backend/converter run `36792810623`: SUCCESS
- gateway compile/artifact run `36792694675`: SUCCESS

Next device sequence:
1. Prepare P4.3.
2. ReviewOnly.
3. One guarded P4.3 BASE+ARM64 install.
4. Run one-open collector: fresh launch -> Town ~10 sec -> open Scout ONCE -> wait ~15 sec; DO NOT draw.
5. Only after that log passes may the single-account max-1x server pilot be re-enabled for one controlled draw.

## DEVICE PASS — P4.2 restart persistence (2026-10-01 SGT)

Restart log `SAOMD-M8-R5-P4.2-RESTART-20261001-073843.log` passes the fresh-process persistence gate:
- startup authenticated profile reports inventoryCount=2 / partyCount=1;
- cached authenticated owned restore publishes expectedNativeCount=2 without opening Scout;
- native readback verifies Kirito master 11001 local 1 Level70 and Alice master 524019 local 68997 Level1;
- cached-owned restore readback passes with authenticatedOwnedCount=2 / nativeOwnedCount=2;
- complete native owned roster readback passes with no offline unowned characters;
- no SIGSEGV/Fatal signal appears in the capture.

P4.2 therefore recovers the committed Alice draw and restores Kirito+Alice across fresh process restarts. Charged Scout remains intentionally disabled until the next controlled Scout phase is explicitly opened.

## P4.2 ALICE CRASH RECOVERY READY — CHARGED SCOUT GATE OFF (2026-10-01 SGT)

P4.1 real 1x draw committed exactly once, then the original native result-delivery path crashed on the Cocos GL thread after native delivery was claimed.

Authoritative backend state after that draw:
- draw count 52;
- balance 75 diamonds;
- owned inventory count 2;
- newly owned character: [Integrity Knight] Alice, master/character ID 524019, rarity 5;
- request key remains protected by the existing AtomicFile pending journal.

P4.1 device evidence:
- direct-JNI precharge proof ready;
- single-draw entered;
- authenticated profile advanced inventoryCount 1 -> 2;
- post-draw authenticated proof observed;
- draw response verified;
- native delivery claimed;
- then SIGSEGV on GLThread before verified native owned readback/ACK.

P4.2 recovery changes:
- no second draw and no new request key during recovery;
- no replay of the crashing Scout result animation;
- pendingRecoveryFromNative() reconstructs the already-committed draw from the durable journal only after exact fresh authenticated post-draw ownership verification;
- the native owned hydrator remains armed when the optional Frida Java verifier bridge is unavailable on BlueStacks;
- the existing pending draw is converted into a strict native recovery plan and hydrated through the pinned original UserCharacter constructor/vector path;
- recovery ACK deletes the journal only after exact native Kirito+Alice readback and fresh authenticated same-account proof;
- authenticated owned profile is persisted to app noBackup storage WITHOUT bearer/secret and can restore owned native characters on later fresh processes;
- future direct-JNI pilot draws use crash-safe native hydration instead of the unproven result-animation callback.

Safety:
- global personal-client555 registered_live_draw_enabled is intentionally FALSE during P4.2 recovery;
- do not press 1x/11x during recovery;
- no uninstall, Clear Data, automatic retry or blind native event replay.

Final green build:
- gateway run 36791135143 SUCCESS, head ac6c921d54067fb07b61899ae9ccee94193b7598, artifact 11131298084;
- raw-agent run 36791135169 SUCCESS, same head, artifact 11131043287;
- P4.2 classes2.dex SHA256 0b712c92cfeac8ec4ae34c401746ffec2c9a0652f00b5920bac0608975ef0dd3;
- P4.2 ARM64 agent SHA256 9139e8ffb5a224a458c2541f1543631e4b9e25eb5d6c6853885f5fb297000ea5;
- generated recovery package SHA256 023162cbe207840fdf494be884e05e948566773ff29853b35897af3bf1505725.

Recovery validation sequence:
1. Prepare + ReviewOnly against exact installed P4.1 payloads.
2. One inherited BASE+ARM64 P4.2 install.
3. Recovery collector: first Scout open primes proof/cache, second Scout open detects pending recovery; DO NOT draw; open Member Selection once to drive native hydration/readback/ACK.
4. After recovery pass, fresh-process restart-persistence collector opens Member Selection WITHOUT Scout and must restore Kirito+Alice from authenticated owned cache.

## CURRENT — P4 BUTTON READINESS BUG FOUND; P4.1 ARM64-ONLY FIX READY (2026-10-01 SGT)

P4 precharge device proof passed, but after the server pilot was enabled the user reported pressing 1x did nothing. Backend readback after the failed-looking press confirms the target Party-1 account still has 100 diamonds and no draw record, so no charge occurred and there is no paid intent to recover.

Root cause is client-side readiness gating in `client/r5_scout_android_transport_source.js`: BlueStacks direct-JNI preview successfully observed the P3/P4 authenticated proof epoch, but `acceptPreview()` still set `originalV05aDrawReady` only from the unavailable Frida verifier bridge. Consequently `r5_registered_scout_live.js` kept `ready=false`; `live.canDraw(555001)` rejected the native draw callback before `runAsync()`, so the button appeared inert.

Fix:
- `75bbf37dfde567b02e422a2acdb1bdc1c1c720ea`: direct-JNI cached preview now receives the authenticated proof epoch and considers a positive epoch draw-ready for this BlueStacks path. Java's fresh <=120s exact owned-profile proof remains authoritative before any paid intent.
- `9d423f024d276a72b4f0dfd7fa8005dd6e978299`: regression guard.
- Scout core run `36787982547`: SUCCESS.
- Raw-agent build run `36787982538`: SUCCESS, artifact `11129969022`.
- P4.1 raw M8 agent SHA256 `1bb8801c3614ce3ef3e708fa4e6192cb06739b4fb0f5468db2087e86d8f88fe0`.

Conversation handoff `SAOMD-M8-R5-P4.1-Button-Readiness-Fix.zip` is ARM64-only. It does not replace the working P4 BASE/DEX. First run Prepare + ReviewOnly, then one inherited ARM64 Apply, then the P4.1 readiness collector with NO draw. Readiness must show `scout-r5-direct-jni-preview-draw-ready` with zero `scout-r5-jni-single-draw-enter` before attempting the real 1x again.

## P4 HANDOFF PACKAGE READY — SERVER GATES STILL CLOSED (2026-10-01 SGT)

Generated conversation package `SAOMD-M8-R5-P4-First-Real-1x.zip` SHA256 `e9f1a1bef458c07758e52657388b63eff86fd03dd37c02d422f5a21f51e4afc3`.

Exact payloads:
- P4 gateway `classes2.dex` SHA256 `cc3a09358d22a3920c1fd2f566b2e3edf390dee269cc941f305466fa8bcccd47` (workflow run 36785416988, head 03241d5de6d609d7807a59ab0fb30a75a44da8ba);
- P4 M8 raw agent SHA256 `e133ea23145fd43f512d6b25ecc7c383bdbecacc0836d830342534f54319bd43` (workflow run 36785353710, head ed77ee18d0404b69df43a546c6639661e68e80e4).

Package workflow:
1. Prepare pulls the CURRENT installed P3 BASE+ARM64, verifies pinned signing certificate and exact P3 target payloads (`classes2.dex` + `libsaomd_boot.js.so`), records the actual installed whole-APK hashes, patches only those two members, locally re-signs, and verifies payload-only diffs.
2. ReviewOnly verifies exact current source + candidates; no install.
3. Apply performs ONE inherited BASE+ARM64 update only after exact typed authorization. No uninstall/Clear Data/retry.
4. Precharge collector opens Scout twice with NO draw and must show the P3 proof chain still works.
5. Only after reviewing PRECHARGE evidence should the Supabase global flag and one registered player rollout be enabled for max_count=1 and the test wallet prepared.
6. Draw collector permits exactly ONE 1x test; 11x stays disabled.

Live backend safety check immediately before packaging: `personal-client555.registered_live_draw_enabled=false`, zero enabled per-player rollout rows. Do not enable either gate before the P4 precharge device log is reviewed.

## CURRENT — P3 DEVICE PASS; P4 DIRECT-JNI 1X GATE SOURCE GREEN (2026-10-01 SGT)

P3 real-device log `SAOMD-M8-R5-P3-20261001-061734.log` passes:
- both Scout opens resolve the direct JNI draw methods;
- first open observes authenticated-owned proof epoch zero and starts the verifier probe;
- exact original v0.5a owned-profile verification succeeds;
- second open observes a positive authenticated-owned proof epoch;
- Dream Stage art still routes and second open installs the live default list;
- full log contains zero `scout-r5-jni-single-draw-enter` events, so no charged draw occurred.

P4 source work started immediately after P3:
- Java gateway commit `c288d049a23b713d93a29f359f5589cd956dfa33` stores a bounded authenticated-owned proof record, requires that proof to be <=120s old and EXACTLY match the fresh pre-charge owned snapshot before creating a new paid intent, and publishes a strictly newer proof only after post-draw original-verifier invocation plus a fresh complete authenticated owned snapshot that exactly matches the journaled post-draw profile.
- transport commit `d16966e3868347e4c5587c3bfef18e47e8447582` removes the unavailable Frida verifier object from the BlueStacks direct-JNI 1x gate. It requires a positive pre-charge proof epoch and a strictly newer matching post-draw epoch before reconciliation/native delivery.
- test commit `ed77ee18d0404b69df43a546c6639661e68e80e4` asserts the direct-JNI branch no longer calls `verifiedOriginalFor(...)` and guards the new pre/post proof markers.
- DEX whitelist/workflow commits `0f1ad80134bd58ab8160b6b835716a739567e46f` and `03241d5de6d609d7807a59ab0fb30a75a44da8ba` explicitly whitelist the new internal `AuthenticatedOwnedProof` record rather than weakening the class whitelist.

Green CI:
- P4 transport/core: run `36785353589` SUCCESS at `ed77ee18...`;
- P4 loader/raw-agent: run `36785353710` SUCCESS at `ed77ee18...`;
- corrected isolated gateway DEX: run `36785416988` SUCCESS at `03241d5d...`, artifact ID `11129632427`;
- matching raw-agent/source artifact from run `36785353710`, artifact ID `11129537393`.

IMPORTANT: live charged Scout remains disabled. Do not enable the global banner switch, per-player rollout, or credit the test account yet. Next handoff is to package these green P4 payloads against the exact installed P3 state, install the capability update with the server gate still closed, then explicitly open only the single-player 1x pilot for the first charged test. 11x remains disabled.

## DEVICE PASS — M8-R5 P3 AUTHENTICATED PROOF (2026-10-01 SGT)

Real-device P3 log `SAOMD-M8-R5-P3-20261001-061734.log` passes the read-only acceptance gate.

Observed:
- direct JNI draw methods ready on both Scout opens;
- first Scout open reports `scout-r5-authenticated-owned-proof-epoch-zero`;
- original verifier probe starts and exact v0.5a owned-profile verification succeeds;
- second Scout open reports `scout-r5-authenticated-owned-proof-epoch-observed`;
- Dream Stage artwork routes on both opens;
- second open hits the cache and installs the live server default list;
- `scout-r5-jni-single-draw-enter` occurs zero times, so P3 performed no charged draw.

P3 is therefore complete. Next milestone is P4: one controlled 1x draw behind the existing global + per-player rollout, using the direct native-visible authenticated proof instead of the unavailable Frida Java bridge. 11x remains disabled until the later validation stage.

## CURRENT — M8-R5 P3 FIX1 POWERSHELL HANDOFF (2026-10-01 SGT)

The first P3 installer/collector package had a Windows PowerShell automatic-variable collision: local `$pid` resolves case-insensitively to reserved read-only `$PID`, so installation stopped before any device change. The collector had the same latent collision. No P3 installation occurred from that failed run.

Fix1 renames installer/collector process-state variable to `$gamePid` and installer argument string to `$installArgs`. P3 DEX/agent payloads are unchanged:
- classes2.dex `6738033c828c21f8199672863de207dbdf5677438397fc349277f7531c7277dc`
- raw agent `b71861a8c92c02ef1b72dd04c3d152724f19cb11fe6a756d33e41a208ac0d5d5`

Fix1 package SHA256:
- `SAOMD-M8-R5-P3-Authenticated-Proof-Fix1.zip` = `d76d27121c1279dfb937f67ad5e8bca1487872bbaa38b75d7040445f6b266ecd`.

If the user already successfully ran Prepare from the first package, they may replace only the installer/collector scripts in that same folder and reuse the existing `prepared` candidates; no need to rebuild them. P3 remains read-only and charged Scout remains disabled.

## CURRENT — CORRECTED M8-R5 P3 HANDOFF READY FOR 5595 (2026-10-01 SGT)

Corrected P3 source/tests are green. Latest raw-loader/Gadget regression run 36782963617 is SUCCESS. Corrected gateway DEX compile run 36782745802 is SUCCESS; corrected raw-agent/Gadget artifact run 36782759611 is SUCCESS.

Reviewed P3 payload hashes:
- classes2.dex `6738033c828c21f8199672863de207dbdf5677438397fc349277f7531c7277dc`;
- raw M8 agent `b71861a8c92c02ef1b72dd04c3d152724f19cb11fe6a756d33e41a208ac0d5d5`.

Conversation handoff `SAOMD-M8-R5-P3-Authenticated-Proof.zip` SHA256 `6c5c11cf7d34f9d4fa265e9fb954d37759c857eba413845db505e3b4a6bb751b` contains a fail-closed local prepare/re-sign step, separate ReviewOnly/Apply installer, and read-only collector. It requires the exact installed P2 BASE `337c2ec3bc35f25ff60d8e0c54faaf7847d6c0e7aa2ee9c725fc5bd1e160b1d5` + P2 ARM64 `e71336cf0cdac8ea0415b8e6cbd24032d408fa19f175b8326de00de6c64d3cfb` and pinned signing certificate before any install is possible.

P3 remains READ ONLY. Do not credit diamonds or press 1x/11x. Device acceptance requires first-open zero proof epoch, original verifier probe + exact v0.5a success, second-open authenticated-owned proof epoch observed, and zero single-draw-enter events.

## CURRENT — M8-R5 P3 SAFETY CORRECTED BEFORE DEVICE INSTALL (2026-10-01 SGT)

Source review caught one important issue before P3 touched the emulator: the first P3 draft incremented its proof epoch after original `SaomdStandaloneProfile.readOnlySync(...)` returned. The audited signed v0.5a DEX establishes that `readOnlySync` RETURNS VOID and the original verifier can absorb failures internally, so a normal return alone is NOT verifier-success proof. No P3 build using that unsafe assumption has been installed.

Corrected P3 keeps the read-only original verifier probe but advances a native-visible process epoch only after the probe is followed by a fresh COMPLETE same-account authenticated `/v1/owned-profile` validation using the existing private installation credential and public registration receipt. The new epoch is `AUTHENTICATED_OWNED_PROOF_EPOCH`, exposed through direct JNI as `authenticatedOwnedProofEpochFromNative():int`. This proof does not expose the bearer, write wallet/journal/native save, or claim that a void method return proves the original verifier succeeded.

P1/P2 device evidence separately already proves the exact original v0.5a verifier itself really runs successfully after the direct-JNI probe. P3 therefore stops spending device iterations on fragile liblog interception.

Corrected P3 expected READ-ONLY markers:
- first Scout open: `scout-r5-authenticated-owned-proof-epoch-zero`, then `scout-r5-original-verifier-probe-started`;
- after the background probe + authenticated owned-profile validation completes, the exact original `SAOMD_PROFILE v0.5a owned-profile-verified ...` line should still appear;
- second Scout open: `scout-r5-authenticated-owned-proof-epoch-observed`.

Charged Scout remains server-disabled. Do NOT credit 10,000 diamonds and do NOT press 1x/11x during P3. Only after this corrected epoch is device-proven should the direct-JNI 1x charge gate be rewritten to use the authenticated proof instead of the unavailable Frida Java bridge.

## CURRENT — M8-R5 P2 CONFIRMS VERIFIER RUN; P3 REPLACES FRAGILE LOG HOOK WITH DIRECT PROOF EPOCH (2026-10-01 SGT)

P2 device evidence again proves the exact original v0.5a verifier runs successfully after the direct-JNI probe starts. On first Scout open the runtime reports `scout-r5-original-verifier-log-observer-armed`, `scout-r5-original-verifier-probe-started`, then the original `SAOMD_PROFILE` success `v0.5a owned-profile-verified inventoryCount=1 partyCount=1 native-save-unchanged`. The second Scout open repeats the probe and retains the proven live-catalogue/art path.

The custom liblog proof marker still did not fire in P2 even though the original verifier success line is present. Therefore do not spend further device iterations on liblog interception. P3 replaces that diagnostic with a deterministic Java-side process-local proof epoch:
- `ORIGINAL_VERIFIER_PROOF_EPOCH` increments only after `refreshOriginalV05aVerifier(app)` returns successfully;
- `originalVerifierProofEpochFromNative():int` exposes that counter without network, credential, wallet, or journal mutation;
- the original Scout/Cocos callback reads the epoch through the already-proven direct JNI path;
- first Scout open should report `scout-r5-original-verifier-proof-epoch-zero`, start the async verifier, and remain read-only;
- second Scout open should report `scout-r5-original-verifier-proof-epoch-observed` before starting the next read-only verifier probe.

P3 remains a read-only proof build. Global `personal-client555.registered_live_draw_enabled` and every per-player rollout must remain disabled; do not credit the test account to 10,000 and do not press draw buttons during P3.

P3 source commits:
- `5a503f4869de01fed331c4fbdedb6e6aaa3c741f` successful verifier increments a Java proof epoch;
- `45edf70ff1f08ac9c91e57b9da3bc2c82485eb0b` direct JNI reads the epoch;
- `4d6535fa64079788a3b11738ec993d1dc4952a0b`, `7d7ae326746034a297a47c38e945ff100110fb93`, `86d945723466ac06f4c5b6e02b88e1fdf7851af3` update DEX/source/raw-loader guards.

Green build evidence for P3:
- gateway DEX compile run 36778577601: SUCCESS;
- raw-agent/Gadget smoke run 36778601565: SUCCESS;
- Scout core/source tests at the P3 transport/source commits: SUCCESS.

Only after real-device P3 shows `scout-r5-original-verifier-proof-epoch-observed` should the charged 1x path be rewritten to require this direct proof epoch and then separately tested behind the existing per-player server gate.

## CURRENT — M8-R5 P1 DEVICE PROOF SUCCESS; P2 LIBLOG RESOLVER PROBE READY (2026-10-01 SGT)

P1 real-device evidence:
- direct JNI Scout methods resolved: `scout-r5-jni-draw-methods-ready`;
- verifier log observer armed;
- read-only original verifier probe started;
- the exact original v0.5a success line appeared ~0.7 seconds later: `v0.5a owned-profile-verified inventoryCount=1 partyCount=1 native-save-unchanged`;
- Dream Stage artwork still routed;
- no `scout-r5-jni-single-draw-enter` occurred, so P1 did not charge or draw.

The custom `scout-r5-original-verifier-log-proof` marker did NOT emit even though the exact original verifier success line followed the probe. Therefore the original verifier itself is proven working, while the first native log-observer resolver did not intercept the actual liblog path.

P2 is a minimal READ-ONLY ARM64-only diagnostic. It changes the verifier log-hook resolver to resolve the same existing Android log functions directly from `liblog.so` first, with global export lookup as fallback. Java/BASE remains P1 and no draw logic, wallet logic, server gate, or database balance changes are included.

P2 required installed state:
- BASE `337c2ec3bc35f25ff60d8e0c54faaf7847d6c0e7aa2ee9c725fc5bd1e160b1d5`
- P1 ARM64 `b6225a71ef5c69d6070040518663de919a3bfab4ab6ea6f75212e1af4d3c4f4a`

P2 candidate:
- BASE unchanged
- ARM64 `e71336cf0cdac8ea0415b8e6cbd24032d408fa19f175b8326de00de6c64d3cfb`
- raw agent `92038755fefe1e91c3867ae12e939303342ed0d96aa8e837791387c0e71bb9fa`
- signing certificate unchanged
- payload diff from P1 ARM64 excluding signatures: exactly `lib/arm64-v8a/libsaomd_boot.js.so`

P2 source head `ba1677ab5f21810f35643e069b438cb71b1ea387` CI:
- Scout core run 36776613324 SUCCESS
- raw-agent/Gadget run 36776613330 SUCCESS
- backend/converter run 36776613327 SUCCESS

Charged Scout remains server-disabled. Do NOT credit 10,000 diamonds or enable either global/per-player rollout until P2 device evidence is reviewed.

## CURRENT — M8-R5 P0 DEVICE PASS; P1 READ-ONLY ORIGINAL-VERIFIER LOG PROOF BUILT (2026-10-01 SGT)

P0 is now device-verified on BlueStacks build555. The uploaded runtime evidence proves:
- original Scout native hooks armed and Dream Stage artwork routing remained intact;
- direct JNI resolved the R5 draw/claim/ACK gateway methods on BOTH Scout opens (`scout-r5-jni-draw-methods-ready`);
- first Scout open safely missed the preview cache and started the Java read-only refresh;
- second Scout open hit the cache, validated the authenticated preview, marked the gateway ready and delivered the live default list;
- no `scout-r5-jni-single-draw-enter` occurred during P0, so the capability probe performed no draw;
- the original installed v0.5a profile verifier still emitted its exact success log;
- the optional Frida Java verifier bridge remained unavailable (`unavailable-k1-retained`), so the current direct-JNI charged path MUST NOT be enabled yet because its pre/post proof still expects that bridge.

The next step is P1, still READ ONLY. P1 adds a native liblog observer for the exact original v0.5a owned-profile success message and a direct-JNI Java method that runs that original verifier on a dedicated background probe thread. P1 proves that the original verifier can be triggered and independently observed without Frida Java.available. Charged-draw rollout remains disabled and the test account remains uncredited.

P1 source adds deterministic markers:
- `scout-r5-original-verifier-log-observer-armed`
- `scout-r5-original-verifier-probe-started`
- `scout-r5-original-verifier-log-proof`

P1 green build evidence currently available:
- Scout core/source tests: SUCCESS at commit `11b538d4ccc3037040756df9245a1bfa589c5dae`;
- raw-agent/Gadget smoke: run 36766379342 SUCCESS;
- gateway DEX compile/contract: run 36766379395 SUCCESS.

P1 is NOT a draw test. Do not credit diamonds or enable the global/per-player Scout rollout until the device log shows a new `scout-r5-original-verifier-log-proof` after `scout-r5-original-verifier-probe-started`.

## CURRENT — M8-R5 P0 READ-ONLY DIRECT-JNI DRAW CAPABILITY CANDIDATE READY (2026-10-01 SGT)

R4.5 remains the last device-verified gameplay state. Dream Stage catalogue + artwork are working. The next install is deliberately a READ-ONLY R5 capability probe before any charged draw is enabled.

Backend preparation is complete and still fails closed:
- migration `20261001024500_registered_scout_pilot_rollout.sql` is applied live;
- `saomd-api` version 18 is deployed;
- default banner `personal-client555` still has `registered_live_draw_enabled=false`;
- there are currently zero enabled per-player rollout rows;
- current registered test account has NOT been credited to 10,000 yet;
- the Edge API now requires BOTH the global banner capability and a per-player `registered_scout_rollout` row, and first-pilot `max_count=1` blocks 11x before any debit.

R5 client source adds narrow direct-JNI entrypoints because the actual BlueStacks build proved Frida's Java bridge unavailable:
- Java `confirmedDrawFromNative(int,String)`
- Java `claimNativeDeliveryFromNative(String)`
- Java `acknowledgeVerifiedNativeReadbackFromNative(String,String)`
- native transport direct-JNI lookup/call path and fixed diagnostics
- first direct-JNI charged path is hard-limited to count=1

Green CI used for the P0 candidate:
- Scout core: run 36763809309 SUCCESS
- raw-agent/Gadget smoke: run 36763809472 SUCCESS
- gateway DEX compile/contract: run 36763658098 SUCCESS
- backend/Edge integration: run 36763809365 SUCCESS

M8-R5 P0 private candidate hashes:
- predecessor R4.5 BASE: `0817e0675d3729cb69e77997f5a245718302910537cca898785a24de6a517110`
- predecessor R4.5 ARM64: `86bf0699bbb5d8e2f130c2dc89ecc99f996554fbcbf8f97a97e8c0a80c87b267`
- R5 P0 BASE: `85ba63a8ff591ea31cd6bd4b0cd97f3640fb85e3bfef71aa7348939cdafc72e9`
- R5 P0 ARM64: `2ee2368d0be4743f315867a6c6f99c4b51690076f7483bfd8d84fa6b5c110d82`
- gateway classes2.dex: `4e96de81f07003aade945c965e026f846b6996e5b793d9d09b74ac84767cedb5`
- raw agent: `9ba344fbb9c7e8552fcde27284a2b0ec9a666f449f97cfbf049f7e34297b063b`
- signing certificate unchanged: `1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`

Payload diff was independently checked:
- BASE differs from R4.5 only at `classes2.dex`
- ARM64 differs from R4.5 only at `lib/arm64-v8a/libsaomd_boot.js.so`

P0 device procedure:
1. exact R4.5 preflight + Dream Stage hash check;
2. one inherited PackageManager BASE+ARM64 session;
3. open Scout menu twice WITHOUT pressing 1x/11x;
4. require `scout-r5-jni-draw-methods-ready`;
5. also confirm R4.4 live catalogue and R4.5 artwork remain intact.

Only after that real-device proof should the current registered test account be credited to 10,000 and the global + per-player single-draw gates be enabled.


## CURRENT — M8-R4.5 DREAM STAGE BANNER ARTWORK VERIFIED ON DEVICE (2026-10-01 SGT)

M8-R4.5 is now fully device-verified for the default Scout presentation. The original SAOMD Scout screen renders the Dream Stage Collaboration artwork correctly for client banner ID 555001 while retaining the live backend-delivered banner metadata and original 25/275 Scout buttons.

Verified device state:
- BASE unchanged from R4.4/R4.5: `0817e0675d3729cb69e77997f5a245718302910537cca898785a24de6a517110`
- installed R4.5 ARM64: `86bf0699bbb5d8e2f130c2dc89ecc99f996554fbcbf8f97a97e8c0a80c87b267`
- Dream Stage JPEG SHA256: `190c0bd538c4072d7954637730f81b65ed4d830e09fee7e277d1d72d6f3f3f71`
- exact nine split names preserved
- original Scout UI visually confirmed with the Dream Stage artwork shown
- no uninstall, Clear Storage, paid draw, or diamond mutation was required

This closes the M8-R4.5 visual-art regression. The working architecture is now:
authenticated backend catalogue -> Java-side cached readonly preview -> direct JNI -> original Scout list -> native artwork resolver -> local Dream Stage JPEG.

Current artwork delivery is still local-file based. The database supplies the banner identity/art key; the actual JPEG is already present under the app external-files folder. Future M9 content/update work should move normal banner image delivery to the restored in-game content updater so new banner metadata/art revisions can be server-driven without APK replacement.

Next milestone remains M8-R5 controlled real 1x Scout draw, only after setting the current test account (not global defaults) to 10,000 diamonds and preserving the existing journal/native-readback safety design.


## CURRENT — M8-R4.5 RECOVERED SUCCESSFULLY; DREAM STAGE ARTWORK DEVICE VALIDATION NEXT (2026-10-01 SGT)

The separate manual PackageManager recovery succeeded after the original R4.5 adb install-multiple write failure.

Verified final package state:
- unchanged R4.4/R4.5 BASE: `0817e0675d3729cb69e77997f5a245718302910537cca898785a24de6a517110`
- exact installed M8-R4.5 ARM64: `86bf0699bbb5d8e2f130c2dc89ecc99f996554fbcbf8f97a97e8c0a80c87b267`
- unchanged signing certificate
- exact nine split names preserved
- no uninstall, no Clear Storage, no BASE replacement
- recovery used ONE explicit PackageManager inherit session; do NOT rerun it

The Dream Stage artwork had already been restored and round-trip hash verified at:
`/sdcard/Android/data/com.bandainamcoent.saomdeu/files/personal-scout/dream_stage_default.jpg`
SHA256 `190c0bd538c4072d7954637730f81b65ed4d830e09fee7e277d1d72d6f3f3f71`.

Next device validation:
1. run `Collect-SAOMD-M8-R4.5-Art.ps1` while SAOMD is closed;
2. launch fresh -> Town -> Scout -> wait 10-15 seconds;
3. return to Town -> open Scout one more time;
4. verify live R4.4 markers plus artwork routing:
   - `scout-r44-cache-hit`
   - `scout-r44-cached-preview-verified`
   - `scout-r4-live-default-list-delivered`
   - `scout-preview-banner-file`
   - `scout-preview-banner-image-routed`

If `scout-preview-banner-file` reports available but no `scout-preview-banner-image-routed`, investigate native resolver/caller matching. If routing succeeds but the board remains blank, investigate texture/UI load after native path substitution rather than backend/JNI transport.

Paid draws remain disabled and diamond balance must remain unchanged during R4.5 artwork validation.


## CURRENT — R4.5 MANUAL RECOVERY WRAPPER FIXED AGAIN; PRIOR ARGUMENTLIST FAILURE WAS PRE-MUTATION (2026-10-01 SGT)

The first manual-session recovery archive still accidentally contained the old PowerShell helper signature `RunAdb([string[]]$Args,...)` and `Start-Process -ArgumentList $Args`. On Windows PowerShell, `$args` is an automatic variable (case-insensitive), so the read-only preflight failed with an invalid/null `ArgumentList` before any recovery attempt marker or PackageManager session was created.

A corrected ArgFix2 wrapper has now been rebuilt and post-package inspected. It:
- uses `$AdbArgs`, never `$Args`;
- uses named parameters at every RunAdb call site;
- invokes adb via the PowerShell call operator with splatting instead of `Start-Process -ArgumentList`;
- temporarily lowers `ErrorActionPreference` only around native adb execution so normal adb stderr cannot become a terminating `NativeCommandError`;
- still captures stdout/stderr separately and preserves `$LASTEXITCODE`;
- keeps the same exact signed R4.5 ARM64 APK SHA256 `86bf0699bbb5d8e2f130c2dc89ecc99f996554fbcbf8f97a97e8c0a80c87b267`;
- keeps the same Dream Stage JPEG SHA256 `190c0bd538c4072d7954637730f81b65ed4d830e09fee7e277d1d72d6f3f3f71`.

The installed game state remains the verified R4.4 ARM64 until the corrected manual PackageManager session recovery is explicitly completed. Do not rerun either the original R4.5 installer or the first broken recovery wrapper.


## CURRENT — R4.5 MANUAL-SESSION RECOVERY WRAPPER FIXED BEFORE SESSION CREATION (2026-10-01 SGT)

The first manual-session recovery wrapper stopped during its read-only preflight with:
`Cannot validate argument on parameter 'ArgumentList' ... collection contains a null value`.

Root cause was the helper parameter name `$Args`, which collides case-insensitively with PowerShell's automatic `$args` variable. As a result, `Start-Process -ArgumentList` received an invalid/null list during ADB pull. This happened before the recovery attempt marker and before any `pm install-create` session, so no package-manager recovery attempt was consumed.

A corrected recovery wrapper now uses `$AdbArgs` and explicitly rejects empty/null ADB argument lists before `Start-Process`. The R4.5 APK and Dream Stage JPEG remain byte-identical:
- R4.5 ARM64 SHA256: `86bf0699bbb5d8e2f130c2dc89ecc99f996554fbcbf8f97a97e8c0a80c87b267`
- Dream Stage SHA256: `190c0bd538c4072d7954637730f81b65ed4d830e09fee7e277d1d72d6f3f3f71`

Use the corrected manual-session recovery package and run `-ReviewOnly` again before any Apply. Exact R4.4 must still be verified before the one manual PackageManager session is authorized.


## CURRENT — R4.5 FIRST APK ATTEMPT FAILED BEFORE REPLACEMENT; EXACT R4.4 STILL INSTALLED (2026-10-01 SGT)

The first M8-R4.5 artwork-fix Apply successfully restored and round-trip verified the Dream Stage JPEG at:
`/sdcard/Android/data/com.bandainamcoent.saomdeu/files/personal-scout/dream_stage_default.jpg`
SHA256 `190c0bd538c4072d7954637730f81b65ed4d830e09fee7e277d1d72d6f3f3f71`.

The subsequent inherited ARM64 APK update did NOT replace R4.4. ADB stderr was:
`adb: failed to write "...\\saomd-r45-nonstream\\r45.apk"`
and stdout was empty. A separate read-only pull/hash of the actually installed ARM64 split confirmed exact R4.4 remains:
`22e2c86c90c9453f7d2baca3038ce550ada6e9b721ec89e1d1ab74517c73c9bc`.

Therefore:
- do NOT rerun the original R4.5 Apply;
- do NOT delete its attempt marker;
- the game package remains on the verified R4.4 BASE + ARM64 state;
- the Dream Stage external artwork file is already correctly installed;
- use a distinct recovery installer that bypasses `adb install-multiple` host-side write handling, stages the exact same signed R4.5 ARM64 APK to `/data/local/tmp`, verifies the staged bytes, then uses one explicit PackageManager inherit session (`pm install-create` -> `pm install-write` -> `pm install-commit`) and post-verifies the exact installed hash and nine split names.

No paid draw, diamond mutation, BASE replacement, uninstall, or Clear Storage is involved.


## CURRENT — M8-R4.4 BACKEND/JNI SUCCESS; R4.5 RESTORES PREVIOUSLY WORKING DREAM STAGE ART ROUTE (2026-10-01 SGT)

R4.4 device evidence proves the authenticated live catalogue path is complete: first open cache miss starts the Java read-only refresh; second open reports `scout-r44-cache-hit`, `scout-r44-cached-preview-verified`, `scout-gateway-ready-on-menu-open` and `scout-r4-live-default-list-delivered`. The Scout board nevertheless remains visually blank.

Root cause: the standalone M8 raw build had migrated the live catalogue but omitted the separate native banner artwork resolver that the earlier Live Scout v3.x path used successfully. The previously working route did both:
- copy `assets/dream_stage_default.jpg` to `/sdcard/Android/data/com.bandainamcoent.saomdeu/files/personal-scout/dream_stage_default.jpg`;
- set `SAOMDDreamStageImage` and install `SAOMDHistoricalBannerImages`, whose verified hook at `0xfbc710` replaces the image path only for default banner ID 555001 at original Scout callers `0x115d994` / `0x115e0c0`.

M8-R4.5 restores that exact proven path while leaving the R4.4 BASE/JNI/backend transport unchanged. The image itself is copied as content and SHA-verified; only the ARM64 startup agent changes in the APK.

R4.5 source/tests:
- `7570bd8591afc59eec8dc08c4bbb1dae33ec1c51` — include the proven Dream Stage artwork resolver in the M8 raw agent.
- `ba2dcc59c292c84ecc113741cdaa90cfd016d4f2` — raw-loader coverage.
- `4871f534200dd89a8f07ea971eb8064fc1e0d8f5` — include exact artwork in CI artifact.
- `d3beb7195db0545aa1ae38bfecd3601a4652067c` — mirror artwork routing events to standalone M8 diagnostics.
- M8 raw-loader CI run `36758214971`: PASS.

Pinned R4.5 package:
- required R4.4 BASE: `0817e0675d3729cb69e77997f5a245718302910537cca898785a24de6a517110`
- required R4.4 ARM64: `22e2c86c90c9453f7d2baca3038ce550ada6e9b721ec89e1d1ab74517c73c9bc`
- R4.5 ARM64: `86bf0699bbb5d8e2f130c2dc89ecc99f996554fbcbf8f97a97e8c0a80c87b267`
- raw agent: `69b2d68aa33219c59bd566814d160fea938b07015fae01cf696eaf2a9768efd6`
- Dream Stage JPEG: `190c0bd538c4072d7954637730f81b65ed4d830e09fee7e277d1d72d6f3f3f71`
- certificate unchanged: `1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`
- outside signature metadata, only `lib/arm64-v8a/libsaomd_boot.js.so` differs from R4.4.
- paid draws and diamond mutation remain disabled.

R4.5 success target after the R4.4 cache hit/live list delivery is `scout-preview-banner-file` followed by `scout-preview-banner-image-routed`, plus visual Dream Stage art on banner ID 555001. If `scout-preview-banner-image-failed` appears, inspect image availability/path before changing any native offsets.


## CURRENT — M8-R4.4 LIVE SCOUT CATALOGUE PATH VERIFIED ON DEVICE (2026-10-01 SGT)

M8-R4.4 succeeded on the real BlueStacks ARM64 device. The first Scout open behaved exactly as designed for an empty Java-side cache:
- `scout-r44-cache-prime-unavailable` at early boot (the startup prime could not run before Scout/JNI context was ready)
- first Scout open: `scout-r44-jni-cache-path-enter` -> `scout-r44-cache-miss` -> `scout-r44-cache-refresh-started`
- safe local placeholder retained while the Java background worker fetched the authenticated read-only preview

On the second Scout open, the live cached preview path completed:
- `scout-r44-jni-cache-path-enter`
- `scout-r44-cache-hit`
- `scout-r44-cache-refresh-started`
- `scout-r44-cached-preview-verified`
- `scout-gateway-ready-on-menu-open`
- `scout-r4-live-default-list-delivered`

This is the first Android device proof that the in-game Scout screen can receive the authenticated backend catalogue/profile through the standalone architecture without the PC bridge and without Frida's Java bridge. The installation bearer remained Java-side; the native Scout callback consumed only bounded cached preview JSON through direct JNI. No paid draw, backend write, or diamond mutation occurred.

M8-R4 read-only live-catalogue integration is now complete. If the visible Scout board/banner art still appears blank after `scout-r4-live-default-list-delivered`, treat that as a separate native/UI artwork/list-item rendering issue rather than a backend/JNI transport failure.

Next milestone: M8-R5 controlled real 1x Scout draw. Before enabling draw testing, set only the current test account's backend diamond balance to 10,000 (do not change the global/default starting balance), then verify 25-diamond single draw, dynamic owned-character insertion/persistence, duplicate behavior, and native readback/ACK safety. Paid draws remain disabled until the R5 build explicitly enables the controlled test path.


## CURRENT — M8-R4.3 DIRECT JNI PROOF PASSED; M8-R4.4 JNI-CACHED LIVE SCOUT CANDIDATE BUILT (2026-10-01 SGT)

Actual Android R4.3 evidence from `SAOMD-M8-Early-Boot-20261001-013330.log` proves the direct JNI route is viable on pinned BlueStacks 5595 even though Frida Java.available remains false. On the original Scout/Cocos thread the trace reached:
- `scout-r43-jni-getcreatedvms-found`
- `scout-r43-jni-vm-found`
- `scout-r43-jni-env-ready`
- `scout-r43-jni-gateway-class-found`
then retained the safe R4 placeholder because R4.3 was intentionally probe-only.

This removes the uncertainty from R4/R4.1/R4.2: the Java VM and the private `SaomdStandaloneScoutGateway` are reachable from native ARM64 through direct JNI. The missing piece was specifically Frida's Java bridge, not ART/JNI or the app gateway class.

M8-R4.4 architecture now avoids the broken Frida Java bridge for read-only catalogue loading:
- BASE classes2 gateway adds `refreshPreviewCacheAsync()`, `cachedPreview()`, and `cachedPreviewAgeMs()`;
- the existing Java Scout worker owns all HTTPS and AndroidKeyStore credential access;
- ARM64 directly uses the proven current-thread JNIEnv only for bounded no-argument cache methods;
- the original Scout GL callback reads already-cached preview JSON synchronously, validates it with the existing strict catalogue/profile contract, and never performs HTTPS itself;
- every Scout open starts a background read-only cache refresh;
- startup attempts an early cache prime; if the first Scout open still misses, the safe placeholder remains and a second open after the refresh can consume the cache;
- paid draws and diamond mutation remain disabled.

Source commits:
- `0893c26646a6a772f9fb3c8435caf54872fb7532` initial Java cache methods.
- `e05bcd16ac2081aaea28cd3293dbffc7f378ec72` classes2 DEX contract.
- `cf34ca53be625605d3f2543d28f3768264b4ca69` direct JNI cached preview transport.
- `0bd4e4d0982d70ba24f59f1e3a903d2d5befa9c3` early cache prime.
- `d1c3c1a346c695faec2e11ea0ac5482f93a7d555` reuse existing ScoutNetworkTask for cache worker.
- `4adc4529d0f3c30ae1cc9139b89a4ac6ac037c5e` Java-capable fallback.
- `f3a040f769db6c2aa3e182276c7afee6742ac817` deterministic JNI exception clearing.
- tests: `2461436f4539dd9034f64c39000585ecb1e876c0`, `d371439b3a3517d2235db136f73c88d43fcc939b`, `684b024293ec63a3ff5e4e3d1522dc91b423c03f`, `3bd7ba479524b73011bf1272254716a1c9676487`.

CI:
- gateway classes2 compile run `36753377965`: PASS, classes2 SHA256 `029a286358d4355d32489b745fa135f538a9715910c36b769368e309c268c9c2`.
- latest raw-loader run `36753893344`: PASS.
- latest Scout-first core run `36753893357`: PASS.

R4.4 signed candidates:
- required installed predecessor BASE: `4eac352ff5922128a8ba80c9c1a4b5550903a894da5fb7615f0da7e54bf98987`
- required installed R4.3 ARM64: `0fbfb438fd22492976c26a0aaaca512b558c8f772337172d580ae2f0d32541e0`
- new signed R4.4 BASE: `0817e0675d3729cb69e77997f5a245718302910537cca898785a24de6a517110`
- new signed R4.4 ARM64: `22e2c86c90c9453f7d2baca3038ce550ada6e9b721ec89e1d1ab74517c73c9bc`
- raw R4.4 agent SHA256: `568bf74781a5b104b6d75aeb21572c7a2cb6c5b1a10750b63c2ab803995e9bfd`
- signing certificate unchanged: `1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`
- v1/v2/v3 signatures and zipalign verified.
- BASE non-signature comparison: original v0.5a payload remains byte-identical and only `classes2.dex` is added/replaced with the reviewed cache-capable gateway.
- ARM64 non-signature comparison vs R4.3: only `lib/arm64-v8a/libsaomd_boot.js.so` differs.

R4.4 must be installed only as one explicitly approved inherited BASE+ARM64 non-streaming session. No uninstall, Clear Storage, automatic retry or rollback. If installation is uncertain after the attempt marker is written, inspect exact state and do not retry.


## CURRENT — HOST /proc AND run-as BOTH BLOCKED; M8-R4.3 READ-ONLY JNI PROBE BUILT (2026-10-01 SGT)

BlueStacks host-side inspection cannot determine ART/JNI visibility:
- plain ADB shell `cat /proc/<saomd-pid>/maps` => `Permission denied`
- `run-as com.bandainamcoent.saomdeu ...` => `run-as: setegid(AID_PACKAGE_INFO) failed: Operation not permitted`

These are host-shell privilege limits and do NOT prove ART/JNI is absent from the app process. No rooting is required or recommended for this check.

M8-R4.3 is a READ-ONLY in-process JNI viability probe built from the exact installed R4.2 predecessor. It runs only after R4.2 again observes `Java.available === false`. It:
- enumerates in-process modules for `libart.so` and `libandroid_runtime.so`;
- resolves `JNI_GetCreatedJavaVMs` if exported;
- reads the existing JavaVM pointer and calls `GetEnv(JNI_VERSION_1_6)`;
- if the current native thread already has a JNIEnv, performs only a bounded `FindClass("org/cocos2dx/lib/SaomdStandaloneScoutGateway")` check;
- clears any class lookup exception and emits fixed diagnostic event names only.

R4.3 does NOT attach a thread, invoke the gateway, perform HTTP, expose credentials, change BASE, draw, charge diamonds, write backend state, uninstall, or clear app data.

Source / tests:
- runtime: `f4add2191076543be6f660d7f3191c5f35194b06`
- raw-loader coverage: `b6efed3bea9f61661e779dbce01c524b4a53a94a`
- gateway source guard: `33ced8c4d0fe12429ccd235d681858945a9a15fb`
- M8 raw-loader CI run `36750863272`: PASS
- Scout-first core CI run `36750863349`: PASS
- backend/converter CI run `36750864007`: PASS

Pinned package:
- unchanged BASE required: `4eac352ff5922128a8ba80c9c1a4b5550903a894da5fb7615f0da7e54bf98987`
- exact installed R4.2 ARM64 required: `827f937f8423f7c43d73365bd892c339c0b613bd6909de6d0806c3e68354ed76`
- R4.3 raw agent SHA256: `0f377aa82c718a7ba88bd0e20850b412324ea275c84b1b531a7726a8fea4cfa4`
- signed R4.3 ARM64 SHA256: `0fbfb438fd22492976c26a0aaaca512b558c8f772337172d580ae2f0d32541e0`
- same signing certificate: `1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`
- signatures v1/v2/v3 and zipalign verified
- outside signature metadata ONLY `lib/arm64-v8a/libsaomd_boot.js.so` differs from R4.2

Decision after R4.3:
- `jni-getcreatedvms-found -> jni-vm-found -> jni-env-ready -> jni-gateway-class-found`: direct JNI path is viable enough for a separately reviewed integration design.
- `jni-vm-found -> jni-current-thread-not-attached`: consider an explicit reviewed attach/detach design; R4.3 itself does not attach.
- `jni-getcreatedvms-unavailable`: stop direct-JNI exploration and move Scout to BASE-side Java cache/provider architecture.


## CURRENT — M8-R4.2 PROVES FRIDA JAVA BRIDGE UNAVAILABLE ON REAL BLUESTACKS ARM64 PROCESS (2026-10-01 SGT)

The exact R4.2 filtered device trace shows three independent Scout opens with the same sequence:
- `scout-r42-preview-request-enter`
- `scout-r42-nexttick-scheduled`
- `scout-r42-nexttick-enter`
- `scout-r42-java-unavailable`

Observed at 01:10:07, 01:10:42 and 01:10:52 SGT. This is not an early-start timing race: the deferred post-callback turn works repeatedly, but the bundled Frida Java bridge reports `Java.available === false` every time. Therefore another `Java.perform` / `performNow` scheduling variant is not justified.

R4.2 still safely retains the original Scout placeholder and records `scout-r4-live-preview-scheduled` followed by `scout-r4-live-preview-failed-placeholder-retained`; no live GL callback, catalogue verification, charged draw or diamond mutation occurs.

Host-side shell inspection of `/proc/<pid>/maps` on BlueStacks 5595 returned `Permission denied`, so that result cannot be used to infer whether ART/JNI libraries are absent; it is a shell/SELinux visibility limitation. Do not root the emulator merely for this check. A same-app-UID `run-as` read may be attempted if the package is debuggable; otherwise use the in-process read-only JNI probe path.

Next architecture must remove the ARM64 GumJS -> Frida-Java-bridge dependency for Scout. Preferred direction: keep credential/network work entirely on the Android Java side and expose only bounded non-secret preview data to the native Scout callback (for example via a BASE-side app-lifecycle cache/provider or another verified Java/native handoff). Do not expose the installation bearer to GumJS/native logs. Before choosing a direct JNI route, inspect whether the real game process exposes ART/JNI modules to the ARM64 side; if not, use the BASE-side cache/provider route instead. Do not reinstall R4.2.


## CURRENT — M8-R4.2 DEVICE TRACE: POST-CALLBACK DEFERRAL WORKS; EXACT ASYNC JAVA FAILURE STAGE PENDING (2026-10-01 SGT)

R4.2 Android trace is materially further than R4/R4.1:
- `scout-r4-readonly-placeholder-delivered: 3`
- `scout-r4-live-preview-scheduled: 3`
- `scout-r4-live-preview-failed-placeholder-retained: 3`
- prior R4 immediate scheduling markers are all 0
- prior R4.1 direct-Java scheduling markers are all 0
- existing R4 GL callback / verified live list markers are still 0

This proves the R4.2 `Script.nextTick` handoff returned successfully to the Scout controller: `refreshAsync` no longer throws synchronously and the controller records the live preview as scheduled. The failure now happens later on the deferred asynchronous path and calls the safe error callback, which retains the placeholder.

The R4.2 collector package accidentally retained the old static R4.1 counter list, so its printed summary does not show the new `scout-r42-*` stage counters even though the filtered log keeps all `SAOMD_M8_SCOUT` lines. Before designing another APK revision, inspect the exact `scout-r42-*` lines from `SAOMD-M8-Early-Boot-20261001-010933.log` to identify whether the deferred failure is Java availability, Java.perform queue/callback, gateway/activity/receiver setup, or submitAsync acceptance. Do not reinstall R4.2.


## CURRENT — M8-R4.2 INSTALLED; LIVE CATALOGUE DEVICE VALIDATION NEXT (2026-10-01 SGT)

M8-R4.2 has been installed successfully on pinned BlueStacks 5595 using one guarded non-streaming inherited ARM64-only update. The installer verified the unchanged M8 BASE, exact R4.2 ARM64 candidate hash, unchanged signing certificate, and preservation of all nine split APK names. Do NOT rerun Apply.

Installed transition:
- unchanged M8 BASE: `4eac352ff5922128a8ba80c9c1a4b5550903a894da5fb7615f0da7e54bf98987`
- required predecessor M8-R4.1 ARM64: `c527a6bda4ca05649001274b369d0c2711d7cf0aa4dc9744f5960bd0cf719612`
- installed M8-R4.2 ARM64: `827f937f8423f7c43d73365bd892c339c0b613bd6909de6d0806c3e68354ed76`
- certificate SHA256: `1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`

Next evidence: run the R4.2 early-boot collector while SAOMD is closed, launch fresh, reach Town, open Scout once and leave it visible for at least 15 seconds. The first success boundary is `scout-r42-nexttick-scheduled` -> `scout-r42-nexttick-enter` -> `scout-r42-java-available` -> `scout-r42-java-perform-queued` -> `scout-r42-java-perform-callback-enter`; full milestone success additionally reaches gateway/activity/receiver readiness, `scout-r42-java-preview-worker-accepted`, then the existing R4 original-GL callback, verified live preview and `scout-r4-live-default-list-delivered`. Paid draws remain disabled and diamond balance must remain unchanged.


## CURRENT — M8-R4.1 DEVICE RESULT; R4.2 POST-CALLBACK JAVA DEFERRAL BUILT (2026-10-01 SGT)

M8-R4.1 Android evidence narrows the live-catalogue failure further. The proven local Scout shell still renders, but every live-preview attempt stops before `Java.perform` can even queue:

- `scout-r4-readonly-placeholder-delivered: 3`
- `scout-r41-java-preview-queue-enter: 3`
- `scout-r41-java-perform-queued: 0`
- `scout-r41-java-perform-callback-enter: 0`
- `scout-r41-gateway-class-found: 0`
- `scout-r41-java-perform-queue-failed: 3`

Therefore the current blocker is not Supabase, the Java gateway class, Activity lookup, or the Java HTTPS worker itself: R4.1 fails before any of those stages. The device is rejecting immediate frida-java-bridge access while still inside the intercepted original native Scout callback.

M8-R4.2 source now defers ALL Java bridge access with `Script.nextTick` so the native Cocos Scout callback returns first. Only on the next Frida event-loop turn does it check `Java.available`, call `Java.perform`, resolve the app gateway/Activity, create the receiver and ask Java to schedule the background HTTPS worker. Paid draws remain disabled; this is still read-only catalogue validation.

Source/test commits:
- `197f741b9859b0193cf68538407fa65a1c0bdb55` — R4.2 post-native-callback Java deferral.
- `f5d215e790803baad26f791983fcfdfb8deb46c0` — transport mock coverage.
- `383b38a9ceb96b114ab81d66da81f14785a4c23b` — source guard coverage.
- `34ba68970e43fad7a57d0c063cd66c57cbce9cd0` — raw-loader R4.2 coverage.

CI:
- Scout-first core run `36748063168`: PASS.
- M8 raw-loader run `36748081363`: PASS.

Built private R4.2 ARM64 candidate:
- required unchanged BASE: `4eac352ff5922128a8ba80c9c1a4b5550903a894da5fb7615f0da7e54bf98987`
- required installed R4.1 ARM64 predecessor: `c527a6bda4ca05649001274b369d0c2711d7cf0aa4dc9744f5960bd0cf719612`
- R4.2 raw agent SHA256: `0e82acb88b5e33d09d941782215867ae38ee2750e7606ea88c6bb50464fbddda`
- signed R4.2 ARM64 SHA256: `827f937f8423f7c43d73365bd892c339c0b613bd6909de6d0806c3e68354ed76`
- signing certificate unchanged: `1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`
- zipalign + APK signatures v1/v2/v3 verified
- outside signature metadata, ONLY `lib/arm64-v8a/libsaomd_boot.js.so` differs from R4.1

R4.2 success path should progress through `scout-r42-nexttick-scheduled`, `scout-r42-nexttick-enter`, `scout-r42-java-available`, `scout-r42-java-perform-queued`, `scout-r42-java-perform-callback-enter`, gateway/activity/receiver readiness, worker acceptance, then the existing R4 GL callback + verified live list markers.


## CURRENT — M8-R4.1 JAVA-DEFERRED LIVE CATALOGUE FIX BUILT (2026-10-01 SGT)

Actual R4 Android evidence: the original Scout UI remains healthy and the safe read-only placeholder renders, but the live Java worker is not accepted. Collector counts: `scout-r4-readonly-placeholder-delivered=2`, `scout-r4-java-preview-schedule-enter=2`, `scout-r4-java-preview-scheduled=0`, `scout-r4-java-preview-gl-callback-enter=0`, `scout-r4-java-preview-verified=0`, `scout-r4-live-default-list-delivered=0`, `scout-r4-java-preview-schedule-failed=2`. Therefore no live catalogue response reached original GL and no paid action occurred; the visible screen is still the proven local shell.

R4.1 keeps the working R4 native Scout/list path and changes ONLY asynchronous Java setup: `requestAsync` now reserves the request then enters Android through deferred `Java.perform(...)` instead of requiring immediate `Java.performNow(...)` attachment from the original Cocos/native Scout callback. It adds stage diagnostics for Java callback entry, gateway lookup, Activity readiness, receiver creation, submitAsync refusal/throw, worker acceptance, and setup failure. The Java gateway still owns HTTPS on its dedicated worker and successful completion still returns through the pinned original `Cocos2dxHelper.runOnGLThread(Runnable)` path.

Source/test commits:
- `5690fea33a563730c878ae74a5c48a98744eb983` — deferred Java.perform transport + R4.1 stage diagnostics.
- `d231102638a58d9a46f8a926ea6b8fd416454531`, `851cb141ccc23a984dee12ad195b1f12c325f4be`, `ea78f3216f612f84da355531d9066213b139c2d3`, `582e5fe24b857aacf6b2b4d1bad52affe7668968` — source guard/mock/raw-loader coverage corrections.
- Scout-first core CI run `36745965475`: PASS.
- M8 raw-loader CI run `36745965670`: PASS.
- Exact generated R4.1 raw agent SHA256: `3a1517c006de5e3e8dd5051c9aa1af431fa85d67f98acab972e114a1a9072c47`.

Private R4.1 Android candidate is built from the exact R4 ARM64 by changing only `lib/arm64-v8a/libsaomd_boot.js.so` outside signing metadata. Other non-signature payload members are byte-identical to R4. Signed with the same pinned debug certificate; zipalign and v1/v2/v3 verification PASS.
- unchanged BASE required: `4eac352ff5922128a8ba80c9c1a4b5550903a894da5fb7615f0da7e54bf98987`
- exact installed R4 ARM64 required: `7f9ee2f53cb5759eb0e9833e678613b6d3bfab7e681bf235778f5c5630ddafc4`
- R4.1 ARM64 candidate: `c527a6bda4ca05649001274b369d0c2711d7cf0aa4dc9744f5960bd0cf719612`
- package ZIP SHA256: `14675b70981bb0f5081b53db8c35607305c94ed05adde7a7c3d904a1e596da6e`

R4.1 remains READ-ONLY for live catalogue validation. Paid draws remain disabled and diamond balance is unchanged. Install with the already-proven non-streaming inherited ARM64-only path; never uninstall or clear data. Next Android success target: `scout-r41-java-preview-worker-accepted` -> `scout-r4-java-preview-gl-callback-enter` -> `scout-r4-java-preview-verified` -> `scout-r4-live-default-list-delivered`.


## CURRENT — M8-R4 INSTALLED; LIVE CATALOGUE ANDROID VALIDATION NEXT (2026-10-01 SGT)

M8-R4 is now installed successfully on pinned BlueStacks 5595 using the guarded non-streaming inherited ARM64-only recovery path after the earlier ADB streaming write failure.

Verified transition:
- unchanged M8 BASE: `4eac352ff5922128a8ba80c9c1a4b5550903a894da5fb7615f0da7e54bf98987`
- preinstall exact M8-R3 ARM64: `0841a8a86e8cd2aae1d9b1a11f7b4b0621ccf5394a2297c9d2cf424299f3cb07`
- postinstall exact M8-R4 ARM64: `7f9ee2f53cb5759eb0e9833e678613b6d3bfab7e681bf235778f5c5630ddafc4`
- exact nine split names preserved
- unchanged signing certificate verified
- no uninstall, no Clear Storage, no BASE replacement

Do NOT rerun either R4 installer. Next evidence: run `Collect-SAOMD-M8-Early-Boot.ps1`, launch SAOMD fresh, reach Town, open Scout once, leave the Scout page open at least 15 seconds, then inspect the trace. R4 success target is the authenticated async path: `scout-r4-readonly-placeholder-delivered`, `scout-r4-java-preview-schedule-enter`, `scout-r4-java-preview-scheduled`, `scout-r4-java-preview-gl-callback-enter`, `scout-r4-java-preview-verified`, `scout-r4-live-default-list-delivered`, followed by live gateway-ready markers. Paid draws remain disabled for this milestone and the player's diamond balance is unchanged.


## CURRENT — M8-R4 AUTHENTICATED LIVE CATALOGUE CANDIDATE BUILT (2026-09-30 SGT)

**First R4 install attempt result (2026-10-01 SGT):** ADB streaming install failed before package replacement. Installer stderr contained only `adb: failed to write "...\\m8-r4-arm64.apk"`; stdout was empty. A read-only pull of the installed ARM64 split immediately afterward proved exact R3 remains installed at `0841a8a86e8cd2aae1d9b1a11f7b4b0621ccf5394a2297c9d2cf424299f3cb07`. Local R4 candidate independently re-hashed to the expected `7f9ee2f53cb5759eb0e9833e678613b6d3bfab7e681bf235778f5c5630ddafc4`. Therefore no partial R4 package state is present.

Recovery decision: keep the same R4 game binary/code and change only ADB transport. A dedicated one-attempt recovery installer uses `adb install-multiple --no-streaming -r -p` from a short temporary local path, while preserving the same exact pre/post BASE, ARM64, signer and nine-split guards. The original failed-attempt marker remains untouched; recovery has its own one-time marker and exact typed approval. This is an installer-transport recovery, not M8-R5 and not a new gameplay revision.

R3 Android proof is complete: the original Character Scout scene/list ABI renders successfully using the safe local read-only fallback instead of the prior black page. The R3 runtime sequence was `scout-list-hook-enter` -> `scout-sync-default-list-failed` -> `scout-readonly-fallback-list-delivered`; therefore the remaining blocker is authenticated live catalogue delivery, not Scout entry/list ABI.

M8-R4 changes now pushed:
- `16586f30e10f33b4bfc55f1103c81c3747beb21e` — `client/scout_preview.js`: immediately renders the proven non-charging R3 shell, then schedules `live.refreshAsync()`; HTTPS no longer runs synchronously on the original Cocos/GL list callback. A verified async result replaces the shell with the live server banner; failure leaves the safe shell visible.
- `75fed9416aee5397bb918a5343773628c902a3b4` — `client/r5_scout_android_transport_source.js`: adds R4 Android diagnostics for worker scheduling, original-GL callback entry, preview verification and failure without logging secrets.
- `389f672aeedce4d0b52746d4cda7be03f7d25cfd` — `tools/build_r5_m8_scout_raw_agent.mjs`: Java class existence alone no longer marks the live catalogue ready; `SAOMDM8ScoutGatewayReady` is reached only after authenticated live catalogue/list success.
- `2b086cd7e35b56d1b76f59feb68b71015d8f78b3` — raw-loader regression coverage for the R4 async shell->live path.

CI:
- R5 Scout-first core runs `36741585629` and `36741640252`: PASS.
- R5 M7 isolated loader/raw-agent run `36741706290`: PASS.
- The exact generated R4 raw agent from run `36741706290` has SHA256 `34f6bf5660a417f2d9bf94141108446ea3e42bf8d4bfdca8c9c2356bc41fa66a`.

Private Android test package built from the exact installed R3 ARM64 split by replacing ONLY `lib/arm64-v8a/libsaomd_boot.js.so` outside signature metadata. All other non-signature APK member payload hashes are byte-identical to R3. Signed with the pinned Uber APK Signer 1.3.0 embedded debug key; zipalign + v1/v2/v3 verification PASS with certificate SHA256 `1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`.

Pinned Android transition:
- unchanged M8 BASE required: `4eac352ff5922128a8ba80c9c1a4b5550903a894da5fb7615f0da7e54bf98987`
- installed R3 ARM64 required: `0841a8a86e8cd2aae1d9b1a11f7b4b0621ccf5394a2297c9d2cf424299f3cb07`
- R4 ARM64 candidate: `7f9ee2f53cb5759eb0e9833e678613b6d3bfab7e681bf235778f5c5630ddafc4`
- package ZIP SHA256: `f0b8f14f5c5f83806a671c1442ba496d0333d4489b321ad75d61ab6689a036aa`

R4 remains READ-ONLY for catalogue validation. It does not change the player's diamond balance and does not authorize a paid Scout draw. The next required evidence is one guarded R3->R4 ARM64-only install, fresh launch, open Scout for at least 15 seconds, and a filtered trace showing whether the Java worker reaches `scout-r4-java-preview-verified` and `scout-r4-live-default-list-delivered`. Do not rerun Apply after any uncertain install result.


## CURRENT — M8-R3 SCOUT LIST RESTORATION (2026-09-30 SGT)

**R3 live Android result:** verified on BlueStacks 5595. The original Scout scene no longer remains black: the Character Scout UI renders with Char.(1), Scout cost 25, 11x Scout cost 275, wallet 1000, Details/Characters & Info controls, and the original Scout layout. Runtime markers prove the R3 recovery path: `scout-list-hook-enter` -> `scout-sync-default-list-failed` -> `scout-readonly-fallback-list-delivered`. This means the black-page/list-delivery bug is fixed by the safe non-charging fallback, but the authenticated/live default catalogue path is NOT yet proven; next work is to make the live gateway/catalogue deliver so the fallback is unnecessary before enabling any paid draw.

Actual Android evidence now advances the project beyond the older M8 preview state recorded below.

- M8-R2 installed successfully on BlueStacks 5595 as an inherited ARM64-only update while preserving the M8 BASE and all nine split names.
- Verified R2 runtime: native Scout hooks install before the owned Java bridge, the original Town Scout button is unlocked/clickable, and pressing Scout enters the original Scout scene.
- Current R2 symptom: the Scout scene opens but the banner/list area is black/empty.
- The trace shows `scout-native-hooks-installed-before-java-wait` followed by `scout-java-arm-scheduled`, then the optional Scout/bootstrap/owned Java path falls back. Backend profile verification still succeeds with inventoryCount=1 / partyCount=1 and the Kirito-only 954-row filter remains correct.
- M8-R3 source restores the proven synchronous read-only default-list population path, makes the early Java readiness probe non-fatal, and adds a non-charging default-list fallback.
- R3 source commits on `codex/personal-backend`: `dd2f78d5e5cb1cdd0d4fb2404d3ee2be979361e3`, `36d107184adb52c7da09d0da19268561122ad65c`, `4aa20a6c256b8c1d4f9ca5865ee4f236b5180f8b`.
- GitHub Actions R5/M7 isolated loader tests for `4aa20a6c...` completed successfully.
- Private R3 test package is conversation-delivered only; proprietary/signed APK binary is not committed to GitHub.
- Corrected feature roadmap is maintained in `docs/RESTORATION_ROADMAP.md`. M9 is the original SAOMD in-game update/download UI milestone. M10 reuses/migrates the already-recovered historical Scout catalogue rather than recovering it again.

Next Android evidence needed: one guarded M8-R3 install/test, then a fresh early-boot log and Scout screenshot proving either `scout-sync-default-list-delivered` or the non-charging fallback path.


## CURRENT — M8 SIGNED DEFAULT SCOUT PREVIEW PAIR + LIVE EDGE17 PREPARED (2026-09-30 SGT)

**Delivery completed:** private `SAOMD-M8-Scout-Preview-Test.zip` saved (24,781,609 bytes; SHA256 `6a51d34316120145cc125ea86f38eef99d4073332f041bbd52730a628f8ae3a6`). Exact Library identity `libfile_c3790ad6a5a08191a9cbc2cf0ccd7c9b`, current version1. Installer/collector source latest `e887250efbb6d43b1436cabd59fcdc81735ffe10`; corrected inherited invalid PowerShell catch(_) to catch{}. Actual Windows PowerShell5.1 parser CI `36702511289` PASS; raw loader CI `36702511400` PASS. User now has a real signed default-menu preview candidate; no assistant installation or paid draw. Next needed evidence: actual user one-time install result, filtered M8 early-boot log and default Scout screenshot. Do not claim authenticated/native gameplay pass until those arrive.

User authorized completing build/signing/live deployment/test packaging. Recovered exact original signed BASE `9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b` and currently proven R5 ARM64 `e7145e9efb828477f6e88f9e08d3ce2ba7b54c9725a5baff922b9d1ea25a68ab` from private conversation artifacts. No proprietary APK/game binary is committed to GitHub.

**Actual private signed test pair now built:** BASE `4eac352ff5922128a8ba80c9c1a4b5550903a894da5fb7615f0da7e54bf98987`; ARM64 `50dbbdbe04e181727bcdcb255bc2650b75458116ae5b560d421e015ffa2cc618`. Pinned Uber APK Signer1.3.0 publisher hash verified; both aligned and v1/v2/v3 signatures verified against existing cert `1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`. Post-sign per-member audit: BASE adds ONLY classes2.dex, original classes.dex/manifest/other payload byte-identical; ARM64 replaces ONLY libsaomd_boot.js.so, native game/Gadget/config/manifest unchanged. Gateway DEX `93e861a9e9491762a2ff4e796cde3f8b973aac6c0f0abad8247dce3c8f3d9131` from green run36677512503; gateway source blob identical to current. M8 raw-agent `7e171484cd5b340c9184747e86a67be757805febff0ed71673cea81591f7a312` from green latest b540b8e run36694312980 includes both recent async-preview/readback fixes.

**Live backend deployment completed:** applied existing registered_default_scout_rollout migration; existing personal banner draw gate initializes FALSE. Deployed saomd-api version17 to original SAOMD project dwttylsjxqgpukszxayf; retrieved deployment files exactly match pinned b540b8e source. HTTPS /health200; unauthenticated /v1/scout/catalog401. Actual DB default catalogue passed pure canonical validator with all 896 original-supported masters, weights896, normal prices25/275, drawsEnabled:false; digest `a3a21362d87cf32b19ec03434ec5b8a9ef4e40194b93b970526ce759ace099ad`. This is not an authenticated Android catalogue response or paid-draw proof. No wallet/inventory/account/draw writes, no banner pool/price changes. Existing legacy protocol remains separate.

**Test package:** private signed pair, `tools/m8/Install-SAOMD-M8-Test.ps1`, `tools/m8/Collect-SAOMD-M8-Early-Boot.ps1`, README/provenance/SHA256SUMS. Installer ReviewOnly pulls exact current BASE/ARM64+certs/version555/nine splits/serial5595/API28+; Apply requires exact typed `INSTALL SAOMD M8 SCOUT PREVIEW ON 5595`, closed game, repeats hashes then ONE inherited BASE+ARM64 session (other seven splits inherited). Durable local attempt marker BEFORE adb prevents uncertain retries. Postinstall verifies both candidate hashes/certs and unchanged nine split names. No uninstall/clear/save writes/automatic retry or rollback. New Windows PowerShell5.1 parser workflow verifies script syntax without execution.

**Not installed / Android-unverified:** first test is Town/Kirito-only + default Scout menu with zero pulls. User must capture early boot before manually launching, then screenshot Scout and provide filtered report. Do not enable registered paid gate until actual menu+original verifier evidence is checked; after that separately authorize one single draw/new native owner/restart proof, then duplicate/eleven. Routine server banner updates thereafter do not require APK reinstall. No assistant ADB installation or actual native gameplay acceptance occurred.

---

## CURRENT CONTINUATION — LATE SCOUT RECEIPT / NATIVE READBACK ORDERING (2026-09-30 SGT)

Fixed source timing blocker in `client/r5_owned_native_append_source.js`: a fresh original registered profile may hydrate/verify the original native roster BEFORE the background Scout result reaches `lastPrepared` in the controller. Its consumer then returns false; the old verified vector cache immediately returned on later getters, so no later trusted readback could schedule the Java journal ACK.

The verified cache now records whether its readback consumer actually accepted the receipt. Until accepted, a later pinned original getter re-scans current native count/master/local IDs and protected Levels and offers a new read-only receipt. It performs NO constructor, append, level write, paid draw, result-event replay or journal deletion. A count/identity/account-generation mismatch blocks the offer. Once the consumer returns true, repeat getters suppress further offers for that exact epoch/vector/K1 generation; subsequent profile generations still undergo normal full validation.

New actual native-source mock regressions prove delayed controller readiness gets current native Levels, unchanged native-write/creation counters, and only one accepted delivery; mutated local identity is refused. **74 Node tests PASS locally** across native factory/provenance, Scout contracts/controller/transport/release gates and both raw loaders (11 factory runtime tests). Previous commit `8731694` Scout CI run `36692016060` and loader run `36692015911` passed on GitHub. New change still requires CI and actual Android proof.

Working installed R5 K1-only Kirito LV70 remains untouched. No signed APK, installation, live backend write, charged draw or Android-native acceptance occurred in this continuation. Continue one-time M8 gateway/Scout candidate assembly and default read-only menu validation, then separately authorized native new-owner and restart proof.

---

## CURRENT CONTINUATION — M8 ASYNC SCOUT MENU CONTRACT FIX (2026-09-30 SGT)

Read current handoff and then branch head `72a67665347c7fb938be066d9e6be96728144bfa`. Newer source already includes `tools/build_r5_m8_scout_raw_agent.mjs`, BASE/ARM64 copy builders and DEX contract tools; do not restart their implementation from the older handoff's missing-assembly description. These remain source/test tools, not evidence of a signed playable Scout APK.

**Fixed actual Java/JS integration blocker:** the transport's internal `requestAsync('init')` sent literal `init` to Java `submitAsync`, whose allowlist accepts only `preview` or `draw`. Thus menu preview would be refused on the real worker. Map internal init to Java preview; draw remains draw. Mock now rejects operation names outside the real Java allowlist. All 17 transport tests pass (previously five async preview-dependent tests failed). Preserve current R5 K1-only Kirito LV70 and default-first Supabase catalogue design.

**Fixed CI coverage:** actual Scout core workflow still contained a literal backslash-n combined path entry and did not execute `test_r5_scout_android_transport.test.cjs`. Correct independent path entries, avoid duplicate transport entry, and add that suite to executed Node command. Java source guard updated to require the correct mapping.

Local verification: **68 Node tests PASS** across original native factory/provenance, delivery, live controller, gateway contract, transport, release gate, M8 raw loader; **6 Python Java gateway source guards PASS**. Workflow YAML parses, separate triggers and transport execution checked. M8 raw loader retains exact pinned K1 prefix. These are offline source/mock checks, not Android/paid-draw evidence. No APK was signed/installed; no live backend mutation, account change or charged draw occurred.

Next: continue the existing M8 one-time gateway/Scout assembly and verify on-device read-only default menu first, followed by separately authorized single-draw/new-owner/restart proof. Keep routine title/price/pool updates in-game through authenticated Supabase content; do not use legacy LiveScout/952 merge or repeat the old R5 install.

---

## CURRENT — M8 SCOUT-FIRST ONE-TIME ENGINE + LIVE DEFAULT BANNER CONTENT PROTOCOL (2026-09-30 SGT)

**User's decision:** pause Kirito native Level1; real K1 Kirito LV70 is accepted baseline. Keep the ACTUAL currently installed signed ARM64 `e7145e9efb828477f6e88f9e08d3ce2ba7b54c9725a5baff922b9d1ea25a68ab` on 5595; Town works, one Kirito, offline 952 absent. **Do not ask user to run old -Apply, uninstall, clear save, or use legacy `Connect-BridgeProbe.ps1 -LiveScout`**. Desired priority is DEFAULT in-game Scout FIRST (`personal-client555`, original custom banner ID555001, display order0) → one actual draw → Supabase atomic wallet+owner → genuine new native UserCharacter appended → Inventory/Selection/UI/restart persistence, then duplicate/11. Routine Scout changes should be IN-GAME Supabase content refresh, not repeated APK builds. A **single substantial initial client upgrade** is justified for the new private Android gateway/original native Scout hooks; subsequent banner title/price/pool changes come from database on every Scout open. No live Supabase mutations/paid draws nor user APK installation occurred in this source turn.

New Edge `GET /v1/scout/catalog` (requires registered account) builds **default-only** current name/1+11 price/pool/weights directly from `saomd.banners`+`saomd.banner_pool`. Pure canonical schema/digest `supabase/functions/saomd-api/scout_live_catalog_contract.mjs`, SHA256 of sorted name/price/weights/pool. `POST /v1/gacha/draw` optionally accepts `expected_catalog_digest` (registered M8 MUST send it): after the player/banner/pool locks, rejects stale quote **before wallet/inventory write** with HTTP409; exact digest is stored in draw response, and same key+different digest forbidden. Compatible older personal draw path retained. No need to add unowned characters to current native roster to configure rates. First original banner is `personal-client555` only; original unverified historical Scout banners remain disabled.

`tools/r5_registered_scout_backend.py` now fetches catalogue on every preview, validates all pool masters against pinned ORIGINAL game master list, no pinned 896-current-pool lock nor old 952 merge; persists account+quoted digest+pool/price+key BEFORE POST, checks real receipt and never native-ACKs based on animation. `client/r5_registered_scout_live.js` `bannerEntries()` constructs actual original C++ menu banner from current authenticated server title/price, and `client/scout_preview.js` uses it on every registered-mode Scout open. Source-only, not installed in signed current R5.

**New one-time app-local Android source bridge instead of permanent PC helper:** `SaomdStandaloneIdentity.java` keeps original background enrollment intact and only provides package-scoped Java credential/public-receipt handoff. `SaomdStandaloneScoutGateway.java` restricts HTTPS to fixed own API (`catalog`,`owned`,`draw`), never returns token to GumJS, uses Android private `AtomicFile` 4MiB journal for exact key/account/quote/before/draw/after, persists intent before POST and native-event-attempt BEFORE original callback, single APP session account check, full original native N-row/real-level/master/local-ID + fresh registered inventory readback before acknowledging. Java source compile **PASS** against Android API35: GitHub actions `36628449024`, `36628754764` (no APK, no credentials or live draw). `client/r5_scout_in_game_gateway_contract.mjs` ports registered original before/draw/after single/eleven authoritative ownership reconciliation into JS (no PC bridge); `client/r5_scout_android_transport_source.js` implements future in-game Java `preview/confirmedDraw/claimNativeDelivery/ACK` bridge after a reviewed initial client upgrade. `client/r5_registered_scout_live.js` now optionally calls Java atomic native-event claim before native GameApi callback; no double append/replay. Exact original native Kirito LV70 and valid default/max acquired native gameplay levels retained; still require exact authenticated owner/count/master/local IDs.

New/updated tests: `supabase/functions/saomd-api/scout_live_catalog_contract.test.mjs`; disposable actual Edge/PostgreSQL test `test_registered_default_scout_updates_inside_game_and_stale_menu_never_charges` in `tests/test_backend.py` (first REAL local Edge suite PASS `36627342813`); `tests/test_r5_registered_scout_backend.py`; `tests/test_r5_registered_scout_live.test.cjs`; `tests/test_r5_scout_in_game_gateway_contract.test.mjs`; `tests/test_r5_scout_android_transport.test.cjs`; native source/mocks. Latest full focused source contract run **36629612500 PASS 20 Python registered Scout + 5 Python Android gateway source guards + 3 catalogue JS + 40 native/gateway/controller Node, ZERO failures**. Its 40 Node include `tests/test_r5_scout_android_transport.test.cjs` and `tests/test_r5_scout_in_game_gateway_contract.test.mjs`; source-only. Gateway API35 Java syntax compile PASS earlier run `36628754764`. The original Android source `SaomdStandaloneIdentity` regression is green again after moving all synchronous restricted HTTPS into the separate Gateway. Native Gadget17.18 standalone K1 loader CI separately still PASS at source check. Detailed docs: `docs/R5_M8_SCOUT_FIRST_DYNAMIC_ROSTER.md` and `docs/R5_M8_IN_GAME_LIVE_UPDATES.md`.

**Continuation hardening pushed on 2026-09-30:** `client/r5_scout_android_transport_source.js` now cleans its pending callback reservation on every Java async scheduling failure and refuses synchronous gateway calls while a background Scout request is active, preventing a one-failure permanent busy state and sync/async account/catalog races. `tests/test_r5_scout_android_transport.test.cjs` adds both regressions. `.github/workflows/r5-scout-core-tests.yml` had a malformed combined path entry; it is split correctly so gateway-contract and Android-transport edits independently trigger CI. Code commits: `3458d98`, `d376028`, `275dd3e`. Branch was confirmed identical to `275dd3e8b1985687f6a01a0a05bf21933825d407` before this documentation-only update. No APK, ADB action, Supabase live write, or charged draw occurred.

**Honest remaining blockers before an APK can be offered:** source isn't yet assembled into the proven byte-identical K1 raw Frida agent; Java gateway not yet patched/signed into the actual BASE DEX; `Cocos2dxHelper.getActivity()` runtime and Java performNow/thread scheduling must be verified on device, plus avoiding long synchronous network pause; original native Scout lock/list/draw callbacks must integrate without conflict; actual POST-scout registered-owned snapshot must trigger appropriately fresh original v0.5a verifier/N-owner hydrator; new C++ UserCharacter must be constructed, appear, survive scene transitions and app restart; trusted original native readback must wire actual Java journal ACK; safe charged test and one fresh explicitly authorized 5595 inherited split update only after preflight. **No completed installable signed Scout APK exists yet; do not claim playable gacha.** Server Edge changes are in repository/tests; there is no evidence they were deployed to the live Supabase project.

---

## CURRENT PRIORITY — R5 M8 SCOUT-FIRST CORE; USER ACCEPTS ORIGINAL NATIVE KIRITO LV70 (2026-09-30 SGT)

**User explicitly paused Kirito native Level1 repair.** Preserve signed currently installed R5 BlueStacks5595 K1 baseline with Kirito original one-star LV70, no 952 offline extras, Town functional. Next deliverable is *actual character Scout menu → explicit one charged personal draw → atomic Supabase wallet/inventory/draw result → N genuine native owner created via original factory and shown in Inventory/Member Selection → restart persistence*, then eleven. Party/Favourite UI action callbacks and original Level1 are secondary. Never merge old legacy DummyDriver 952 or use legacy hardcoded account and old `-LiveScout` scripts on this registered account. No new APK installed; no Supabase live writes/charges occurred here. Detailed new source milestone `docs/R5_M8_SCOUT_FIRST_DYNAMIC_ROSTER.md`.

Pushed Scout-first source:
- `tools/r5_registered_scout_contract.py` before/after *authenticated registered* `GET /v1/owned-profile` and atomic existing `POST /v1/gacha/draw` receipt reconciliation: same code/UUID, wallet delta, 1/11 slot sequence, duplicate counts/is_new, stable new native IDs, no offline 952.
- `tools/r5_registered_scout_backend.py` preview-only GET for unchanged banner `personal-client555` (25/275), exact original 896-master pool, durable SQLite request intent BEFORE POST, saved response and prepared identity result, same-key timeout replay, account/token local to host, native receipt-only eventual journal ACK. `handle` accepts only init/explicit original-native-confirmed draw; no old 952 `capture` and NO generic script ACK.
- `client/r5_registered_scout_delivery.mjs` original full character result/native owner expected model and authenticated N-count/identity readback, native Kirito LV70 and acquired default/max positive levels permitted while backend levels remain independent.
- `client/r5_registered_scout_live.js` original Scout scene/list/draw adapter supplies full new-owner result, no wallet on mere launch, no duplicate replay event, no early journal ack; R5 mode suppresses legacy DummyDriver capture in `client/scout_preview.js`. **New adapter requires an authenticated `SAOMDR5ScoutTransport` not yet wired into the script-mode installed Gadget or Windows host; SOURCE ONLY.**
- `client/r5_owned_native_append_source.js` now preserves original gameplay Levels on existing K1/earned models while requiring exact authenticated N-owned native count and master/local identity, with pinned original Scout constructor+push for new members.
- `client/r5_scout_first_release_gate.mjs` explicitly permits original native Kirito LV70 but requires real Android evidence of charged draw, genuine new owner displayed and persisted. Tests: `tests/test_r5_registered_scout_contract.py`, `test_r5_registered_scout_backend.py`, `test_r5_registered_scout_delivery.test.mjs`, `test_r5_registered_scout_live.test.cjs`, `test_r5_scout_first_release_gate.test.mjs` and original factory mocks.

Fast separate `.github/workflows/r5-scout-core-tests.yml` is NO-NETWORK, NO-CHARGE. Most recent green at commit `788353eee4148a014b9accc5698c32892808f257` fast Scout run `36625751718` and raw Gadget17.18 loader run `36625752032`. Earlier core test failures `36625513913` and loader `36625513623` resulted from outdated provenance assertions still demanding Level1/strict backend Level equality after the deliberate user-priority change; corrected at commit `788353e`, both workflows green. Run latest after follow-up docs as needed.

**Still missing before user testing:** reviewed authenticated standalone-Gadget-script ↔ local PC host or original Java account transport, original registered v0.5a freshness after draw, actual original Scout footer/list/confirm integrated in signed ARM64, same-account trustworthy original N-model readback and durable journal ACK; actual restart and new hero screenshots. Original legacy host `tools/Connect-BridgeProbe.ps1 -LiveScout` expects a different **Frida listen Gadget** and hardcoded legacy account, and would attempt forbidden 952 merge; never direct user to it. Continue engineering and mock/CI first. No claim Scout already playable; no new -Apply authorized.

---

## CURRENT — R5 ACTUAL ANDROID FIRST TEST: K1 ONLY PASSES, KIRITO STILL LV70 (2026-09-30 ~03:50 SGT)

The user explicitly installed the exact signed R5 ARM64 SHA256 `e7145e9efb828477f6e88f9e08d3ce2ba7b54c9725a5baff922b9d1ea25a68ab` on their BlueStacks `127.0.0.1:5595` with original BASE hash/cert and nine splits preserved. **NEVER REPEAT -Apply.** User screenshot of actual Character Info shows one-star original Kirito at genuine **LV70** (Attack3514/HP5331/MP118/Defence1033/Critical3353); user reports game works, no crashes and no offline 952 characters reappeared. Actual filtered log same game PID4280 includes 954 original K1 source attempts/1 starter/953 skipped and all 4 observed original native vector getters showing **exactly one localID1**. **Kirito native LV1 FAILED**. See `docs/R5_ANDROID_FIRST_NATIVE_TEST_LV70_20260930.md` commit `d532479`.

Critical: user's first filtered Logcat has 20 lines only; prior collector took latest 20,000 noisy generic messages and OMITTED `SAOMD_PROFILE` and Frida/Gadget runtime tags, clipping earlier even K1 `pilot-init` and `filter-attached`. No `SAOMD_R5_OWNED` output survived; cannot tell whether optional bootstrap, original v0.5a Java hook, original same-thread receipt, plan publication or native attachment was blocked. Full original pinned ELF independently compared to exact signed candidate's embedded code: **20/20 new PIN opcodes matched**, three native getter BL sites match `dda7f0`. Avoid inventing root cause. **Next only user action requested:** run read-only **`Collect-SAOMD-R5-Early-Boot.ps1`** while closing SAOMD (NOT BlueStacks), start ADB streaming capture BEFORE manually opening same installed R5 app, observe Town/Character Detail, then stop via ENTER. It captures original early Frida console, v0.5a `SAOMD_PROFILE`, K1, N-owned tags; removes temporary raw Logcat and exports only filtered report. NO new APK/install, no clearing data or paid Scout. File delivered as a separate conversation attachment; read the resulting `reports/SAOMD-R5-Early-Boot-*.log` and fix specific failed startup gate.

An independent new **COMBINED arm64-MOCK** raw-script bootstrap test (as opposed to prior isolated Linux Java probe) was added `tests/test_r5_owned_raw_loader.test.mjs` commit `02f21d3`: verifies K1->owned optional evaluation, native factory arming attempt and v0.5a Java hook arming under simulated ARM64, without touching Android. GitHub CI `36622729300` **42/42 PASS**. Previous Linux smoke only passed the x86 arch guard then separately evaluated Java IIFE; it did not enter real Android optional branch. This evidence does NOT supersede screenshot's LV70. `tools/smoke_r5_m7_gadget.py` schema now states this limitation explicitly commit `e839d5d`. Full Party/Favourite native confirm integration is still NOT implemented, final one ZIP NOT ready.

---

## CURRENT — ONE SIGNED R5 N-OWNED FIRST ANDROID TEST CANDIDATE PREPARED, NOT INSTALLED (2026-09-30 SGT)

The user explicitly offered to test an APK and requested the APK, exact commands and steps when on-device testing becomes necessary. A SINGLE **TEST** ZIP is now generated privately as the ChatGPT conversation artifact `SAOMD-R5-Native-Verification-Test.zip` (ZIP SHA256 `90a6ff9112eb0e5c40e250068fa05f6873fdcb70a6b39693ae477835e9d539e5`, 48,650,806 bytes). **It is a real signed verification candidate, NOT a final all-features-Android-pass release. Do not upload the user's proprietary APK/native game binary to this public GitHub repository.**

Before build, original K1 Android logs from the user were reviewed: the original DummyDriver completed a second legitimate 954-source pass in the SAME process, potentially allocating a different GameApi+0xE0 vector. A single global verifier epoch prevented the second GameApi from receiving protected Kirito Level1 and backend-acquired native objects. Fixed `client/r5_owned_native_append_source.js` with a bounded per-original-vector-header completion cache, fresh original K1 generation/pointer check, and pre-mutation fail-closed cache bound (commits `4338de4`, `ab6657c`). Mock expanded to simulate two separate original GameApi vectors in one app process while ensuring N-owned auth and stable original Level1; tests `tests/test_r5_owned_native_factory_runtime_mock.test.mjs` commit `9c5da73` and assertion sync `507492e`. CI full native+loader **41/41 Node PASS, zero failures**, real off-device Linux Frida Gadget **17.18.0** raw-agent smoke PASS, GitHub workflow run **36619444719**, source commit **507492e**. No claim of Android native gameplay proof.

Exact original historical signer is publisher `uber-apk-signer v1.3.0` SHA256 `e1299fd6fcf4da527dd53735b56127e8ea922a321128123b9c32d619bba1d835`. It was fetched and verified by isolated GitHub Actions `.github/workflows/r5-pinned-signer.yml` run **36619696614** (no APK or secrets uploaded), then downloaded privately to this working container. It signed the exact raw-agent one-member staged K1 predecessor. The signed candidate `split-01-aligned-debugSigned-aligned-debugSigned.apk` SHA256 **`e7145e9efb828477f6e88f9e08d3ce2ba7b54c9725a5baff922b9d1ea25a68ab`**, 48,640,604 bytes, signer cert **`1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`**, v1/v2/v3 signature verified. Compared ZIP CRC, exact original member set, and each non-signature payload member against user's working `before-arm64.apk`: **only `lib/arm64-v8a/libsaomd_boot.js.so` changed**. Original native ELF, Gadget17.18 and config, AndroidManifest, original K1 prefix all preserved. New raw agent SHA256 **`173ecf66a80711ef27724ebf8d7b3c1717b67eb2e6574a558c53d17f449a18c6`**, 546430 bytes. BASE remains pinned exact signed v0.5a SHA256 **`9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b`**.

Private ZIP contains one signed APK, `Install-SAOMD-R5-Test.ps1`, `Collect-SAOMD-R5-Logs.ps1`, README, manifest+SHA256SUMS. Installer first `-ReviewOnly` does NO package write, requires already-connected exact serial `127.0.0.1:5595`, EU build555, exactly nine installed paths, current BASE SHA and cert, and existing ARM64 matching either real M6 SHA `29de567dca024090f6abf9c424f60ba5a6b541a7ec5cc8f6ea67bbdcb17a6db3` or working K1 SHA `af6a24925b07c5b9f96c2b15cf68b87bddb06333576176c3015ca329762f5413`. `-Apply` repeats fresh full read-only preflight after explicit typed approval `INSTALL SAOMD R5 NATIVE TEST ON 5595` and runs EXACTLY ONE `adb -s 127.0.0.1:5595 install-multiple -r -p com.bandainamcoent.saomdeu signed-arm64.apk`; post-install read-only BASE+ARM64 pulled hash, certificate and nine-split-name check. NO uninstall, clear data, automatic rollback, retry, backend/Scout/write. Test player to inspect Town, Party, Member Selection, Character Detail, true LV1 and original protected readback in filtered log; do NOT make charged draws. No emulator connection/installation was actually performed by the assistant.

**Unverified until user-provided actual Android log/screenshots**: original v0.5a verifier hook execution and live original protected Kirito level/stat recalculation, owned count1/Town/quest, safe append of a genuinely newly backend-owned second hero after verified profile refresh, restart persistence and actual native Party/Favourite click→auth revisioned PUT+fresh verified profile. The existing source still lacks actual original Party/Favourite confirmation binding; test candidate is specifically to establish first native gameplay and current profile bridge before completing that work. `readyForFinalAllFeaturesZIP:false`.

---

## CURRENT — EXACT FRIDA17.18 N-OWNED RAW SOURCE SMOKE; SIGNED/ANDROID ACCEPTANCE STILL NOT READY (2026-09-30 SGT)

**Delivery format:** ONE final ZIP (signed ARM64 APK, guarded installer, log collector). The user wants all fixes, NOT another partial patch. No Android runtime, saved player data, current 5595 installed M6, live Supabase owner, Scout wallet or existing nine split package has been touched by this checkpoint.

Latest source correction: independent pinned full-original ELF analysis found a real blocker in the first N-character source: both K1 DummyDriver and Scout construct `UserCharacter` via `0xB94AFC`, BUT original DummyDriver overwrites the constructor vtable at `0x12BE130/134`. Scout's genuine standard vtable is reloc `0x2489528 -> 0x21dce88` (+0x10); DummyDriver vtable is reloc `0x2487428 -> 0x21dc840` (+0x10). Comparing earned-character vptr to starter vptr was WRONG and rejected ALL earned characters. Replaced comparison with exact original Scout constructor relocation; native factory source at `client/r5_owned_native_append_source.js`, source commit `0979ac0`. Added only-once original K1 Level70 replacement guard: progressed Kirito must not be rolled back by stale server level, commit `f47d1b1`. R5 post-install gate now permits only pinned native factory vector append, not unsafe raw vector surgery, commit `efe2584`.

Full Frida native lifecycle **mock**, `tests/test_r5_owned_native_factory_runtime_mock.test.mjs`, commit `ef2090b` subsequently expanded in `6707625`, explicitly exercises original DummyStarter Level70→protected1, an authenticated acquired Asuna with native local9/master12001 Level7, a second later acquired master13001 local10 Level12, exclusion of offline 952, stale-Kirito-level rollback guard, and refusal to sync another account's starter in one process. Additionally, original BL-pinned getter `0xE91590` (initial Kirito check), `0x11B4C40` (earlier original roster reader), plus actually observed Member Selection `0x11AC684` now trigger the protected sync only AFTER original verified v0.5a snapshot and exact completed K1 seed; this avoids requiring opening Member Selection to get Level1 if verifier completed in time. Late verifier must leave K1 untouched until an eligible subsequent getter. CI run `36618082460` commit `72ce249`: **39/39 Node tests + Python bundle guard PASS**, raw JS builder and exact Gadget17.18.0 Linux smoke PASS. This is an OFF-DEVICE MOCK, **NOT Android native proof**.

Exact matching uploaded Android Gadget version **17.18.0** separately tested by updating `.github/workflows/r5-m7-loader-tests.yml` to original recovered Linux SHA256 `21594a4807fb00a598417c79c54f82eda32a0ebf74742702f4a0114dc0ebb295`: run `36617642429` `bfea873` PASS on both M7 and full N-owned raw agents. Current expanded raw owned agent SHA256 `6f4bd00564b8b73ee39cac15f1742f7274eeb29cfe47f73e89520924adc48f03`, size544576, K1 first 10125 source bytes byte-identical; Java dependency evaluated in the real Gadget. An **UNSIGNED and NONINSTALLABLE** offline K1-derived ARM64 ZIP stage was independently byte-compared: only nonsignature member `lib/arm64-v8a/libsaomd_boot.js.so` changed; original game ELF, Gadget and config preserved. Current unsigned stage SHA256 `bd8acd200c7b58c5f1c494394320f70046cf8d64afafc42ce8bab005b43925c2`. **Do NOT give this unsigned stage to user as installable!** JSON `docs/R5_N_OWNED_OFFDEVICE_STAGE_REPORT.json` commit `f988c8e`.

Still UNVERIFIED/REQUIRED BEFORE RELEASE: actual Android original v0.5a verified profile bridge; real Kirito native protected Level1+stats gameplay; actual earned N-character original model integration and persistence; real Town/Inventory/Party/Selection/Detail/Favourite readbacks/counts; actual Party/Favourite native user-confirm callbacks, authenticated revisioned PUT->fresh original verified profile; safe account-switch, original Scout result journal and no 952 merge; exact signed matching-certificate ARM64, nine-split 5595 fresh read-only preflight, ONE explicit user-authorized install then actual Android restart/gameplay receipts. No ready APK exists at this checkpoint. `readyForCompleteUserZIP:false`.

---

## CURRENT — N-OWNED NATIVE FACTORY SOURCE ADDED; FINAL SINGLE ZIP STILL BLOCKED (2026-09-30 SGT)

User explicitly wants ONE complete final ZIP: install and test only, no intermediate K1/K2/M7 APKs. Existing 127.0.0.1:5595 nine-split M6 remains untouched. Final required Kirito11001 native localID1 Level1 for new account; only authenticated owned N thereafter, preserve Party/Favourite/progression, Scout-earned N, never import 952 DummyDriver. Do not claim source CI is an Android Level1/roster PASS or present source archive as final ZIP.

Recovered the original user Library inputs `before-arm64.apk`, `after-arm64.apk`, and signed v0.5a BASE; original ELF from K1 before-apk has exact SHA256 71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952. Static real original Scout-result call chain established missing native UserCharacter allocation 0x96EB50 / ctor 0xB94AFC, GameApi+0xE0 original vector push 0xC83084, original vtable master setter, protected level writer/recalc 0xC6F510, map hydrator 0xC70DD4. Independent original ELF opcode check PASS 18/18 exact words and 6/6 BL targets. See `docs/R5_N_OWNED_FACTORY_SOURCE_GATE.md`.

On branch `codex/personal-backend`: `client/r5_owned_native_roster_plan.mjs` now maps Kirito->localID1, other authenticated server-owned backend IDs to stable native IDs, preserving Party/Favourite. `client/r5_owned_native_append_source.js` is original native N-owned constructor candidate with same-epoch authenticated v0.5a bridge, original protected Level, readbacks and fail-closed account/session/partial-update checks; **UNINSTALLED, ANDROID UNVERIFIED**. `tools/build_r5_owned_raw_agent.mjs` emits raw `.js` startup, K1 bytes SHA pinned and evaluated BEFORE optional source; source builder filename `.mjs` is NOT an embedded Gadget entry. New planner/raw-loader tests in `tests/test_r5_owned_native_roster_plan.mjs`, `tests/test_r5_owned_raw_loader.test.mjs`; updated `.github/workflows/r5-m7-loader-tests.yml` compiles real locked Java IIFE, exercises BOTH raw K1+N-owned and M7 scripts with Linux Gadget. Source loader CI run36615285802 PASS at befb80cd. No signed Android candidate produced; no APK or account modified.

Still **MISSING before claiming final single ZIP**: Android original verified profile bridge, real Level1/stat readback on 5595, real second-owned model creation and persistence/Scout earn, all six native UI screens, live original Party/Favourite click->authorized backend PUT->fresh profile, account switch/partial-failure safety, signed matching ARM64+BASE and guarded one-install procedure. Final ZIP `ready:false`. Earlier M6 exact failure and M7 loader correction below remain applicable.

---

## CURRENT — EXACT M6 APK FAILURE CONFIRMED; COMPLETE OWNED-ROSTER INSTALLER NOT READY (2026-09-30 SGT)

User supplied before-arm64.apk and after-arm64.apk and explicitly requires a complete installable result: one original starter Kirito at native Level1 initially, then exactly the authenticated account-owned roster. Do not offer the M7 singleton source correction as fulfilling that complete requirement.

Read-only APK comparison PASS: before SHA af6a24925b07c5b9f96c2b15cf68b87bddb06333576176c3015ca329762f5413; after SHA 29de567dca024090f6abf9c424f60ba5a6b541a7ec5cc8f6ea67bbdcb17a6db3. AndroidManifest, original libcocos2dcpp, Gadget and Gadget config are byte-identical; the only changed non-signature member is libsaomd_boot.js.so. Both signer cert fingerprints match 1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953. Embedded Gadget version is 17.18.0.

**Actual M6 script selects /node_modules/@frida/base64-js/index.js as the executable; /entry.mjs is skipped.** Exact uploaded M6 script bytes reproduced absent K1 init on Linux Gadget17.18.0. Official Frida17.18.0 QJS loader source confirms first-.js selection. Corrected M7 raw source AND bundled Java evaluation pass real Linux Gadget17.18.0 smoke. This establishes the source/bootstrap packaging failure, not native Android gameplay acceptance. See docs/R5_M7_UPLOADED_APK_COMPARISON.json.

Both GitHub CI runs for source commit147c4c1 passed: isolated loader36611694165 and complete backend/converter36611694287. These do NOT verify Android Level1 or full N-owned native hydration. The singleton gate still rejects >1 owners/progressed accounts; native multi-character registration/identity/Party/progression reconciliation remains unfinished. No complete installer exists yet, and no APK was signed, installed or rolled back in this turn. Current confirmed installed build remains M6 on5595. Uploaded original files are preserved unchanged. Do not ask the user to upload them again.

---


## CURRENT — M7 SOURCE LOADER BUG REPRODUCED AND FIXED; ANDROID STILL M6 (2026-09-30 SGT)

User reiterated the real goal: original Kirito11001 Level1 for new accounts and ONLY backend-owned characters, never the offline dummy roster. Read `docs/R5_M7_LOADER_ROOT_CAUSE_AND_NEXT_GATE.md` before any next action.

**Concrete off-device root cause:** legacy pipeline compiled `entry.mjs`; Frida QJS VFS selects the first asset ending in `.js`, so it executed a dependency instead of the SAOMD entry. Reproduced in actual Linux Gadget17.2.17 script mode: prior K2.1 source compiled as `.mjs` gives no K1 init; identical source compiled as `.js` reaches K1 init. Minimal `.mjs` package without dependencies gives Malformed package. Frida source confirms `.js` selection. Exact installed M6 bytes/config/runtime still need inspection before attributing this conclusively to that APK.

Source correction uses `.js` entry and checks actual VFS executable at packaging/build review. Preferred new M7 raw loader retains SHA-identical original K1 parent, initializes K1 before evaluating isolated optional Java/native dependency, and retains K1 on optional failure. 23 Node + 6 Python tests locally PASS; real Linux Gadget raw-init and Java-IIFE evaluation PASS. Dedicated `r5-m7-loader-tests.yml` added; check CI independently. No new signed APK or installation. No backend/device/save/Scout actions.

**Not complete:** genuine Android Level1 NOT verified. Dynamic N-owned native roster NOT implemented by this singleton pilot; count>1/progressed accounts remain rejected by the Level1 gate. Do not claim the user's entire ownership goal is fixed or permanently freeze roster to Kirito.

Need existing Windows evidence uploads `saomd_m6_one_install_evidence/before-arm64.apk` (known working K1 af6a...) and `after-arm64.apk` (installed M6 29de...). They were not found among available uploaded APKs. Compare boot JS, Gadget/config and original ELF read-only. Do not ask for repeated broad logs/reinstall before inspecting these. Last confirmed installed device remains M6 on 127.0.0.1:5595; earlier installation authorization was consumed.

---


## CURRENT — M6 INSTALLED, FIRST RUNTIME FAILED; M7.1 BOOTSTRAP INVESTIGATION (2026-09-30 SGT)

**This section supersedes earlier claims that K1 is currently installed.** User explicitly authorized ONE controlled M6 inherited ARM64 APK update on BlueStacks `127.0.0.1:5595`, after fresh device and exact-hash preflight. Actual `adb install-multiple -r -p com.bandainamcoent.saomdeu <M6 signed ARM64>` returned `Success`. Independent post-install device pulls proved original signed v0.5a BASE SHA256 `9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b` unchanged and **currently installed M6 ARM64** SHA256 `29de567dca024090f6abf9c424f60ba5a6b541a7ec5cc8f6ea67bbdcb17a6db3`. All nine APK splits and build555 retained. No uninstall, clear, save reset, or automatic retry. One authorized installation attempt is CONSUMED; do not run it again.

M5 source/compile: isolated corrected Frida17 entry `saomd_k1_l1_m5/entry.mjs` SHA256 `a2ff18d2b4d938da3646bb61a38f0c526b0a2b7b5faae85a38597c8461d48eac`; compiled `saomd_k1_l1_m5/compiled-agent.js` 530059 bytes, SHA256 `0d0075f0866ff194c8f49191a34b6d3edab05ea89dacc11a8647b658e86b6627`. Original byte-pinned working K1 raw source `client/r5_kirito_only_dummy_bootstrap_pilot.js` SHA256 `9e249ea1d9de05f687241ee8d45e9d3212383b650e2fd6fbd5796ce9497f0a34`. M6 isolated builder `tools/build_r5_k21_m6_candidate.py` local SHA256 `b4d45feaf7062dde65f6321c1aed19636dc430b0cb71c1d3cf506e8358342bbe`; build-only and package payload comparison passed. These are local artifact facts, not claims that files were pushed to GitHub.

**M6 REAL-DEVICE RUNTIME FAIL:** user opened game: Town loads without crash, but all other dummy characters returned, Kirito remains Level70, and other Party member slots are empty. Thus installation PASS but K1 singleton acceptance FAIL and authenticated native Level1 NOT demonstrated. Runtime log did not show recognizable K1/K2 startup markers, Gadget diagnostic or JS exception in the inspected capture; absence does not prove root cause. Source inspection of M5 `entry.mjs` shows K1 `rpc.exports.init` captured and invoked before optional K2 bridge/native arming, but source order does not prove Gadget evaluated/initialized compiled Frida VFS agent. Suspect loader/bootstrap or early evaluation/init boundary; unconfirmed. Do not modify K1 native offsets or force Level1 on this evidence.

**Current next milestone M7.1 (read-only/offline):** compare the known-working K1 signed APK's `lib/arm64-v8a/libsaomd_boot.js.so` with the actually installed M6 APK's same member, including first 64 bytes, size/hash, raw interaction-script vs compiled Frida VFS packaging, and init/loader references. User has been given a PowerShell read-only comparison; await output. Evidence directory on user's Windows machine: `saomd_m6_one_install_evidence`, including pulled `before-base.apk`, `before-arm64.apk`, `after-base.apk`, `after-arm64.apk` and install stdout/stderr. Proven working K1 signed ARM64 SHA256 `af6a24925b07c5b9f96c2b15cf68b87bddb06333576176c3015ca329762f5413` remains available locally as recovery baseline, **NOT currently installed**. No further APK install, rollback, backend writes, Scout, account changes, game-data reset, or auto retry without new explicit user authorization. Preserve device state and evidence. Do not call M6 native Level1 device-verified.

---


## K1-L1 DESIGN DECISION AFTER K1 SCREENSHOT RECOVERY (2026-09-30 SGT)

User supplied two NEW screenshots proving actual K1 recovery after K2.1 regression: Party shows original one-star Kirito at LV70 with all other slots empty; Edit Party lower right **Characters 1** and only Kirito card. User explicitly rejects permanently freezing LV70 and wants original genuine Level1 via the already located native setter, without breaking K1. Assistant committed to continuing isolated **R5 K1-L1** work, NOT another full K2.1 compiled-bundle replacement.

Source inspection: `client/r5_kirito_only_dummy_bootstrap_pilot.js` is the EXACT byte-pinned working K1 script SHA **9e249ea1d9de05f687241ee8d45e9d3212383b650e2fd6fbd5796ce9497f0a34**. It is plain raw Frida Gadget interaction-script, with `rpc.exports.init`, `Process.attachModuleObserver`, pinned master lookup hook `0xB31CF4` from original caller `0x12BE108`, loop completion at `0x12BEC44`, global getter `0xDDA7F0`. Native protected level setter original `0xC6F510`, original call `0x12BE1F8` (return `0x12BE1FC`), protected writer `0xB383D8`, stat recalc `0xC6F044`, native reader `0xB2D224`. Existing `client/r5_k2_native_starter_level_source.js` contains original protected writer onEnter `args[1]=ptr(authorisation.level)` and readback plus Member Selection fallback; source PIN proof omitted double pin on K1-patched getter. However K2.1 standalone Frida17 compiled Java bundle **did not start K1** on actual 5595; full dummy roster returned. Never reuse that unproven compiled VFS format as a replacement for working K1 script.

Critical technical constraint: K1's plain standalone raw Gadget script has no automatically provided Java bridge under Frida17; authenticated `client/r5_original_v05a_bridge_source.js` requires `Java.perform` to intercept original v0.5a profile. K2.1's frida-compile VFS agent was never proven compatible with Gadget `interaction:script`. Do not pretend verified Level1 authorisation exists or hardcode backend ownership. To keep K1 operational, investigate a genuinely isolated native-only guarded constructor setter intercept (same plain Gadget script format) and a separate reliable means to get original authenticated profile verification; isolate bootstrapping and add an off-device loader-compatible smoke test before any signed APK. A candidate must have K1's original bootstrap SOURCE BYTE-IDENTICAL, register/arm the original K1 hooks BEFORE any optional Level1 hook, fail-open to working K1 (not all dummy characters) if Level1 setup fails, and require native readback and correct stat recomputation. Do not modify current installed K1, backend, save, Scout, or produce/install an untested APK without explicit user authorization.

Next useful work: create a source-only `R5 K1-L1` technical review/patch proposal using original K1's pinned source and original protected setter RVAs; separate minimal native interception from optional authenticated profile Java bridge and investigate why compiled agent failed to start. Do not repeat earlier generic Level70 logs or ask user to reinstall. Screenshot verification of stable K1 is already complete.

## K1 EXACT APK ACTUALLY RESTORED AFTER K2.1 REGRESSION (2026-09-30 SGT)

USER gave explicit new authorization `RESTORE SAOMD R5 K1 ARM64 ON 5595`; executed guarded **single** Android inherited ARM64 update of original actually tested K1, no uninstall, no `pm clear`, no game-save wipe. User's returned output: `RESTORING PREVIOUSLY WORKING R5 K1... Success`, `PASS: Android Package Manager reported Success`. Actual post-install pulled ARM64 APK SHA256 **af6a24925b07c5b9f96c2b15cf68b87bddb06333576176c3015ca329762f5413** (exact original tested K1). Actual pulled original v0.5a BASE SHA256 **9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b** unchanged; all nine installed splits preserved, SAOMD versionCode555. Green output banner `PASS: R5 K1 RESTORATION COMPLETE`, `PASS: Proven original K1 ARM64 restored`, `PASS: v0.5a BASE unchanged`, `PASS: Nine APK splits retained`, `PASS: Game build 555 retained`.

CRUCIAL status: K2.1 **no longer installed**; K1 exact signed APK restoration VERIFIED. Still AWAIT NEW IN-GAME K1 FIRST-BOOT ROSTER SCREEN or startup log to confirm K1 native filter runs again: expected one original 1-star Kirito master11001 localID1 LV70, `Characters: 1`, playable quests. Do not represent device gameplay as verified from install result alone. All K2/K2.1 Level1 attempts FROZEN pending different architectural review. DO NOT advise reinstallation, uninstall, clearing data, editing Party or backend roster. Next ask user to open app once and report whether Party→Member Selection `Characters: 1`; if still many, capture a fresh K1 tag-filtered first-boot log and diagnose before any further write.

## K2.1 REAL-DEVICE REGRESSION: FULL DUMMY ROSTER RETURNS; PRIORITIZE TESTED K1 RECOVERY (2026-09-30 SGT)

URGENT: User reports **K2.1 actually brought back every character**, whereas original K1 previously gave genuinely one Kirito and playable quests. New actual uploaded first-boot `SAOMD-R5K21-FirstBoot-20260930-005822.log` has 66 lines; at new K2.1 app PID 7982 from 00:58:32 it ONLY records repeated unrelated Growthbeat HttpURLConnection thread error and contains **no** `SAOMD_R5K1 pilot-init`, `filter-attached`, `dummy-construction-loop-complete`, or `SAOMD_R5K2` events for new PID 7982. Earlier PID6390 working K2 had explicit K1 filter and native vector `globalNativeCount:1`. This indicates K1 bootstrap did not run/was not logged in K2.1; compiled Frida17 Gadget script execution failure is a primary possibility but the specific mechanism is NOT proven, don't call it confirmed. User explicitly says all characters returned. Thus K2.1 is **REAL DEVICE FAIL REGRESSION**, despite source CI passing. DO NOT continue K2.1, do not ask for more broad logs or allow game Party edits/saves. User instructed to close SAOMD and leave save untouched. Do NOT claim that permanent native save/backend inventory changed; original K1 filtered offline dummy creation on boot.

Immediate safe recovery target: EXACT independently Android proven, full-screen playable R5 K1 signed ARM64 APK `C:\SAOMD-R5K1-KiritoOnly-ARM64-Test-R2\signed\split-01-aligned-debugSigned-aligned-debugSigned.apk`, SHA256 **af6a24925b07c5b9f96c2b15cf68b87bddb06333576176c3015ca329762f5413**. Actual installed before rollback **K2.1 SHA256 d2b8e1e5b3d06fc463d4e49db2ea35f4a2e875a8d15d1c858f746d4e111ca6fc** after separate authorization and previous postinstall pull; base v0.5a original SHA **9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b** and build555 nine split set. Never substitute old K2 (e6a... had LV70 and bridge/native fail) for K1. BEFORE proposed recovery execute fresh READ-ONLY preflight on serial `127.0.0.1:5595`: candidate K1 hash af6..., actual installed K2.1 hash d2b..., base 9bd..., nine distinct splits & build555; only after explicit new user authorization `RESTORE SAOMD R5 K1 ARM64 ON 5595` provide a single `adb install-multiple -r -p com.bandainamcoent.saomdeu <ONLY signed K1 ARM64>`, no uninstall, no pm clear, no device wipe, no auto retry/rollback. After restoration, independent pull check installed ARM af6..., unchanged base, nine splits and versionCode555, then log fresh K1 pilot events, screenshot `Characters: 1` and Kirito LV70, quests, and stop R5 Level1 experiments. This recovery should take priority over dynamic earned Asuna/Scout.

For future K2.2, user should NOT be asked to install ANY Frida-compiled standalone bundle without an independent off-device Frida Gadget loader compatibility/smoke test, K1 source-byte identical execution assertion and fail-closed prevention of full DummyDriver roster if hook does not arm. Prior K2.1 success on source mock was **NOT** device compatibility proof. Freeze K2.1 artifact release and document this incident. 

## K2.1 ACTUALLY INSTALLED ON USER 5595; FIRST-BOOT LV1/BRIDGE ACCEPTANCE NOT YET MEASURED (2026-09-30 SGT)

User successfully completed fresh read-only preflight 7/7 immediately before explicit separate authorization `INSTALL SAOMD R5 K2.1 ARM64 ON 5595`. Ran the guarded, **one** `adb -s 127.0.0.1:5595 install-multiple -r -p com.bandainamcoent.saomdeu <K2.1 signed ARM64 only>`; Android PM returned exact `Success`. Before/after read-only device pulls independently verified:
- Existing original v0.5a BASE SHA256 `9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b` unchanged.
- Installed OLD K2 predecessor SHA256 `e6a6544e42d040b5c675efcef4b3bb96aff57387cb4dff65395f790e24f5403e` verified just before single update.
- Installed NEW corrected K2.1 ARM64 SHA256 `d2b8e1e5b3d06fc463d4e49db2ea35f4a2e875a8d15d1c858f746d4e111ca6fc` independently verified from post-install `adb pull` device APK. 9 distinct installed split names retained, `versionCode=555` retained, no package uninstall or clear. User green banner `PASS: R5 K2.1 INSTALLED SUCCESSFULLY`, `PASS: Original v0.5a BASE unchanged`, `PASS: Correct K2.1 ARM64 installed`, `PASS: Nine installed APK splits retained`, `PASS: SAOMD build 555 retained`.

K2.1 build source, reviewed manifest & signed candidate SHA all independently passed Windows **9/9 Node tests**, original standalone verified K1 source pinned, explicit Frida17 Java bridge bundled. HOWEVER **first real K2.1 process boot and actual in-game genuine Level1 have NOT YET BEEN TESTED**. User previously submitted actual K2 prior version's **Level70** log with `original-v05a-bridge-unavailable` & `k2-native-hook-unavailable`, and K1 singleton still true. K2.1 is meant to fix original verified K1 native getter double opcode pin issue and bundle standalone frida-java-bridge; no unconditional forced server LV1.

Assistant now gave user exact Windows PowerShell first-boot logger:
```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
$adb="C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe"
$serial="127.0.0.1:5595"
$log=Join-Path (Get-Location) ("SAOMD-R5K21-FirstBoot-"+(Get-Date -Format "yyyyMMdd-HHmmss")+".log")
& $adb -s $serial logcat -v time -s "SAOMD_R5K1:V" "SAOMD_R5K2:V" "Frida:V" "frida:V" "AndroidRuntime:E" "libc:F" "DEBUG:E" "*:S" | Tee-Object -FilePath $log
```
User to start logger BEFORE full app launch (close from Android Recent Apps if already in process), open Town/Party/Member Selection (possibly open again if verification delayed)/Character Detail, inspect actual displayed Level and playable quest, Ctrl+C, upload startup `SAOMD-R5K21-FirstBoot-....log` and Party/Detail screenshots.

**Required evidence, do not preclaim:** K1 early `pilot-init`/`filter-attached`/construction completed `954/1/953/951/2`, original native vector one Kirito localID1; K2.1 `original-v05a-verifier-bridge-armed` (may be asynchronous original v0.5a verifier); `k2-native-protected-level-hook-armed`, then `original-v05a-owned-profile-validated` (actual backend authenticated one-owner Level1) AND `original-constructor-native-level-readback-pass nativeLevel1` OR `deferred-original-protected-setter-native-level-readback-pass nativeLevel1` when Member Selection triggers. Distinguish bridge **armed** from profile **validated**. If still Level70, examine safe enumerated failure events (e.g. `original-v05a-bridge-unavailable-java-bridge-not-bundled`, `original-v05a-bridge-java-class-hooks-unavailable`, `k2-native-hook-unavailable-...`), do NOT force raw Level1 or re-install. If one-Kirito preserved but auth never validates, original protected setter must intentionally remain LV70; backend side may need read-only verification of exact original v0.5a owned profile invocation without leaking credentials.

No new installation permission, retry, automatic rollback, Scout/backend changes, or data clear. Keep signed currently working device K2.1 until evidence directs next scoped fix. Detailed prior K2.1 root cause `docs/R5_R21_K2_LV70_REAL_DEVICE_FAILURE_K21_PLAN.md`.

## K2.1 COMPILED SOURCE ZIP INDEPENDENTLY PASSED; SIGNED K2.1 APK NOT YET BUILT/INSTALLED

After actual K2 on-device LV70 with two failed init events, corrected original code/Java bridge and created GitHub CI run **36577990561**, K2.1 source packaging and artifact upload BOTH SUCCESS. Downloadable actual CI artifact `SAOMD-R5-K21-Frida17-ProtectedLevel1-FIX-SOURCE.zip`, exact SHA256 **1cec5e00bc14cd64632d48aa9e5dcd8eee9f8f6b170f70480a7eb034c5bedc19**, size **113248 bytes**. This has 15 members: 13 JS/Python/docs/README sources plus `client/r5_k21_compiled_agent.js` and `client/r5_k21_compile_manifest.json`, ZIP CRC PASS. Frida17 Java-bundled agent is valid compiled 📦 VFS format (not plain Node JS), **286394 bytes SHA256 db391fb98b02d90f24803ff33d1f5b802349e1aa4f1683a47f7d8b496ef98122**; reviewed original ESM precompiler source SHA **8222655cc57b50582b9e2940731f0c8187a89661e3dc7d3ee526eff01218e4c0** and actual working original K1 standalone JS SHA **9e249ea1d9de05f687241ee8d45e9d3212383b650e2fd6fbd5796ce9497f0a34**. CI pinned `frida-java-bridge@7.0.13`, `frida-compile@16.4.1`, `@types/frida-gum@18.7.2`. One previous CI caveat fixed: frida-compile output begins a special `📦` VFS, so `node --check` on final compiled bundle is **invalid** even though the actual source and bundle are correct; tests use generated source precompile, VFS header/hashes postcompile. The official Java bridge legitimately internally calls Memory.patchCode and Interceptor.replace for ART, so blanket substring banning these in trusted bundled dependency is a false positive; own user agent source still disallows these calls precompiler. End-to-end newly downloaded exact ZIP independently extracted into fresh temp directory and **9 Node tests PASS**, actual `tools.build_r5_k21_level1_pilot.integrated_source(extracted root)` review PASS with SHA above (see current conversation container test). K2.1 package's own CI now tests this fresh extracted ZIP path before upload, not just original repo sources.

**ACTUAL USER DEVICE REMAINS INSTALLED K2 e6a6544e42d040b5c675efcef4b3bb96aff57387cb4dff65395f790e24f5403e with one Kirito genuinely LV70; no K2.1 signed APK, no new installation/user authorisation.** Next user can download K2.1 ZIP, SHA-verify/extract into existing Windows project and run 9 Node tests then `python -X utf8 -m tools.build_r5_k21_level1_pilot --v05a-base <working signed BASE> --installed-k1-arm64 <known successful signed K1 local original> --bundle C:\SAOMD-Bridge-Build --review-only`, then optionally `--build-only --output C:\SAOMD-R5K21-Frida17-VerifiedLevel1-ARM64-Test`; no ADB invoked. The K1 original APK is SOURCE predecessor only, user device actually K2; future fresh READ-ONLY preflight on 5595 must expect current K2 ARM64 **e6a...** (not K1 af6a...) and v0.5a BASE unchanged; new explicit one-time K2.1 install approval required AFTER new signed SHA reviewed.

## NEWEST — K2 ACTUAL LEVEL70 FAIL; K2.1 SOURCE CORRECTION BEING TESTED (2026-09-29 SGT)

**USER DID INSTALL K2 ON 5595**, after fresh seven-point read-only hash preflight and new explicit install authorisation; Package Manager `Success` and pulled ACTUAL installed K2 ARM64 SHA **e6a6544e42d040b5c675efcef4b3bb96aff57387cb4dff65395f790e24f5403e** PASS, BASE v0.5a SHA **9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b** unchanged, nine splits retained build555. So K2 is NOT just a candidate; it is installed. User then uploaded ACTUAL Android log `SAOMD-R5K2-FirstBoot-20260929-212618.log` + screenshot Party Kirito still **LV70**. Logs at new process PID6390 `SAOMD_R5K2 original-v05a-bridge-unavailable` first, then K1 `pilot-init`/`filter-attached`, then `SAOMD_R5K2 k2-native-hook-unavailable`. K1 original singleton worked: `dummy-construction-loop-complete attempts954 starter1 skipped953 forcedNull951 alreadyMissing2 exactOriginalSourceShape:true` and five native shared vector reads show `globalNativeCount:1, firstLocalId:1`, including real Member Selection. **K2 real native protected Level1 was NOT applied**; DO NOT claim otherwise or ask user to repeat this screenshot/log/preflight.

Root-cause static code audit: K2's `pinOriginal()` wrongly compares original RAW `GameApi` getter opcodes `0xDDA7F0/0xDDA7F4` *after* working K1's Frida `Interceptor.attach(base+0xDDA7F0)` has rewritten live entry; K1 already checked original exact opcodes before attachment, so K2 duplicate check rejects its own valid K1 interceptor. Patched `client/r5_k2_native_starter_level_source.js` commit **c02f5d2d** to drop ONLY the duplicate entry PIN while keeping original untouched direct `0x11AC684` caller proof, original protected level writer/reader opcodes. Added actual-conflict regression in `tests/test_r5_k2_native_level_mock.test.cjs` commit **348445b5**; generic K2 failure log changed to safe specific enumerated reason (tests adjusted commit **955f2f8d**).

Other defect: Original K2 autonomous raw Frida Gadget JS assumed global `Java.perform` exists. Official Frida17 says Java is no longer built into standalone script and explicitly requires `import Java from 'frida-java-bridge'` compiled by `frida-compile` (https://frida.re/docs/bridges/); exact original exception was suppressed, so this is high-confidence likely cause, not formally proven by original log. Added `tools/build_r5_k21_source.mjs` to prepend imported Java to exact hashed unchanged working K1+original same-thread v0.5a bridge+patched original protected setter, `tools/build_r5_k21_level1_pilot.py` source-attests compiled stand-alone agent and signs ONE ARM64 split ONLY in review/build-only mode with exact original v0.5a BASE + actual historically working signed K1 predecessor hash **af6a24925b07c5b9f96c2b15cf68b87bddb06333576176c3015ca329762f5413**. Original signed K1 used only as source baseline; actual installed device is currently K2 e6a.... No Android/ADB/Scout/backend/save actions in build tool. `client/r5_original_v05a_bridge_source.js` patched commit **0fc8939** to catch asynchronous Java.perform callback classloader errors without logging secrets. New standalone CI requires `frida-compile@16.4.1`, `frida-java-bridge@7.0.13`, `@types/frida-gum@18.7.2`, explicit `/// <reference types="frida-gum" />` source entry commit **8c93d94b**. CI K2.1 package/upload is being debugged; DO NOT ask user to download until actual CI artifact success.

Detailed evidence and architecture: `docs/R5_R21_K2_LV70_REAL_DEVICE_FAILURE_K21_PLAN.md` commit **25fa7986**. K2.1 package (when CI succeeds): `SAOMD-R5-K21-Frida17-ProtectedLevel1-FIX-SOURCE.zip` containing compiled Java bridge JS, original K1 source, source tests, new `README-R5-K21-Frida17-Level1-FIX-SOURCE.txt`; no APK/ELF/key. User should extract over existing `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test` and run one read-only review + build-only with `tools.build_r5_k21_level1_pilot`. Future K2.1 new signed candidate SHA must be reviewed against **CURRENT INSTALLED K2** e6a... and untouched BASE, nine splits, build555, THEN get NEW separate user authorisation for exactly one inherited ARM64 K2.1 update. Do NOT reinstall current K2, reset native save, force hardcoded LV1, merge 952 dummy chars or suggest another generic logging cycle. Only accept K2.1 LV1 after Android K1 count1, v0.5a actual verified profile, native protected Level getter readback1 and in-game screenshot/quest proof.

## NEWEST R5 R20 — K2 AUTHENTICATED NATIVE LEVEL1 SOURCE, FULL SIGNED BUILD-ONLY WINDOWS TOOL & SINGLE SOURCE ZIP PREPARED (2026-09-29 SGT)

Previously user ACTUALLY proved installed K1 on 5595: original 1★ Kirito only, native count1/local ID1, Town/Party/Member Selection footer `Characters 1`, quests functioning; the installed signed K1 ARM64 SHA `af6a24925b07c5b9f96c2b15cf68b87bddb06333576176c3015ca329762f5413`, inherited v0.5a BASE `9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b`. K1 native Kirito **Level70**, source K1 agent SHA `9e249ea1d9de05f687241ee8d45e9d3212383b650e2fd6fbd5796ce9497f0a34`. **NO new Android installation during R20; keep current K1 working untouched.**

NEW verified from exact previously user-uploaded ORIGINAL historical `split_config.arm64_v8a.apk` ELF SHA `71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952`: original DummyDriver call `0x12BE1F8 BL 0xC6F510` (actual setter), `MOV W1,W0` at 0x12BE1F0 and `MOV X0,X25` at 0x12BE1F4; setter `0xC6F520` locates protected level char+0x70, `0xC6F524 BL 0xB383D8` performs ORIGINAL protected writer, `0xC6F52C BL 0xC6F044` recomputes native character stats (internally reads native Level getter 0xB2D224 and master0xB2C9D0), and `0xC6F53C` branches to native `0xC6F1C0` finaliser. Exact original AArch64 machine words pinned in `client/r5_k2_native_starter_level_source.js`, separate detailed `docs/R5_R20_K2_ORIGINAL_NATIVE_LEVEL1_AUTH_SOURCE.md` commit **d6458465**. This uses ORIGINAL protected setter, **not** raw write to char+0x70 or LV1 UI label patch.

K2 actual new source modules committed directly to `codex/personal-backend`:
- `client/r5_k2_verified_starter_gate.mjs` commit **d3cccd77**: can change native original Kirito from 70→1 ONLY if **the original existing v0.5a same-thread verifier bridge** captured a fresh complete same-account one-owned profile with rarity1 Kirito master11001 backend Level1 and Party slot1 Kirito. If profile missing/stale/Level2+/owned N2+/wrong Party, no guessed reset/overwrite.
- `client/r5_k2_native_starter_level_source.js` commit **36834ed3**: run exact original constructor-level setter argument replacement for Kirito only; native protected readback verifies actual1. Because original v0.5a profile may arrive AFTER DummyDriver construction, K2 conservatively keeps working K1 LV70 and defers one original `NativeFunction(0xC6F510)` protected setter to the next *actual K1 verified game-native Member Selection* accessor at original `0x11AC684`, only with verified latest epoch/snapshot, shared original character vector exactly ONE native Kirito localID1/master11001 and old level70. Never raw protected-memory writes; never call original setter from Java worker/timer; native stat recomputation happens in original setter. May need Member Selection to see actual LV1 after startup; if profile never verifies, original LV70 intentionally remains. **Not yet actual Android K2 tested.**
- `tools/build_r5_k2_integrated_source.mjs` commit **78d9efd2**: deterministic single Frida source of original R5 v0.5a validator + original verified Java bridge + exact K1 original source SHA **9e249...** + K2 pure gate + K2 native source, refusing K1 drift or unexpected export/Scout/writes.
- `tools/build_r5_k2_level1_pilot.py` commit **85fd8a9c**: `--review-only` and `--build-only` ONLY, pins exact currently user-installed K1 signed ARM64 SHA **af6a...**, v0.5a BASE SHA **9bdc...**, original ELF, K1 embedded agent SHA, original cert **1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953**, signs ONE new ARM64 split by replacing ONLY `lib/arm64-v8a/libsaomd_boot.js.so` with new full K2 verified source and byte-compares ALL other native/Gadget/config/manifest members. NO ADB, install, uninstall, backend or save actions; signing must use user-local Windows previous pinned signer.
- Tests: `tests/test_r5_k2_verified_starter_gate.test.mjs` **3 PASS**; `tests/test_r5_k2_native_level_mock.test.cjs` **5 PASS** (original constructor native level, late authenticated Member Selection protected write, no stale/Level2 or broad callsite, modified opcodes K2 fails safely preserving K1), `tests/test_build_r5_k2_level1_pilot.py` **4 PASS** and genuine combined source Node syntax check. CI workflow at **b095c138** run **36573182413 FULL SUCCESS**, including Python & client K2 suites, original K1 SHA guard and integrated deterministic agent. Separately independently tested EXTRACTED final source archive locally: 4 Python, 8 Node PASS, generated JS SHA `39a54f9ee09ce6e810cde992b2643d71f4a028654aeb8e5b084ba8dead20e282`, exact source manifest & K1 sha roundtrip PASS (see active working artifact).
- ONE NEW DOWNLOADABLE SOURCE-ONLY ZIP generated CI run **36573452068** (package/upload steps SUCCESS): `SAOMD-R5-K2-OriginalNative-Level1-SOURCE.zip`, independently unwrapped to exact working sandbox path `/mnt/data/SAOMD-R5-K2-OriginalNative-Level1-SOURCE.zip`, SHA256 **044b3a8ff78193eb5a2b3c597c32beeecfbd4799919a20955c08ab6f7f04f9e4**, size 32,264 bytes, 12 source/doc members + manifest, ZIP CRC PASS, **no APK/ELF/signer/credential**, source manifest combined JS SHA as above. Source packaging module `tools/package_r5_k2_level1_source.py` commit **01b5b50c**, README `README-R5-K2-OriginalNative-Level1-SOURCE.txt` commit **dcf0d12a**, CI upload addition **08b304f9**. Confirm full CI run36573452068 conclusion when reporting full workflow outcome (source/tests/package steps already passed).
- README contains FULL Windows CD/extract/review/sign build-only commands. The user's existing K1 Windows predecessor is `C:\SAOMD-R5K1-KiritoOnly-ARM64-Test-R2\signed\split-01-aligned-debugSigned-aligned-debugSigned.apk`; existing original v0.5a BASE source same prior path. One NEW potential output `C:\SAOMD-R5K2-GenuineKiritoLevel1-ARM64-Test\signed\split-01-aligned-debugSigned-aligned-debugSigned.apk` only after user runs reviewed K2 build.

Next: User may download/extract K2 ONE source overlay over existing `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test`, run Node/Python source tests, then `python -X utf8 -m tools.build_r5_k2_level1_pilot --v05a-base $base --installed-k1-arm64 $k1 --bundle C:\SAOMD-Bridge-Build --review-only`, then optionally `--build-only --output C:\SAOMD-R5K2-GenuineKiritoLevel1-ARM64-Test` for signed NEW K2 hash report. **NO new install permission has been given**; after signed K2 candidate must do actual K1-on-5595 fresh read-only preflight and obtain NEW explicit one-update authorization. K2 Android acceptance will need genuine Level1 native readback and screenshot Party/Detail & quest test. K3 dynamic earned Asuna/N-character source remains FOLLOW-UP; not included in K2. DO NOT revert K1 or ask old K1 logs again.

## NEWEST R5 R19 — ACTUAL ANDROID ONE-KIRITO NATIVE EXPERIMENT **SUCCESS**, TOWN/PARTY/MEMBER SELECTION COUNT1, QUEST WORKS (2026-09-29 SGT)

**THE USER'S CENTRAL K1 HYPOTHESIS IS NOW ACTUALLY PROVEN IN GAME**. Existing authorized/current R5 K1 signed ARM64 SHA `af6a24925b07c5b9f96c2b15cf68b87bddb06333576176c3015ca329762f5413` is installed on BlueStacks `127.0.0.1:5595`, with unchanged v0.5a BASE and nine splits. User uploaded three SCREENSHOTS Town/Party/Edit Party and actual full K1 first-boot Logcat `SAOMD-R5K1-FirstBoot-20260929-204919.log`. Actual logs: early `pilot-init`/ `filter-attached`; at 20:49:39 `dummy-construction-loop-complete` `attempts:954, starter:1, skipped:953, forcedNull:951, alreadyMissing:2, exactOriginalSourceShape:true`; five original GameApi+e0 direct caller reads at `0xe91590`, `0x11b4c40`, `0x11aa35c`, `0x11ac684`, `0xdac434` EACH `globalNativeCount:1, firstLocalId:1, oneKiritoExpected:true`. Second `dummy-construction-loop-complete` at 20:53:51 same exact counts. User confirms: Kirito displays normally in Town; Party ONLY Kirito in slot1, LV70; Edit Party Member Selection ONLY Kirito shows footer `Characters 1`; user ALSO entered and played quests successfully. Thus **constructor-level filtering of original DummyDriver achieves one genuine Kirito across already-tested actual native Party/Member Selection without six per-screen UI patches**. No new character added and no Level1 yet. Original full 955-master character catalogue untouched; all Scout/draw disabled. No reinstall, redo of 5595 preflight or old R4 traces needed.

One early log entry `growthbeat-thread FATAL EXCEPTION: GrowthbeatException Failed create HttpURLConnection` at 20:49:28, but same PID subsequently completes K1 source and native count reports, and user played quests. Causality to K1 not established; track separately if it harms future starts. Source-of-truth detailed new doc `docs/R5_R19_REAL_K1_KIRITO_ONLY_ANDROID_PASS.md` commit **cd450e5d**.

**NEXT REAL ENGINEERING (R5 K2)**: (1) original one-star Kirito11001 currently truly native LV70 — hydrate authenticated backend server Level1 by original protected native setter RVA `0xC6F510` with correct actor context, never raw write to `char+0x70`, and verify genuine native HP/ATK/DEF/quests; (2) dynamic append ORIGINAL authentic additional `UserCharacter` objects for newly earned backend owned master IDs, after source-kirito single bootstrap, with Party/Favourite preserved; never import old 952 or truncate 955 source masters. Scaffold backend N-owned source already in R17. This needs targeted original native construction/hydrator coupling, NOT broad UI tracing. Build source/mock test K2 before any next real device change; pinned currently installed K1 ARM64 as predecessor, fresh read-only 5595 preflight and new exact user authorization. **No further user action required yet.**

## R5 K1 USER WINDOWS INSTALLED-APK VERIFY SUCCESS; NEXT FIRST-BOOT SCREEN ACCEPTANCE (2026-09-29 SGT)

User gave explicit **`INSTALL SAOMD R5 K1 ARM64 ON 5595`** authorization for EXACT signed K1 ARM64 SHA **af6a24925b07c5b9f96c2b15cf68b87bddb06333576176c3015ca329762f5413**. User ran dedicated single-update PowerShell containing fresh real-device read-only preflight then **exactly one** `adb -s 127.0.0.1:5595 install-multiple -r -p com.bandainamcoent.saomdeu <one K1 signed ARM64>`. User's full output:
- PASS exact new K1 candidate verified, correct 5595 connected, nine installed splits, build555;
- read-only pulled installed old BASE **9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b** and old R4.4 ARM64 **538f2a792e7119919928d305c7a928401bcf5eceb53b2212dadbbd5dc4f3a3a1** hashes both PASS;
- package manager reported **`Success`** on ONE install attempt;
- post-install read-only pulls/sha PASS original unchanged BASE and actual installed NEW signed K1 ARM64 **af6a24925b07c5b9f96c2b15cf68b87bddb06333576176c3015ca329762f5413**; nine installed split names retained and package version555 unchanged.
- User sees final green banner `PASS: R5 K1 INSTALLED SUCCESSFULLY`, `PASS: v0.5a BASE unchanged`, `PASS: K1 ARM64 verified on device`, `PASS: Nine installed splits retained`, `PASS: SAOMD build 555 retained`.
Thus **K1 has been actually installed on 5595**, not merely signed; DO NOT tell user to install again. No install retries/rollback, game data clear, old APK reinstallation or backend writes needed.

Critical remaining truth: **NO FIRST-BOOT/KIRITO-ONLY RUNTIME LOGS OR VISUAL SCREEN PROOF YET**. Assistant already gave user next PowerShell log recorder:
```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
$adb = "C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe"
$serial = "127.0.0.1:5595"
$log = Join-Path (Get-Location) ("SAOMD-R5K1-FirstBoot-" + (Get-Date -Format "yyyyMMdd-HHmmss") + ".log")
& $adb -s $serial logcat -v time -s "SAOMD_R5K1:V" "AndroidRuntime:E" "libc:F" "DEBUG:E" "*:S" | Tee-Object -FilePath $log
```
First start log capture BEFORE full SAOMD app-process fresh launch on 5595; if already opened since install, close via Android Recent Apps, reopen normally, do NOT clear storage. Open Town→Party→Member Selection→Character Detail, ideally provide screenshots at Party & Member Selection and log file after Ctrl+C. Agent should emit `pilot-init`, `filter-attached`, `dummy-construction-loop-complete` expecting `attempts:954,starter:1,skipped:953,forcedNull:951,alreadyMissing:2,exactOriginalSourceShape:true`, and original GameApi+e0 getter `shared-original-character-vector-read` expecting count1/localID1. If `pilot-unavailable`, no callbacks, zero count or game crash, treat as decisive failed experiment; investigate specific issue, DO NOT claim native/visual success. Even count1 is not Party/Town proof until screenshots.

K1 intended only original 1star Kirito master11001 via original native DummyDriver missing-master skip; native temporary original level70, backend-authoritative level1 and earned-character dynamic append are later tasks. Scout and charged draws OFF. Preserve account/backend and current installation. Avoid unnecessary further R4 tracing/reinstall when first test evidence pending.

## R5 K1 USER WINDOWS SIGNED CANDIDATE PASS (2026-09-29 SGT; reported by user)

User downloaded/extracted source HOTFIX R2 to existing `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test`; checked exact hotfix download ZIP hash; Windows Node original K1 mock tests **5 PASS/0 FAIL**, Python builder tests **9 PASS**. Actual `--review-only` validated exact pinned previously signed v0.5a BASE + actual signed R4.4 ARM64 + original native game + Gadget container + same signing certificate. Critical R2 fix validated: original R4.4 Frida script stored under `lib/arm64-v8a/libsaomd_boot.js.so` (not a `.js`-suffix APK entry); original signed builder's `SCRIPT_PATH` now used and previous known embedded agent SHA remains guarded.

User then successfully ran `python -X utf8 -m tools.build_r5_kirito_only_pilot --v05a-base $base --r44-arm64 $arm --bundle C:\SAOMD-Bridge-Build --output C:\SAOMD-R5K1-KiritoOnly-ARM64-Test-R2 --build-only`. Builder signed **exactly ONE K1 ARM64 test candidate**; output path `C:\SAOMD-R5K1-KiritoOnly-ARM64-Test-R2\signed\split-01-aligned-debugSigned-aligned-debugSigned.apk`; **new signed K1 ARM64 SHA256 af6a24925b07c5b9f96c2b15cf68b87bddb06333576176c3015ca329762f5413**, original predecessor installed R4.4 ARM64 SHA **538f2a792e7119919928d305c7a928401bcf5eceb53b2212dadbbd5dc4f3a3a1**, inherited v0.5a BASE SHA **9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b**, signing cert **1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953**, embedded K1 pilot SHA **9e249ea1d9de05f687241ee8d45e9d3212383b650e2fd6fbd5796ce9497f0a34**. Original game ELF SHA **71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952** preserved. Report `r5-k1-kirito-only-build-report.json` says original master catalogue unchanged, Scout/charged draws disabled, backend not contacted, no native save direct builder edit, `actually_installed:false`, `device_verified:false`, `separate_explicit_install_approval_required:true`.

NEXT: supply user ONE fresh READ-ONLY actual `127.0.0.1:5595` preflight: confirm new local signed APK hash af6a..., current nine installed pm paths/build555, pull ONLY currently installed BASE+ARM64 to unique TEMP folder and verify installed known BASE 9bdc... and ARM64 R4.4 538f... SHA. NO installation/ADB push/clear/restart/backend/Scout. If preflight passes, obtain NEW user exact specific authorisation for ONE inherited K1 ARM64-only update; prepare guarded installer using exact hashes/cert with no automatic retry or rollback. After separately authorised install, full app-process fresh launch before DummyDriver construction and screenshot Town → Party → Member Selection → Character Detail, capture `SAOMD_R5K1` events. Expected only ORIGINAL master11001 Kirito, native localId1 and global one-character source, **Level70 still intentional in K1**. Do not claim Party screen works before real screenshot. Keep current working install unchanged until approval.

## NEWEST R5 R18 — ACTUAL ORIGINAL DUMMYDRIVER ONE-KIRITO BOOT-SOURCE PILOT CONNECTED; PARTY/TOWN VISUAL TEST STILL NEEDS REAL ANDROID (2026-09-29 SGT)

User: "ok connect it, maybe let kirito become the only character and lets see if in party and in screen will it changed to just the kirito a not". Implemented a NARROW **actual Frida-original-code hook**, rather than a fake JSON-only/six-screen filter, for one temporary starter-only native test. Source `client/r5_kirito_only_dummy_bootstrap_pilot.js` commit **f910f304**, guard/fixture fixes **556fdf04**, **e7953ed2**. Using the already recovered exact ORIGINAL 38,381,824-byte build555 ARM64 ELF (SHA 71926f0e...), disassembled and pinned original direct source: `0x12BE088 MOV W1,#1` selects original DummyDriver character rows; `0x12BE104 BL 0xB31CF4` master lookup; **the original missing-master branch `0x12BE10C CBZ X26,0x12BEC38` already SKIPS construction**, and local/native owned ID at 0x12BEC30 increments only for successful construction. On return ONLY from `0x12BE108` (the original DummyDriver callsite), the K1 pilot lets genuine original one-star **Kirito11001** native master pointer through, and makes non-Kirito successful lookup results NULL so the game's **own original missing-master branch** skips other sample characters. No global GameApi vector-pointer write, no manual native object delete, no `character.bin` change, no raw integrity-protected Level write, no account/HTTP/Scout call. This approach is TEST-ONLY and does not yet append earned backend characters. Separate original R17 fully source-schema slim `infinity_used_ids.bin` candidate remains available but is NOT required in first K1 runtime experiment.

Original `infinity_used_ids.bin` has 954 type1 source rows = 1 Kirito and 953 other samples; 2 of 953 are already missing source masters, so expected actual diagnostic: `attempts=954,starter=1,skipped=953,forcedNull=951,alreadyMissing=2,exactOriginalSourceShape=true`. Narrow loader loop completion original RVA **0x12BEC44** instrumented. The pilot additionally observes original `GameApi+0xE0` std::vector through the 21 pinned original `0xDDA7F0` caller RVAs only, reports per-site `globalNativeCount` and `firstLocalId`; expected when new source builds: **count1 and localID1 (Kirito used to be localID71 in original offline952)**. These are ORIGINAL NATIVE source observations, not visual UI proof. User must screenshot actual Town, Party, Member Selection and Character Detail after later authorised install to see whether they automatically follow this shared roster, or need a specific additional fix. For experiment Kirito remains original DummyDriver **LEVEL70 intentionally**; later apply real backend Level1 through original setter `0xC6F510` ONLY after this roster question is answered. If `filter-attached` appears too late (no 954 constructor callbacks) or another screen uses cached/independent source, report as test limitation, not K1 success.

**Source/mock tests:** `tests/test_r5_kirito_only_dummy_bootstrap_pilot.test.cjs` (commit **441038e6**, corrected mock constructor/variable commit **8a6387b6**): tests exact scoped lookup, 954 original source rows -> one surviving Kirito, 951 forced skips plus 2 already absent, shared global vector count1/local1, unrelated lookup untouched, bad original opcodes fail-closed, duplicate Kirito and late attachment do NOT claim visual success. Whole workflow for **8a6387b6 run36558883404 FULL SUCCESS**. Some intermediate CI runs failed solely due to test mock logger defined with an arrow function incompatible with `new NativeFunction`, and typo `h` vs `hook`; both corrected, latest green.

**Signed test candidate helper, no install:** `tools/build_r5_kirito_only_pilot.py` commit **9009ab1e** has only `--review-only` and `--build-only`. Pins installed v0.5a signed BASE SHA `9bdc021c...`, installed R4.4 signed ARM64 SHA `538f2a79...`, original full ELF SHA `71926f0e...`, previous R4.4 embedded agent SHA `9ec608fa...`, signing cert `1e08a903...`, and user's existing pinned `signer.jar`. Stages exactly one new signed ARM64 split with this K1 script as ONLY non-signature changed archive entry; original game/Gadget/config/manifest and all other entries preserved byte-for-byte. `tests/test_build_r5_kirito_only_pilot.py` commit **7ade8ae2** covers source scope and synthetic ZIP. Original actual signed R4.4 + signer exist on USER'S Windows PC and are not present in GitHub/container: this step has NOT locally signed any new Android APK, has NOT installed to BlueStacks or contacted backend. Read-only fresh actual `127.0.0.1:5595` nine-split preflight + **new explicit one-install approval** needed AFTER sign/report. Protect current user account/save (prefer disposable clone where practical); no uninstall/clear, no automatic retry/rollback.

**Single source overlay for user when real build is appropriate:** `README-R5-K1-KiritoOnly-Test.txt` commit **640b97fd**, doc `docs/R5_R18_KIRITO_ONLY_NATIVE_BOOT_TEST.md` commit **48bbe65d**, `tools/package_r5_kirito_only_pilot.py` commit **5c4826ef** makes `downloads/SAOMD-R5-K1-KiritoOnly-Test-SOURCE.zip` with ONLY six source/doc files + SHA manifest; workflow addition **b93c5e39** uploads it as `SAOMD-R5-K1-KiritoOnly-Test-SOURCE` Actions artifact after tests. Check latest workflow/ZIP result before claiming source package green. No original APK, ELF, credential or signing key bundled.

**Next:** If new package CI passed, give user its GitHub Actions artifact link and ONLY build/review (NOT install) commands already inside README, working over existing `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test` and using signed R4.4 in `C:\SAOMD-v0.5b-R44-Receiver-Observer-ARM64-Delta\signed\...`. Review/BUILD produces exact new signed K1 SHA report; THEN actual5595 read-only fresh preflight and ask separate explicit approval for ONE ARM64 inherited update; THEN start whole game process before DummyDriver loader and inspect Logcat `SAOMD_R5K1` plus actual four UI screenshots. Only AFTER this test may decide whether common roster fixes Party/screen or a residual screen is independent. Need not revisit old R4 evidence or request original ELF/receiver ZIP. Existing working installed v0.5a BASE + R4.4 ARM64 on 5595 unchanged; Scout OFF, existing backend inventory/diamonds/journal untouched; **no live Android Party/Town visual success has yet been observed**.

## NEWEST R5 R17 — USER-DIRECTED PIVOT TO *ONE ORIGINAL KIRITO DUMMYDRIVER SEED*, DYNAMIC AUTHENTICATED N-OWNED MODELS (2026-09-29 SGT)

User correctly proposed a much simpler direction than indefinite all-six-UI tracing: convert/use the original master BIN as JSON, make offline DummyDriver initially hold ONE actual default Kirito, then add only genuinely acquired characters. This is now the **preferred R5 design**. Distinguish two source roles: original `character.bin` has **955 genuine master records** and MUST remain complete/unchanged to support future Scout/Asuna; original `infinity_used_ids.bin` is DummyDriver's static source and has **954 type=1 character entries** (2 nonexistent masters skipped =>952 generated objects). Kirito11001 was the old DummyDriver local-owned ID71 Level70, because original level formula is rarity max+20, NOT an actual starter save. Filter the *bootstrap source* to only Kirito11001 (953 unrelated type1 entries removed), preserve ALL noncharacter table rows. Do not shrink/delete full master data or merge old 952 objects into a fresh account.

**New actual implementation directly on `codex/personal-backend`:** `tools/r5_slim_dummy_roster.py` commit **78f2acc2**, tests `tests/test_r5_slim_dummy_roster.py` commit **e142a093**. `slim_dummy_seed(originalIds,all955Masters)` produces one-Kirito JSON source and explicitly records original no-change generated Kirito Level70 and original native setter `0xC6F510` at `0x12BE1F8`: to obtain actual Level1 use original setter with server Level, NOT an unused JSON Level key nor raw write to integrity-protected `char+0x70`. `plan_backend_owned_native_roster(profile,masters)` produces N desired native characters from authenticated backend owned inventory, proper source rarity/level, independent backend/master/temporary native ID, actual Party/Favourite; future earned Asuna appended; if user later legitimately sets Asuna Party1/Favourite/levels Kirito up, preserve that. No old offline 952 automatic import, no unowned master. Requires original v0.5a current-same-account verifier externally, doesn't make credential itself.

**Further substantive source work:** exact simple original-schema FlatBuffer encoder `encode_slim_infinity_ids` commit **fc3a028f** emits a SEPARATE new slim binary candidate; does not overwrite original `split_InstallTimeAssetPack/assets/infinity_used_ids.bin` or `character.bin`. New roundtrip/invalid-field tests commit **0ccbd57f** against existing repo `tools.flatbuffer.Decoder` + `fb/infinity_used_ids.schema`. `.github/workflows/backend-tests.yml` commit **ae69d055** after original verified asset decode checks ORIGINAL binary + canonical decoded SHA256, exact 955 masters/954 original character sources, generates `decoded/r5_slim_dummy_bootstrap_source.json` and `decoded/r5_slim_infinity_used_ids_candidate.bin`, then original-schema roundtrip; generated in existing `saomd-personal-data` CI artifact. Original source-only test/JSON CI runs **36557339121** and **36557369665** full SUCCESS. Check latest bin-encoder workflow **36557683154** completion before claiming that it succeeded end-to-end. Human explanation `docs/R5_R17_ONE_KIRITO_DUMMYDRIVER_REPLACEMENT_PLAN.md` commit **d4a0361e**.

**Remaining much smaller Android engineering work under this direction:** (A) confirm patched user-supplied slim **candidate** is consumed at DummyDriver construction (rather than original cached asset); original master 955 unchanged. (B) supply authenticated starter/backend Level to original setter `0xC6F510` during construction, then dynamically instantiate/append/sync N original `UserCharacter` models via original safe native constructor/hydrator (existing scout hydrator `0xC70DD4` is a grounded candidate but not yet proven complete native registration); keep Party/Favourite from current profile, don't reset to starter, don't import global 952. (C) ensure Scout pool still draws from FULL master catalogue, not one-owned roster; Scout/charged draws OFF initially; do NOT delete `scout-live-journal.sqlite` or any legacy backend profile. (D) one game acceptance of Kirito-only Level1 -> earn/append Asuna -> Party/Favourite -> relaunch; only investigate specific residual screens if game has a secondary roster source. Thus do NOT keep scanning five other screen entrypoints ahead of proving one common source approach. Still require user-specific separately approved exact APK/asset update and pinned actual5595 preflight before any installation.

**Safety/state:** existing working v0.5a BASE + R4.4 ARM64 NINE-split `127.0.0.1:5595` untouched; ZERO ADB, user-device installs, live backend writes, native/save modifications, Scout, charged draw, or signed R5 candidate. New slim BIN candidate is source/generated CI artifact, NOT installed game. `readyForUserApkInstall:false`. User does NOT need to download or rerun old R4 receiver evidence. Retain R16 full exact original ELF reference for targeted constructor/level setter, not blanket UI tracing.

## NEWEST R5 R16 — MISSING FULL ORIGINAL ELF FOUND IN ALREADY UPLOADED LIBRARY; REAL STATIC SCAN COMPLETE (2026-09-29 SGT)

User: "continue SAOMD read on it first". Read this handoff and checked actual branch head: prior R15 checkpoint `e4d26d77`; complete CI run `36551700892` SUCCESS (intermediate old 8-input test fixture failures resolved). Crucial discovery: the **previously uploaded Library** `/split_config.arm64_v8a.apk` is the missing original historical build555 ARM64 split, NOT the currently installed patched R4.4. APK SHA `3bca0af7d4ef762ca7059a4acabd41add75501cf466a3e7ce3c1d8a68ec633e8`; `lib/arm64-v8a/libcocos2dcpp.so` byte size **38,381,824** and SHA `71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952` **exactly matches the historical ELF originally pinned in R12/R13**. NO new user upload is needed; do not ask them again for full original ELF or R5 24KiB receiver evidence.

Actually ran independent read-only full ORIGINAL ELF64 LE AArch64 executable segment BL scanner locally (not on Android), verified **13/13** pinned native direct callsite/targets, 416,246 BL instructions, original GameApi global getter `0xDDA7F0` **21** direct callers, original local copy `0xCB060C` **11**, native Level getter `0xB2D224` **938**, master getter 1,363, Level UI setter `0x1020C84` **15**, common receiver `0x11ABC4C` **exactly 2 DIRECT callers** `0x11B9DB4` and `0x11B9EBC` (separate original virtual BLR MemberSelection call not counted). 11 bounded Level getter→UI setter proximity pairs listed, NOT all safe UI ownership. Created direct source-backed concise report `docs/R5_R16_VERIFIED_FULL_ORIGINAL_ELF_STATIC_EVIDENCE.json` commit **abf0d17a** and full explanation `docs/R5_R16_ORIGINAL_FULL_ELF_RECOVERY_AND_PROTECTED_LEVEL_READER.md` commit **3b1056e1**.

**NEW REAL ORIGINAL LEVEL GETTER BODY DISCOVERY:** LLVM original disassembly `0xB2D224..0xB2D29C` confirms `readLevel` checks protected integer integrity via helper `0xB2D2A0`, reconstructs protected 32-bit value through XOR/byte operations and branches to `exit@plt` on invalid check; this getter is NOT a gameplay stat scaling formula. `char+0x70` is not a bare safe Level integer and cannot simply be overwritten with 1. Real protected constructor/writer, gameplay-native hydrated Level1 and stats remain unproven. Independent original ELF also exposes sibling local-copy/filter/sort path `0x11A91FC` -> `0x11A9208` -> `0x11A9234` -> `0x11A9240` -> virtual BLR `0x11A9254` vtable **+0x740**; previously observed R4.4 MemberSelection path `0x11AC684` -> `0x11AC690` -> `0x11AC6BC` -> `0x11AC6C8` -> virtual BLR `0x11AC6DC` vtable **+0x760**. Do NOT activate the +0x740 path or assign its screen without actual evidence. Original global 952-character DummyDriver vector unchanged.

**Next engineering priorities:** now that actual full ELF exists, use original bounded native callgraph to (1) prove other five native screen owners/owned counts; (2) trace original protected Level writer/constructor, native playable Level1/stat scaling/battle model safely, not cosmetic labels; (3) prove original Party/Favourite UI confirm callbacks and current credential revisioned PUT/fresh verification; (4) only after actual candidate ready, exact signed one-split build/read-only actual5595 nine-split preflight, NEW separate user's explicit one-update authorization, six-screen/relaunch acceptance. These are four substantive gates, not four guaranteed messages. Existing v0.5a BASE + R4.4 ARM64 nine splits installed on `127.0.0.1:5595` unchanged; NO ADB/device interaction, backend calls/SQL, native save/global roster mutation, signing/install, Scout or charged draws. No intermediate user download required. `readyForUserApkInstall:false`. Check new commits' workflow CI before declaring full R16 CI green.

## NEWEST R5 R15 — ORIGINAL KIRITO11001 GAME STATS NOW INSIDE *ACTUAL COMBINED R5 SOURCE* (2026-09-29 SGT)

User: "okay continue". Work pushed directly to GitHub `codex/personal-backend`, NO user downloads, ADB/BlueStacks, backend calls/SQL writes, saved data, APK signing or install. Working pinned v0.5a BASE + R4.4 ARM64 nine-split `127.0.0.1:5595` UNCHANGED; Scout/charged draws OFF.

**Real implementation:** The R14 exact `character.bin` / 955-character master11001 original stat proof (SHA `9c943292b9e838e2824a8223e86486563cf320d61ba06d348c815d09cafcbbcf`, `docs/R5_R14_ORIGINAL_KIRITO11001_CATALOGUE_REFERENCE.json`) was previously a stand-alone pure data module. `tools/build_r5_integrated_source.mjs` commit **c1771de4** now ASSEMBLES **10 REAL inputs** (previous 8 + `client/r5_original_kirito_stat_reference.mjs` + exact JSON) into one isolated, deterministic, Frida-compatible R5 source pilot, calls original source hash+stat validator BEFORE assembly and stops if HP/Attack/Defence/raw catalogue stats/hashes drift. The embedded `globalThis.SAOMDR5OriginalKiritoStats` is an isolated lexically scoped source/proof provider and has no network/device mutation functions. `client/r5_combined_native_source_pilot.js` commit **619d54ff** adds internal-only `readAuthenticatedStarterStatReference()`: uses SAME original v0.5a verified epoch + FULL pinned original native scanned inventory/ownership and same-epoch owned-only scene to link original immutable Kirito11001 rarity1/server level1 with actual local-native identity71 and the exact HP1090/2708/3369, Attack263/655/815 and Defence211/525/653 source structs, without forcing later Party leader back to Kirito, and rechecks epoch/ALL original pointer and identity values AFTER lookup. Missing verifier/native index, refreshed account, changed in-place/global roster and disposed bridge fail null. New explicit gate `actualPlayableNativeLevel1StatFormulaVerified:false` and existing `readyForUserApkInstall:false` remain **false** (original DummyDriver character still internal Level70; catalogue base_value is NOT proven actual playable Level1). No original native memory writes or credential handling.

Tests: `tests/test_r5_integrated_source_builder.test.mjs` commit **096eb3eb** updates deterministic components length 8→10, checks original stat source+proof inside one generated bundle and invalid source proof fails assembly; `tests/test_r5_combined_native_runtime_mock.test.mjs` commit **ee0d5ed5** adds 4 native runtime mock regressions (genuine original current Kirito, later Asuna Party1/Favourite unchanged, missing/stale source/index, epoch switch inside native lookup and disposal). **GitHub Actions R15 runs 36551463383 (builder tests) and 36551503330 (combined mock) had client-test steps SUCCESS**, full workflow completion still needs check. Human details `docs/R5_R15_ORIGINAL_STAT_IN_COMBINED_NATIVE_SOURCE.md` commit **1004434c**. Earlier intermediate commits c1771de4/619d54ff CI failed solely before the old hardcoded 8-components test fixture was updated; do not imply unresolved actual R15 tests if latest runs succeed.

Remaining FOUR actual Android release requirements unchanged: (1) remaining genuine original UI screen and count ownership, (2) genuinely playable Level1/stat/native character model/scaling now with correctly sourced raw stat structs, (3) Android Party/Favourite button/current-credential revisioned PUT/fresh verifier, (4) pinned exact signed R5 candidate + actual5595 read-only nine-split preflight + NEW specific explicit user one-update approval and real six-screen/relaunch acceptance. Missing FULL historical original ARM64 `libcocos2dcpp.so` needed to verify original protected Level getter/gameplay and remaining screen/control code, not available in current chat/repo. Do NOT ask to resend already-uploaded 24 KiB receiver evidence or repeat R4.x logs. No speculative native writes/Level formula.



## NEWEST R5 R14 — ORIGINAL ONE-STAR KIRITO11001 MASTER STATS ACTUALLY RECOVERED FROM REPO 955-CHARACTER ASSET (2026-09-29 SGT)

User said "ok continue". Work directly in GitHub `codex/personal-backend`, no intermediate user ZIP/BlueStacks action, no backend write/install. **Important new source discovery**: the repo ALREADY has original `split_InstallTimeAssetPack/assets/character.bin` (16,772,248B), `fb/character.schema`, `tools/decode_assets.py`; original master character stat schema includes inline `stat{base_value,max_value,limit_break_max_value}`. Earlier converter report already records 955 original character master entries. Built `tools/r5_original_character_reference.py` commit **9c89a686** to consume existing decoded ORIGINAL snapshot and cross-check actual character.bin/schema/decoded JSON SHA against the converter's manifest, require one and only one **one-star Kirito catalogue master ID11001** (not native local ID71 or backend owned ID), output only one source-proven JSON reference. Synthetic tests `tests/test_r5_original_character_reference.py` commit **8b266725**: eight tests. Existing GitHub asset-conversion workflow ran extractor read-only in commit **95b13c0f**, run **36549948646 FULL SUCCESS**, with exact source SHA `9c943292b9e838e2824a8223e86486563cf320d61ba06d348c815d09cafcbbcf`, schema SHA `531edf77d97da38d8c713bf571f92614f02ce5fb3e80446d7b8b998c023072d7`, converter JSON SHA `9af4b990cddc3d672e3345bd496aeb5b49d5e9fa8d7ec7f7d55bd0d069ea41b6`. Exact run-output proof committed `docs/R5_R14_ORIGINAL_KIRITO11001_CATALOGUE_REFERENCE.json` in commit **925c017c**. Original name/character_name Kirito, sprite `1_kirito_11001`, rarity1, original ability_board_id1, sword skill refs111011/121011/0, passive301/0/0. Original raw `base_value/max_value/limit_break_max_value` values: **HP 1090/2708/3369, MP54/54/54, Attack263/655/815, Defence211/525/653, Critical245/608/757, Mental0/0/0, Accuracy10000/10000/10000, Evasion0/0/0**. These are SOURCE STAT STRUCTS not proof that actual playable Level1 uses exactly base_value; game native protected getter/stat interpolation still unknown. Do not write raw values into DummyDriver character or claim native Level1 fixed.

Extraction has optional previous-green-source reference compare commit **4c6dda3a**; CI command now passes `--expected-reference docs/R5_R14_ORIGINAL_KIRITO11001_CATALOGUE_REFERENCE.json` commit **eeef7665** (full run EE success), refusing silent drift in original asset/source/stat values before any work. New PURE `client/r5_original_kirito_stat_reference.mjs` commit **78f5cfd8** checks exact source hashes and all 8 source stat structs, links source research to CURRENT authenticated v0.5a owned 1star Kirito11001/serverLevel1 in SAME epoch original-native-scene model (not unowned DummyDriver, wrong backend item/master71, stale session or later legitimately leveled Kirito2), explicitly keeps `completeNativeLevelHydrationImplemented:false`; tests `tests/test_r5_original_kirito_stat_reference.test.mjs` commit **5b089617** eight tests, Node CI addition **02e5e3f4** full run36550520214 SUCCESS. R5 post-install gate now checks pinned original master character asset SHA, distinct actual native/stat scaling proof AND observed actual Level1 HP/ATK/DEF, not merely cosmetic Level1 labels; `client/r5_android_release_gate.mjs` commit **968a6a74**, tests adjusted to same new source requirements commit **80650287** (the transient CI failure for 968a6a74 was because hypothetical all-green test fixture had not yet been updated; latest 8065 Node step SUCCESS, full check pending as of this handoff). Detailed `docs/R5_R14_ORIGINAL_KIRITO_STAT_SOURCE.md` commit **3bec41b3**.

**Remaining FOUR high-level requirements not yet closed**: (1) real other native scene hooks/owned counts; (2) fully playable ORIGINAL game Level1/stat interpolation/native character model hydration using this now-proven raw source but still missing original full ELF/Level getter body; (3) actual original Android Party/Favourite button callbacks to existing one current-credential revisioned authorized PUT + original verified refresh; (4) exact signed build/read-only nine-split 5595 preflight, specific new user's authorization, one inherited install and actual acceptance. Existing v0.5a BASE SHA9bdc... and signed R4.4 ARM64 SHA538f... remain installed unchanged, old 952 global DummyDriver untouched, all backend player data/saves untouched, Scout/charged draws OFF. Do not request old one-time receiver ZIP/base again or repeat R4 logs. Full historical original ARM64 ELF is STILL NOT available in current chat/repo (necessary to safely prove native Level/scenes); no unnecessary intermediate downloads.


## NEWEST R5 R13 — EXISTING ORIGINAL 24K ZIP ACTUALLY VERIFIED, 12/12 REAL LEVEL DISPLAY WORDS (2026-09-29 SGT)

User asked continue. Substantive new evidence was produced from the **already uploaded** `/mnt/data/SAOMD-R5-Receiver-One-Time-Evidence.zip`; DO NOT ask them to repeat its upload. Exact outer ZIP SHA `50b0b30c72dcbe5ec14023845071d62379edabff5b856e0100628c2f271345f4` checked; 24,576-byte original receiver SHA `a51bf6d7cfc01aba4c799e9e791ccaf21588cfa56392630adc94b4266d3f9f2e` and separately captured 208-byte caller SHA `c759fe547c878c2c890ab6f066291c56e2463f846884ecb93ad5a3a1f2077b72` match original manifest; original caller is byte-for-byte identical to corresponding overlap at offset0xA10 in receiver window. Original ELF hash stated in archive manifest `71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952`, but full ORIGINAL ELF not present/rehashed.

**NEW VERIFIED ACTUAL ORIGINAL CODE:** Existing R5 candidate Level DISPLAY site guards from `client/r5_original_native_reader_source.js` matched ALL **12/12 machine words** in real already-provided original receiver bytes. `0x11AED2C ADD X0,X22,#0x70; 0x11AED30 BL native readLevel 0xB2D224; 0x11AED34 MOV W1,W0; 0x11AED40 BL original UI setter0x1020C84`, and `0x11AF8D0 ADD X0,X25,#0x70; 0x11AF8D4 BL native readLevel0xB2D224; 0x11AF8D8 MOV W1,W0; 0x11AF8E4 BL original UI setter0x1020C84`. An independent complete BL scan of only the bounded 24KiB region found exactly TWO calls to native Level getter and TWO to Level UI setter, one to master getter0xB2C9D0 at0x11AF694 and one to global roster getter0xDDA7F0 at0x11AC684. These numbers cover ONLY the 24KiB region and prove original Level DISPLAY flow, NOT all game UI/actual playable Level1 (DummyDriver Kirito remains native Level70). Actual independently generated JSON proof `docs/R5_R13_EXISTING_ORIGINAL_BOUNDED_LEVEL_ATTESTATION.json` commit **b8723fff**; human explanation `docs/R5_R13_EXISTING_BOUNDED_LEVEL_PROOF.md` commit **cb7429e2**. Local attestation JSON SHA `a6fd61d6dcb97ad14f7db65b9d39ff8fdb33ea997715a9b06a31b90339e935f9`.

**NEW REUSABLE ZIP VERIFIER** `tools/r5_verify_existing_receiver_evidence.py` commit faac5195, independent same-RVA overlap guard/correct caller-BL source commit **4ee6289a**; tests `tests/test_r5_verify_existing_receiver_evidence.py` commit70c10781 and corrected synthetic overlap fixture **d4ceaf78** (8 tests). Earlier transient CI red was only incorrect synthetic caller fixture (not copied into larger overlapping receiver bytes); added explicit cross-validation of the two original byte captures, corrected fixture, and full GitHub Actions workflow **36548865551 at d4ceaf78 SUCCESS**. Actual ZIP verified in working container as above; no Android interaction. Single-pass full original ELF scanner `tools/r5_one_pass_original_elf_evidence.py` got performance/input guards `bf9f7d3e`, test commit `dd294359` (14 tests), full workflow36548200848 SUCCESS. Caps callsite correlation to 512/group via bisect/islice, rejects oversized original ELF ZIP members. It still requires ONE complete original historical ARM64 ELF when available; do NOT fake original full-ELF proof using bounded ZIP. No interim user download needed.

**FOUR REMAINING high-level release requirements unchanged:** missing real native screen entrypoints/count renderers, genuine playable server-owned Level1/stat/native model hydration, real original UI Party/Favourite click callback to trusted revisioned PUT + fresh original verifier GET, then exact signed build/read-only actual5595 nine-split preflight, separate explicit user's ONE inherited-install approval and Android/relaunch acceptance. Existing v0.5a BASE + R4.4 ARM64 installation unchanged; no device/ADB or backend access, global roster edits, original save changes, APK signing/install, Scout or charged draws. User preference: progress GitHub source directly, NO intermediate ZIP/downloads. Only if needed for actual remaining native gap, one full historical ELF/static report may be requested once later.



## NEWEST R5 R12 — 4 GATES REMAIN, ORIGINAL ELF LEVEL/SCREEN DISCOVERY CONSOLIDATED INTO ONE READ-ONLY PASS (2026-09-29 SGT)

User asks "ok continue and how many more you need". Answer: **FOUR MAJOR REQUIREMENTS** before first real R5 Android candidate acceptance; NOT four guaranteed messages/reruns: (1) remaining real native Inventory/Town/Party/Detail/Favourite screen entrypoint ownership and owned-only/count rendering; (2) actual playable native backend Level1/stats & missing earned-model hydration (two cosmetic label site overrides are insufficient); (3) original native user-confirm Party/Favourite event handlers using current credential, one revisioned authorized PUT, fresh same-account profile and no unwanted starter Kirito Party reset; (4) pinned signed-build/actual5595 nine-split read-only preflight, specific new user's one-update authorization and one live acceptance/relaunch test. No R4 re-observers or speculative native addresses.

**Actual NEW source created this turn:** `tools/r5_one_pass_original_elf_evidence.py` commit **ed45ee2d**, expanded commits **92706c93** and **cd0e219a**; `tests/test_r5_one_pass_original_elf_evidence.py` commits **dac4d5b1**, **cfaecfcb**, **21180ee8** (**12 synthetic ELF tests**). Instead of requesting individual Level getter/list helper/static logs, this standard-library-only read-only ELF/APK scanner verifies EXACT prior ORIGINAL ELF content SHA256 `71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952`, ELF64 LE ET_DYN AArch64 PT_LOAD, all known prior exact ARM64 BL target/callsite pairs, and direct original receiver xrefs (0x11B9DB4 and deliberately-unproven 0x11B9EBC). ONE static full-ELF pass collects all direct BL xrefs + bounded raw hex source windows for original `readMaster=0xB2C9D0`, native `readLevel=0xB2D224`, Level UI setter `0x1020C84`, native global roster getter `0xDDA7F0`, pointer-copy/filter/sort/receiver helpers, candidate original scene loop/row builder and both original wrappers. It ALSO mechanically correlates nearby Level getter→UI setter and roster→local copy→filter→DIRECT receiver sequences, **proximity only, never automatic scene ownership or proof of playable Level1**. Accepts existing historical original ARM64 split APK OR full extracted original ELF, outputs new JSON only, NO ADB, installation, Frida, backend or game modifications and refuses changed ELF hashes. See detailed source usage, exact CLI and caveats `docs/R5_R12_ONE_PASS_NATIVE_EVIDENCE_AND_REMAINING_GATES.md` commit **fe5c2b18**.

**Evidence limitation:** currently mounted chat has user original one-time 24KiB receiver/caller ZIP, 1,937-line focused source, R4 logs and v0.5a 3.9MB BASE APK only; it does NOT contain full original large ARM64 `libcocos2dcpp.so` or the original ARM64 split APK. GitHub tree has no original full ELF. Synthetic scanner tests run successfully in latest Python CI for commit **21180ee8**, but NO real original whole-ELF report has yet been run. One later existing-original-ELF copy/static read-only report may be needed to complete native screen Level callgraph; do not re-request previously supplied R5 receiver evidence, run another R4 loop or ask for intermediate ZIPs prematurely. Only external real device action after candidate completeness is the separately authorized ONE inherited update. Existing v0.5a BASE SHA9bdc... + R4.4 ARM64 SHA538f... nine-split installed on5595 UNCHANGED; no save/native roster edits, backend writes, signing, Scout or charged draws.

**CI:** Previous full workflow for R11 **6e0ab235** completed SUCCESS. The first full scanner synthetic suite at commit **dac4d5b1** workflow36547163711 completed SUCCESS. Expanded **21180ee8** CI Python and client step SUCCESS while broader workflow finishing (check run36547478539). Latest source docs `fe5c2b18` workflow36547577975 was in progress on last check; do not assert final success until verified. The user does NOT need to download or run anything at this exact R12 source checkpoint. Full real Android R5 installation is still BLOCKED for the four reasons above.



## R5 R11 — SECOND ORIGINAL VERIFIED LOCAL-LIST RECEIVER CALLER `0x11B9DB4` (2026-09-29 SGT)

User: "ok continue"; no interim files/BlueStacks changes. GitHub source-only, no signed new APK, game uninstall/restart, save or backend changes. Existing v0.5a BASE+R4.4 ARM64 split on `127.0.0.1:5595` UNCHANGED; Scout/charged draws OFF.

**Substantive NEW native source discovery:** the ALREADY uploaded `SAOMD-R5-Receiver-One-Time-Evidence.zip` manifest scanned the original build555 ELF and found exactly two ORIGINAL direct BL xrefs to confirmed receiver `0x11ABC4C`: caller `0x11B9DB4` and separate wrapper `0x11B9EBC`. The ALREADY uploaded 1,937-line original `SAOMD-v05b-Focused-UI-Builders-R2.txt` **line1207 onward** independently proves first caller obtains GameApi+0xE0 at `0x11B9D94`, copies full vector via `0xCB060C` into **SP local vector**, applies original `0xFA697C` filter, passes `X1=SP` via `0x11B9DAC` to same receiver at **`0x11B9DB4`** (return **`0x11B9DB8`**), and frees original caller's own temp-copy buffer AFTER receiver returns (`0x11B9DCC..0x11B9DF8`). This is a SECOND real native list-renderer source path beyond the previously scoped R4.4 observed MemberSelection virtual call `0x11AC6DC` return0x11AC6E0. The actual menu/screen owning the direct caller has NOT yet been independently established. The other direct wrapper `0x11B9EBC` does NOT have established X1 vector provenance; MUST NOT hook it.

**Actual source integrated:** `client/r5_combined_native_source_pilot.js` commit **75e14f10** optionally accepts ONLY caller return `0x11B9DB8` AFTER independently checking NINE original ARM64 opcodes in local-copy/getter/filter/call sequence. Expected BL encodings are computed from ORIGINAL R2 disassembly, NOT new raw capture of full ELF bytes: runtime original-word equality mandatory; any mismatch disables ONLY the new direct call, preserving the older verified virtual MemberSelection route. The new path uses EXISTING current-account native pointer/local+master identity guard, owned-only eligible intersection in the original game's locally filtered order, fail-closed EMPTY replacement x1 header, temporary array/header retained until original receiver finishes. No generic receiver hook on unrelated direct wrapper, no native DummyDriver global source/character/save modification. Per-site safe diagnostic Rva distinguishes virtual/direct and internal releaseGates tracks independent proof/hits without implying a verified specific UI scene.

Tests: `tests/test_r5_combined_native_runtime_mock.test.mjs` commit **7f56dcea** includes second direct path genuinely owned one-Kirito filter, unauthenticated empty, bad original one-word signature causing no direct substitution but preserving virtual route, and deliberately unhooked other direct wrapper; previous full workflow for commit 7f56dcea run **36545879415 SUCCESS** including all backend tests. Added independent ARM64 BL relative-opcode tests commit **c9c079d1**; deterministic source builder now requires second pinned direct condition and exclusion of unverified wrapper (commit **4ba0f0d9**). Detailed original RVA/evidence/lifetime ledger `docs/R5_R11_SECOND_PINNED_NATIVE_RECEIVER_CALLER.md` commit **941f550d**. Check latest CI run for c9c079d1; don't claim it green until verified.

**Remaining true blockers unchanged:** actual original six UI-screen ownership/entrypoints (Town, Inventory, Party, Member Selection, Character Detail, Favourite), ALL displayed count/Level site coverage and especially PLAYABLE server-native Level1 hydration (original generated local Kirito level70 cannot be called playable Level1 because model display says1); real original native Party/Favourite confirmation callbacks wired to current Keystore-authorized transaction and fresh verification; later earned-character native model hydration. R11 finds a second ORIGINAL bounded receiver path but does not prove its visual screen. Existing prior Android acceptance gate remains blocked. No installer/approval step yet; do NOT request further R4 observers, original BASE reupload or interim ZIP.



## R5 R10 — RESOLVED DISPOSE LIFECYCLE BUG + FULL SIX-SCREEN ANDROID ACCEPTANCE CONTRACT (2026-09-29 SGT)

User requested "ok continue" after R9 source integration; still prefers no intermediate ZIPs or BlueStacks changes. All work this turn committed directly to GitHub `codex/personal-backend`. **Installed current v0.5a BASE+R4.4 ARM64 nine-split 5595 unchanged**; no live backend transaction, native save edit, Scout, charged draws, signed APK or emulator action.

**Production-bound source safety bug corrected:** `client/r5_original_v05a_bridge_source.js` commit78a3906b previously left original Java wrappers attached after R5 `dispose()`; later original /v1/owned-profile verification could republish a stale-owned snapshot despite the R5 native observer being stopped. `disposed` flag makes all three Java wrappers original-method pass-through after stop, `current()` permanently null, cannot rearm; original game calls still function; original in-flight frame generation cannot publish after stop. `client/r5_combined_native_source_pilot.js` commit5919ce35 additionally detaches native hooks and observer, clears cached index/global header/master getter and **base** (releaseGates no longer falsely claims a detached R5 native source is attached). Tests `tests/test_r5_integrated_source_builder.test.mjs` commit6dc681a1 and `tests/test_r5_combined_native_runtime_mock.test.mjs` commit14e63a91 verify no resurrection, double-dispose, original call-through, no stale Party/Inventory and no native listeners active. GitHub Actions full run **36544652605** for 14e63a91 finished **SUCCESS**.

**Explicit actual Android acceptance gate added:** `client/r5_android_release_gate.mjs` commits164e9b30 / ff35f7a8 / c2905a78, six mock tests `tests/test_r5_android_release_gate.test.mjs` commit103a5b23, included in CI workflow commit2b239936. `assessR5AndroidAcceptance` is **post-install-only** assessment (not signing precondition; not install authorization) for actual user-consented R5 game result. Requires individually verified **TOWN, Inventory, Party, Member Selection, Character Detail, Favourite**, source-specific original ELF/opcode evidence and Android visually observed backend-owned N/authoritative count/Level/no DummyDriver fallback, full genuine playable native Level1 (a text label override is insufficient), trusted Party/Favourite authenticated roundtrip, restart persistence, pinned original BASE/ELF/prior R4.4/cert/candidate hashes, correct 5595/nine-split fresh preflight, and Scout OFF. It explicitly returns **`readyForInstallation:false`** regardless of result so only separately authorized one-install path can act. Missing evidence enumerates all six absent screen surfaces; current source-only state necessarily blocked. Full detail `docs/R5_R10_LIFECYCLE_AND_ANDROID_ACCEPTANCE.md` commit16ccde38.

**Latest R10 CI:** New test suite first run 36545006992 exposed ONLY an incomplete error-message expectation: missing entire Android `surfaces` array returned generic error but did not enumerate Town; changed gate to enumerate all six absent surfaces commit **c2905a78**; prior test-only failure acknowledged, latest workflow **36545190745** should be checked before claiming green. Original R10 disposal regression workflow 14e63a91 already green. Earlier R9 combined source full run `0a6c57c2` run36543708670 success.

**TRUE remaining engineering blocker:** actual original native screen entrypoints for Town/Inventory/Party/CharacterDetail/Favourite and safe renderer/count/Level native pathways still not established by bounded 24KiB receiver evidence and 1,937-line focused text. Only observed MemberSelection caller 0x11AC684 to receiver0x11ABC4C was verified in R4.4. Native DummyDriver Kirito remains Level70 internally though model holds server-owned one-star Kirito11001 Level1. Do not fake/gameplay-patch native+0x70, globally shrink GameApi+0xE0 952-object source or invent builder UI ownership. Real Party/Favourite button callbacks/current Keystore-authenticated PUT port not yet wired to Android, only pure and in-process source model/preview. Full historical original ELF not in repo; R5 receiver original 24KiB ZIP **already provided** (do not request repeat), but is insufficient for all original UI call graph / protected Level getter-body proof. Scout/charged draws OFF. Next work must establish actual native screen/Level evidence or prepare one clearly separately approved comprehensive R5 test candidate, never endless R4 observers or unsafe install.



## LATEST R5 R9 CONNECTED SOURCE: authenticated native Inventory/Party/Favourite/Detail + native confirmation→backend controller (2026-09-29 SGT)

User explicitly: "ok connect it then"; no intermediate local ZIP downloads, no unapproved installation. Completed source-level integration directly on `codex/personal-backend`. **No APK signed/installed or changed on BlueStacks5595; existing v0.5a BASE + R4.4 ARM64/nine splits untouched. No live backend write, native save edit, Scout or charged draw.**

Actual connected module `client/r5_native_scene_view.mjs` commit946c8e0 takes the EXACT authenticated v0.5a owned-profile snapshot plus full ORIGINAL pinned native object scan to construct one owned-only internal Inventory/Party/Favourite/Character Detail view. New account: original one-star Kirito master11001/local-native71 at SERVER level1 only, not 952 DummyDriver objects; earned dynamic N supported; Asuna master12001 may become Party1/Favourite without deleting Kirito from permanent inventory. Invalid/unowned Detail/missing native model/stale verifier fails closed. New tests `tests/test_r5_native_scene_view.test.mjs` commitba10362a, 9 cases.

`tools/build_r5_integrated_source.mjs` source assembler updated commits06c3f0d and174dabc0 (final safety gate 246f6265): deterministically bundles **EIGHT** original verifier + pure native identity/scene + pure Party/Favourite action planning + native pointer→master confirmation + original native reader + verifier bridge + combined Frida source. Isolates module lexical scopes, validates original local+0x10 vs catalogue master readMaster(+0x18), rejects unsafe global count register writes. `client/r5_combined_native_source_pilot.js` commits f4ff2160,027bc053,36a03776 now exposes INTERNAL source-only APIs `readAuthenticatedScenes()`, `readAuthenticatedCharacterDetail(choice)`, `resolveReadOnlyFormation()`, `previewNativePartyConfirmation(event)`, `previewNativeFavouriteConfirmation(event)`. All use the actual current original v0.5a bridge and complete native index, check original pointer span+owned local/master identity and original verifier epoch, then produce only genuine dynamic backend-owned views and explicit revisioned backend master-ID request PLANS. No fake Town/Party UI hook or automatic PUT. Defensive Character Detail generation recheck commits26007d9b and mock regression 443f2d2a prevent leaking earlier-account native Detail after concurrent original verifier refresh.

**Trusted backend source flow connected as a separate pure adapter** `client/r5_native_formation_commit_adapter.mjs` commit4210522a, tests `tests/test_r5_native_formation_commit_adapter.test.mjs` commit662d21f0, 11 cases. It composes explicit current original native pointer/local-ID confirmation with existing revisioned `r5_formation_controller.mjs` using injected EXISTING authorized same-account transport: exactly one PUT /v1/party or /v1/favorite, fresh authenticated GET /v1/owned-profile, exact revision+1 and intended Party/Favourite before claiming success, no retry of ambiguous transactions. IMPORTANT: **installation/account session epoch remains stable across normal re-verification, while original v0.5a verifier generation increments on EVERY fresh profile check**. Pure source adapter does not create credentials, install Android button hooks or actually dispatch any live write in this development pass. The source tests passed on GitHub Actions commit 02180025, full run 36543008671 SUCCESS. Bundled source/in-process planner test `tests/test_r5_integrated_source_builder.test.mjs` and combined runtime mock `tests/test_r5_combined_native_runtime_mock.test.mjs` extended to exercise all these connections. Last prior full CI run for combined preview source commit a2e53a27 finished SUCCESS (run36543246915); newer source-only/detail regression runs may be in progress and must not be claimed successful until checked.

Detailed grounding and precise blocker list: `docs/R5_R9_CONNECTED_SOURCE_AND_NATIVE_RELEASE_GATES.md` commit33ef36b5.

**CRITICAL DO NOT CONFUSE SOURCE CONNECTION WITH ANDROID GAMEPLAY**: the original game's only conclusively attributed native UI entrypoint remains Member Selection (0x11AC684 getter -> local copy/filter/sort -> 0x11AC6DC original receiver0x11ABC4C). Other genuine row-builder candidates 0x13B8930, 0x13BA120 and 0x13B709C have not been safely attributed to native Inventory/Town/Party/Detail/Favourite. Underlying playable DummyDriver Kirito still has generated native Level70: SERVER Level1 is present in the authenticated source model and two candidate UI display registers only, not full original battle/stat/native Level1 hydration. Original native all-screen count and player Party/Favourite confirm button callback entrypoints remain unestablished; DO NOT invent offsets or globally replace the original 952 source/getter. Scope releaseGates remains `readyForUserApkInstall:false`, `actualPartyAndFavouriteActionCallbacks:false`, `completeNativeInventoryScreens:false`. No signed R5 APK should be supplied or installed until these blockers are genuinely resolved. When ready, perform pinned build-only + actual5595 read-only nine-split hash preflight, separate user's new explicit one-update authorization, then one Android acceptance test. User need not download or modify anything now.



## LATEST R5 R8 — NATIVE OBJECT IDENTITY REVALIDATION + EXPLICIT PARTY/FAVOURITE ACTION PLANNING (2026-09-29 SGT)

User: keep progressing directly in GitHub without requesting interim downloads, BlueStacks commands or an unfinished APK. Existing signed v0.5a BASE + R4.4 ARM64, nine splits, emulator `127.0.0.1:5595` UNCHANGED; no backend writes, native save edits, installation, Scout or charged draws.

**Native pointer integrity correction:** `client/r5_combined_native_source_pilot.js` commit **1a2854a3** extends full original vector comparison to recheck the local native owned ID at object+0x10 and original protected master ID via `readMaster(object+0x18)` (RVA0xB2C9D0) for EVERY authenticated owned object before reuse. Pointer-array equality alone is insufficient: native object identity can change IN PLACE. On mismatch, original Level register remains untouched, Party/Favourite pointer references are refused and scoped Member Selection remains EMPTY (no 952 fallback). Combined mock expanded to **22 cases** in commit **6b8715ae**, GitHub client/backend workflow for 6b8715ae SUCCESS.

**Native UI confirm planner, no actual dispatch:** New `client/r5_native_formation_intent.mjs` commit **616f8be9** and 12 tests (`tests/test_r5_native_formation_intent.test.mjs`, final assertion wording fix **d0dcf8cd**). The native UI adapter can convert an explicit Party/Favourite choice containing ONLY the ORIGINAL native `pointerKey` + local ID (Kirito local71, Asuna local72) to that account's authenticated catalogue master (Kirito11001 / Asuna12001), using the complete original native scan and same in-process verification epoch/revision. This prepares ONLY the existing revisioned PUT request plan; it cannot call network/write backend/native save or listen to user clicks by itself. Supports an earned Asuna as Party1/favourite without re-seeding permanent Kirito into Party, existing Kirito still permanently owned, and null Favourite. Invalid unowned DummyDriver/forged/stale/duplicate selections and missing Slot1 fail closed. The GitHub Actions **client-test step** for commit d0dcf8cd has passed; full workflow was still in progress at last check (run **36542069723**). Earlier transient red checks from correcting test assertion case/wording are superseded, not native runtime failures.

**Original scene evidence documented without guessing:** `docs/R5_NATIVE_SCENE_BUILDER_EVIDENCE_LEDGER.md` commit **f57a6384** uses ONLY previously uploaded original 1,937-line focused build555 disassembly. Proven scoped Member Selection caller `0x11AC684` -> local copy/filter/sort -> virtual receiver `0x11ABC4C`; other global iterators `0x13B709C`, `0x13B8930`, `0x13BA120` are actual native per-character routines but their Inventory/Town/Party/Detail/Favourite ownership is unproven. Global count arithmetic `0x11AA3EC` mutation remains deliberately DISABLED. New detailed checkpoint `docs/R5_R8_NATIVE_FORMATION_CONFIRMATION_AND_IDENTITY_GUARDS.md` commit **fce02b45**.

**Next native R5 release gates:** identify and integrate ACTUAL Inventory, Town, Party, Character Detail, Favourite original screen entrypoints and safe native owned-only counts, Level1 PLAYABLE hydration (native DummyDriver Kirito still internally level70; two Level UI register sites only candidates), trusted player-confirm callbacks connected to the revisioned backend transaction and fresh same-account authenticated GET. Future earned master without native model must be hydrated, never silently hidden. Source-only JS/VM passes are NOT proof of working Android UI. No signed APK yet. Only AFTER complete R5 candidate, fresh read-only nine-split/hash device preflight and separate explicit user authorization for ONE inherited ARM64/BASE update, then ONE starter/inventory/Party/relaunch Android test.


## NEWEST R5 R7 SOURCE CHECKPOINT — same-account verifier concurrency, native Party/Favourite read-only mapping (2026-09-29 SGT)

User explicitly requested to continue development with NO intermediate download, install, extraction or emulator activity. Current installed exact v0.5a BASE + R4.4 ARM64 on 5595 remains UNCHANGED.

**Original verifier generation safety**: `client/r5_original_v05a_bridge_source.js` commit04f84215 now tags each original Java verification with epoch, preventing an older overlapping same-installation /v1/owned-profile verification response or error on a DIFFERENT thread from overwriting/clearing a newer validated Party/Favourite snapshot. The old frame only removes its own thread mapping. Three new overlapping-thread tests appended to `tests/test_r5_integrated_source_builder.test.mjs` commit618b61d1; GitHub Actions CI run36539584355 SUCCESS.

**Native source safety**: `client/r5_combined_native_source_pilot.js` commit96c55179 compares the FULL original GameApi+0xe0 object pointer span, not only source header/begin/end; original native pointers changed in place cause fail-closed EMPTY MemberSelection and no stale Level overlay. Post-selection owner epoch + pointer span checked again before publishing. New mock tests `tests/test_r5_combined_native_runtime_mock.test.mjs` commit ec202051; CI run36539387600 SUCCESS. Previously unproven count register rewrite remains removed/disabled.

**Real formation-mapping integration source**: `client/r5_combined_native_source_pilot.js` commit c048d713 now includes `resolveReadOnlyFormation()`, producing only current server-authenticated Party slot / Favourite original character references, master ID, local-native ID and authoritative server level; checks exact actual original pointer/local/master identity, profile generation and full pointer span before returning; never writes original Party/native saves. Initial account naturally resolves original Kirito local71/master11001 in Slot1/Favourite, but after earning a second character later backend choice may resolve Asuna master12001/local72 as Slot1 and Favourite instead, leaving Kirito permanently owned. User clearing Favourite remains null. Related combined mock suite **21 tests** at commit be931db1. `releaseGates` commit bd0d4220 explicitly separates `readOnlyFormationPointerMappingReady` from **`nativeTownOrPartyDisplayHookInstalled:false`** and **`actualPartyAndFavouriteActionCallbacks:false`**. Narrative `docs/R5_R7_SNAPSHOT_GENERATION_AND_READONLY_FORMATION.md` commit c1dd4daa. Inspect GitHub Actions run36539787472 for latest 21-test/source state; at time of this writing it was in progress, so don't imply final workflow success until verified.

**Remaining implementation:** need actual original native Town/Party/Inventory/Character Detail/Favourite scene entrypoint/UI hooks, full authenticated count/Level1 player gameplay/hydration (original DummyDriver Kirito remains native Level70), player UI-confirm action binding to the existing revisioned backend PUT + fresh same-account authenticated GET. An optional generic getter hook is intentionally disabled until original bytes prove safe; Scout/charged draws OFF. No APK build or install yet. Backend migration `20260929030900_once_only_starter_and_formation_revision.sql` already solved repeated starter regrant on Player Code updates; no live DB changes needed. User need not take any action now. NEXT: map and implement original native scene route(s) from existing genuine disassembly, integrate full Level/count/Town/Party before an R5 signed candidate and separately authorized ONE inherited update. No R4 rerun/reupload.


## LATEST R5 R6 SOURCE FIX — ORIGINAL GETTER READ-ONLY OWNER INDEX, NO UNPROVEN COUNT MUTATION (2026-09-29 SGT)

USER asks to continue but wants NO intermediate ZIP downloads or BlueStacks changes. Actual safety correction committed to GitHub branch `codex/personal-backend`; **NOT AN INSTALLED R5 APK**.

Prior integrated R5 built owned pointers at the `0x11AA3EC` original count arithmetic, overwriting scratch X8; the count's later native consumers have NOT been established as display-only. The R5 original Member Selection caller itself invokes pinned original roster accessor at **0x11AC684 -> original getter RVA0xDDA7F0** before its local list/virtual receiver sequence; this is already in verified R4.1's 21 direct caller source. NEW `client/r5_combined_native_source_pilot.js` commit **3fc5486c** observes the original getter onLeave without changing its return, checks exact input+0xE0 returned header/bounds, and creates the authenticated full native index independently from the current verified v0.5a account snapshot. Native local ID71 at char+0x10 is distinct from master11001 via readMaster(char+0x18) and from backend-owned ID. Index is invalidated on any profile refresh, original global vector relocation or malformed native source; its scene-specific receiver defaults to EMPTY list unless the SAME verified account N and original eligible pointers match; Kirito stays permanently owned even if eligible selector0. Global original 952 and original native character objects are never modified.

**Count safety:** combined source no longer calls or hooks original count arithmetic at 0x11AA3EC; previous exported standalone `attachScopedCountOverlay` now explicitly throws (commit **dfcba29a**). Deterministic builder `tools/build_r5_integrated_source.mjs` commit **d378f198** enforces original read-only accessor and refuses X8/X22 count register mutations in the combined source. Full native displayed count across game screens remains NOT IMPLEMENTED. Two Level text register candidate sites remain SOURCE ONLY, and playable underlying native Character Level1 hydration remains unsolved (offline DummyDriver original Kirito still level70). R5 never installed; R4.4 installed unchanged; no backend or save modifications, Scout/charged draws OFF.

**Verification:** combined native simulated tests updated to use a correctly mocked original GameApi+0xE0 header (numeric stub bug corrected a277b4b7) and cover stale profile epoch, relocated source pointer/header, missing auth, malformed original source, one starter Kirito Level1, second legitimate earned member, selector0 and no count rewrite. Current combined suite **13/13**, GitHub Action commit **b5ec0034** run **36538472927** SUCCESS including Node R5 and full backend tests. Detailed new project doc `docs/R5_R6_ORIGINAL_GETTER_READONLY_OWNER_INDEX.md` commit **130e7a231cafc77a3809df559b1a869c6402a315**. Earlier transient CI failures during test-fixture correction are resolved in passing latest commit; do not present prior red checks as final status.

**NEXT** complete real authenticated original Inventory/Town/Party/Character Detail/Favourite coverage, native Level1 playable owned object/hydration and displayed count, real player-action Party/Favourite callback binding; then SOURCE review, pinned build-only signed R5, fresh read-only nine-split/hash preflight on existing 5595 and NEW explicit single inherited-update permission followed by ONE Android starter/inventory/Party/relaunch acceptance. No R4 repeats/reuploads/user downloads needed now.


## R5 INTEGRATED SOURCE PILOT COMMITTED + COMBINED NATIVE MOCK COVERAGE; NOT FOR INSTALL — 2026-09-29 SGT

USER: continue R5 but NO interim ZIP download, source extraction or BlueStacks action. This turn committed an assembled source-only R5 pilot directly under `codex/personal-backend`; no APK signing or emulator changes.

- `client/r5_original_v05a_bridge_source.js` commit **eaf5977a**: wrapper for the original pinned v0.5a read-only same-thread owned-profile validator. No second network GET or credential persistence; old snapshot and native owner index invalidated before every refresh.
- `client/r5_combined_native_source_pilot.js` commit **12cf3222**: joins already corrected original character local-ID71 / master11001 reader, exact original native pointer scanner, a short-lived authenticated native index, original Member Selection receiver-only owned eligibility filter at `0x11ABC4C` from caller return `0x11AC6E0`, guarded count-only scratch `X8` overlay at `0x11AA3EC`, and two pinned original register-only level display candidates at `0x11AED34` / `0x11AF8D8`. Uses a separate EMPTY receiver input by default; eligible0 with permanent inventory1 is valid; no writes to original game character objects, global 952 pointer roster or player saves. **Source pilot release flag readyForUserApkInstall=false** because other native inventory/Town/Party/detail/favourite routes and user-authored backend action bindings remain unverified.
- `tools/build_r5_integrated_source.mjs` commit **5e8863a7**: deterministic assembler combining ORIGINAL owned-profile validator + native identity reader + verifier bridge + native coordinator into a single source-only script with component SHA manifest, refuses overwritten output. It NEVER builds/signs/installs any Android APK.
- `tests/test_r5_integrated_source_builder.test.mjs` commit **86394971**: original verifier in mock Java, missing-success/wrong-URL fail-closed, refresh invalidation, deterministic assembled JavaScript syntax, authority boundaries. GitHub backend CI for commit **c2fa3768** completed **SUCCESS**.
- `tests/test_r5_combined_native_runtime_mock.test.mjs` commit **7376cd83**: assembled source simulated against original native pointer fixture (full scan local71/master11001), one owned Kirito/Level1, excludes unowned selector rows, safely permits selector0 when Kirito assigned, supports second earned character master12001/server Level7, only alters X8 not original source-vector X21/X22, preserves original pointer objects and leaves unrelated receiver callers unchanged. Added to CI commit **d8f12bf1**; relevant combined test step reported success.
- Optional **separately gated and NOT bundled/attached** `client/r5_native_level_query_candidate_source.js` commit **e384382e**, test commit **1cb3c204**. Explores exact original readLevel(character+0x70) return override for authenticated known pointer to cover more Level consumers. It explicitly REFUSES global getter attachment until original getter body code provenance is pinned (not included in uploaded 24KiB receiver neighbourhood), to avoid broad unproven hook. New test included in CI commit **2fe5278c**. Do NOT mistake this for a finished multi-screen Level1 solution.

**Next:** continue within R5 validating missing original native inventory/Town/Party/detail/favourite paths and safe user-action bindings. Real gameplay/server Level1 and count must be consistent across screens; cannot claim full game works merely from offline/VM mock tests. Do not build or install incomplete source pilot. When a complete R5 APK can actually be prepared, pin exact signed hashes/certificate, fresh read-only actual 5595 nine-split preflight, and obtain separate explicit ONE inherited-update authorization before the user's acceptance test. R4.4 on 5595 remains installed unchanged; Scout/charged draws OFF. No file uploads or downloads required from user at this checkpoint.


## R5 R4 IMPORTANT NATIVE ID BUG CAUGHT AND CORRECTED + TWO REAL LEVEL DISPLAY SITES — 2026-09-29 SGT

USER asked to continue source work with NO downloads/BlueStacks change. Exact prior game source `client/native_player_state.js` establishes **local native owned ID = character+0x10 S32** (original Kirito local71), whereas **master character ID = original readMaster(character+0x18) at RVA0xB2C9D0** (Kirito catalogue11001); backend-owned inventory.native_id (~68996) is THIRD namespace. R5 earlier zipped bridge R1/R2 Frida `parsePointerSpan` INCORRECTLY labelled `char+0x10` as master and would hide correct Kirito. These EARLIER PILOTS ARE SUPERSEDED and must NEVER be built/installed. The user's existing R4.4 app and backend were never exposed to this incomplete R5 pilot, so no rollback.

New GitHub source: `client/r5_native_identity_contract.mjs` commit370c064, `client/r5_original_native_reader_source.js` corrected source commit b09e68e (pointerHandle sync b5d1ffe; count code update049b26e), `client/r5_provenanced_dual_view.mjs` commit d1eeeb8; four new source/mock/provenance tests committed (identity8e0dcf4; native static1b5e622; native dynamic 9913851 and update12682f8; dual composition5266de7). Full details/docs at `docs/R5_NATIVE_LOCAL_MASTER_LEVEL_R4_SOURCE.md` commit **f0da7658cc3da7d7aecd0683f9ed9d4296dd2060**.

The corrected native scanner uses original Frida `NativeFunction(base+0xB2C9D0,'uint',['pointer'])` on char+0x18 for TRUE master, char+0x10 for distinct local ID; derives complete real scan, links authenticated server owned N, builds eligible selector M in original native pointer order. ORIGINAL ALREADY-UPLOADED 24KiB R5 receiver neighbourhood revealed two genuine native Level DISPLAY return-to-setter paths: `0x11AED2C ADD X0,X22,#0x70; 0x11AED30 BL 0xB2D224; 0x11AED34 MOV W1,W0; 0x11AED40 BL 0x1020C84`, and `0x11AF8D0 ADD X0,X25,#0x70; 0x11AF8D4 BL 0xB2D224; 0x11AF8D8 MOV W1,W0; 0x11AF8E4 BL 0x1020C84`. SOURCE ONLY Frida helper pins six original machine words per site and overlays returned **X0/W0 register** with backend authoritative Level1 (or earned character level) only for BOTH exact original pointer and correct local-owned-ID authenticated match; DOES NOT write original character+0x70, save or global roster. These are candidate detail/card renderers, NOT PROOF of all-screen native Level1. Missing authenticated profile leaves overlay unavailable; all-scene gate must prevent opening incomplete native views before release. No actual Android hook test yet.

Safer count-only R5 source candidate now attaches to original `0x11AA3EC ASR X8,X8,#3` and substitutes ONLY scratch register **X8=N*8**, so original ASR computes N. It preserves both original source pointer registers X21 and X22, superseding prior R2 prototype's X22 register substitution at `0x11AA3E8`. Count instructions guarded using original 0x11AA360 LDP, SUB/ASR/STUR source disassembly. Other count paths remain separate release gate.

Local Node SOURCE-only test suites **27/27 PASS** (9 pure identity, 5 pure provenance composition, 5 static native source, 8 native API mock-execution), Node syntax PASS; `.github/workflows/backend-tests.yml` commit **5c23ebda686fa2ca5499e46aad9be72e632f61ea** includes all four new suites. An older workflow commit1b5e622 succeeded; GitHub workflow for latest source/CI was still IN_PROGRESS on last check, do NOT claim it passed. No APK built/signed/installed; current live emulator5595 stays signed v0.5a BASE (SHA9bdc...) + R4.4 ARM64 (SHA538f...) nine splits. No app test, installation authorization, native save edits, Supabase deployment, Scout or charges. User need not download any R5 intermediate source. NEXT within R5: combine real same-thread authenticated BASE hook + corrected scanner + dual-view/MemberSelection filter + scoped Level/count candidate with FULL five-screen gating, then prepare build-only complete R5 candidate (or explicitly limited safe R5 Android pilot if full coverage cannot yet be proven), separately consent to one inherited install and one game test. Never revert to incorrect local==master assumptions or require re-extraction/reupload.


## R5 R3 PURE SOURCE COMMITTED, 41/41 LOCAL TESTS PASS; NATIVE LEVEL GATE REMAINS — 2026-09-29 SGT

User confirmed they prefer **NO ZIP download or BlueStacks changes** while development remains source-only, then explicitly asked to continue. This turn pushed the actual pure R2 dual-view and formation plan modules **plus tests** into `codex/personal-backend` (previously R2 ZIP-only). Newly implemented and committed: `client/r5_formation_controller.mjs` for explicit authenticated revisioned Party/Favourite PUT intents, exactly-one backend revision increment, fresh same-session authenticated profile re-read/publication, uncertain-outcome no-retry/recovery; `client/r5_inventory_presentation.mjs` for all owned cards, original artwork metadata, SERVER levels (new 1-star Kirito master11001 level1), separate eligible MemberSelection count0 possible when Kirito already in Party; `client/r5_scene_access_guard.mjs` fail-closed for five character screens unless real native renderer/count/complete-surface guards are present. Related new tests committed; `.github/workflows/backend-tests.yml` updated to include all eight relevant R5 pure tests.

Actual server edge `supabase/functions/saomd-api/index.ts` confirmed existing authenticated `GET /v1/owned-profile`, locked same-player `PUT /v1/party` and `PUT /v1/favorite` with `expected_revision`, genuine same-player ownership validation and exact `revision+1`. NO API write/deployment has occurred. Local standalone R3 pure tests: **41/41 PASS, 0 failures** (dual view 10, formation planner 7, formation controller 11, presentation 4, all-scene guard 9). Full detail and commit provenance `docs/R5_IMPLEMENTATION_R3_SOURCE_AND_RELEASE_GATES.md` commit **d0cafe260b245332e1d70e0d9b11eda647889e66**. Last controller contract GitHub commits `49e564f86d5bd9c5ac90109236f45190357a2b85`, `9598bb8105402dde87cf85fcb943a24b50f70ef6`, test `6f1ce473400f873022e72796c9c579db180653f5`; CI workflow `995eab66c7a175cfb1eea66d8a35ebab42259e8a`.

**Do not mistake pure presentation Level1 for actual game's native visual Level1.** Native row renderer via original `0x11ABC4C` virtual +0x700 still not safely wired. The R2 source-only scoped Frida pilot `SAOMD-R5-Dual-View-Count-and-Formation-SOURCE-R2.zip` remains conversation-attached, no APK signed or installed. All five original UI scene entrypoints, total count and authoritative Level1 must be truly hooked before R5 release; formation controller trusted request/refresh ports need binding to player-action callbacks (NO implicit startup write). Need future missing native model hydration rather than hiding earned characters. Current installed on actual BlueStacks `127.0.0.1:5595` stays exact pinned v0.5a BASE + R4.4 ARM64, version555, nine splits, user data intact. **NEXT development:** complete actual native level/card/Party renderer + all-screen gating within R5, review source, create pinned signed candidate, fresh read-only device preflight, new explicit install permission; ONLY THEN user Android starter/inventory/Party/relaunch acceptance. User need not download/extract ANY R5 source ZIP now. NO more R4.x, reuploads, repeat native inspection, Scout or backend writes.


## R5 DUAL-VIEW + SCOPED COUNT SOURCE R2; LEVEL UI STILL GATED — 2026-09-29 SGT

Continued concrete R5 implementation after exact signed v0.5a BASE and original receiver were provided/inspected. Important correctness distinction: registered **owned inventory count N** is NOT always native filtered/sorted **eligible Member Selection count**. Existing original `0x11AC65C` shallow-copies global pointer roster, invokes filter `0xFA14BC` and sorter `0xFA6208` before the observed `0x11ABC4C` receiver. One-Kirito account can have permanently owned inventory1 yet selector0 when current Party member excluded; DO NOT reject this or force Kirito permanently into Party.

CURRENT FULL SOURCE-ONLY R2 CONVERSATION ARTIFACT: `SAOMD-R5-Dual-View-Count-and-Formation-SOURCE-R2.zip`, SHA256 **375e56da5fdcbd33864da39178aa071919a6a12c0537ef8b72f051ec2d57bb54**, nine files, all ZIP CRC PASS. Main original-v05a-same-thread-bridge + scoped dual-view Frida source `client/standalone_boot_v05b_r5_scoped_dual_view_source_r2.js` SHA256 **f32e33dea896145d4f3389a6a40b1c7f4f308620e47bb589673172ec85528189**; new immutable pure `client/r5_verified_dual_view.mjs` SHA **3ce95edcc6de55a7899685b4d7b609d27e9b825f70767358e033da6936f23c7e**; pure explicit user-initiated revisioned Party/Favourite request planner `client/r5_formation_action_plan.mjs` SHA **b4f5e92cb3c4d174177a8cccc89cf4f154d2cf2c65668e641f86e68681459e4d**. THREE R2 test files, detailed docs + pinned actual original DEX audit. Source ZIP files currently conversation attachment, GitHub narrative doc `docs/R5_DUAL_VIEW_R2_SOURCE_CHECKPOINT.md` commit `21fa5b4db40870a3d2a2d3522e0b4581abfd4e7f`. Original signed BASE user uploaded already, no need request again.

Native R2 SOURCE prototype gates full authenticated owner N to verified original global pointer catalog (not ownership source); then filters eligible local UI vector by global owned pointers while keeping original eligibility order. Only target native Member Selection receiver **0x11ABC4C with exact return 0x11AC6E0**. Additional OPTIONAL count-only source hook from previously supplied R2 original static disasm at **0x11AA3E8** (`sub x8,x22,x21; asr #3; stur`), after original `0x11AA35C BL 0xDDA7F0` / `0x11AA360 LDP x21,x22,[x0]`. Exact Frida runtime opcode guards; only after COMPLETE server↔global 1-to-1 mapping changes **one native count invocation register x22**, never original global vector header, 952 pointers, characters or save. Scoped receiver defaults to a preallocated EMPTY local vector and refuses partial/unknown owner. Native model missing for a future earned master correctly gates until hydration. Full count versus eligible selector count kept distinct. If native guard fails, refuses both hooks. User R4.4 installed unchanged, no new APK.

**Testing**: original v0.5a bridge suite14/14 + three new R2 source/logic test suites22/22 = **36/36 PASS**, Frida JS `node --check` PASS; this is OFFLINE SOURCE readiness ONLY. NO signed/R5 Android run, no actual Level1 native rendering, no Party/Favourite request dispatch, no startup all-screen gating. DO NOT ASK USER TO INSTALL incomplete R2 source. Next finish scoped actual Level1 UI card display (server level1, not DummyDriver lvl70), protect every user-accessible inventory/count view when unverified, wire explicit Party/Favorite user-action POST? actual endpoints are revisioned **PUT /v1/party and PUT /v1/favorite** + refetch. Then pinned build-only R5, fresh 5595 preflight and new explicit consent followed by one Android test. Scout/charged draws OFF. Do not restart R4.x investigation, re-request v0.5a BASE, or original receiver evidence.


## R5 UPLOADED v0.5a BASE ACTUALLY INSPECTED; AUTHENTICATED FRIDA→NATIVE SOURCE PROTOTYPE READY — 2026-09-29 SGT

USER uploaded genuine signed v0.5a BASE APK `split-00-aligned-debugSigned-aligned-debugSigned.apk` into current conversation. Actual SHA256 **9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b**, exact installed pinned hash. APK contains `classes.dex` size6668312 SHA256 **d0c626966a49072f02a60e98b8faafd608eef7480c162768dd18aaf521e6c783**. Original DEX parsed direct byte-level: class `org/cocos2dx/lib/SaomdStandaloneOwnedProfile` six methods: bad0x5F36F4, checkHeader0x5F3714, checkedPartyCount0x5F3848, log0x5F3968, ownedIndex0x5F3984, readOnly0x5F3AD0; companion `SaomdStandaloneProfile.getJson`0x5F3BBC and readOnlySync0x5F3D30. Original profile.worker checks public receipt against authenticated /me and /player-state, then OwnedProfile.readOnly calls ONE /v1/owned-profile GET, checkHeader, ownedIndex, authenticated count comparison, Party and Favourite, emits exact same-thread success log `v0.5a owned-profile-verified inventoryCount=N partyCount=P native-save-unchanged`. readOnly returns void and DOES NOT retain validated JSON for native UI. THIS IS NOW GROUNDED, NO MORE BASE OR R5 RECEIVER UPLOAD/REEXTRACTION NECESSARY.

**NEW DELIVERED SOURCE ZIP** `SAOMD-R5-v05a-Verified-Bridge-SOURCE-R1.zip` 14,110 bytes SHA256 **c8a147ec6f5059dc00e6f7166cedb9b691df0592bd718ef5b3979e541e187dbe**. Six members: README, JSON actual pinned DEX audit, detailed docs, pure `client/r5_authenticated_snapshot_contract.mjs`, pure 14-test Node suite, and self-contained `client/standalone_boot_v05b_r5_member_selection_source_pilot.js`. ZIP 6/6 CRC/byte equality, **14/14 pure Node tests PASS**, standalone Frida source `node --check` PASS. Frida source dynamically wraps ORIGINAL v0.5a GET + readOnly + private logger, same invocation & thread, retains no bearer/logs account identifiers, independently revalidates complete /v1/owned-profile snapshot; targeted ONLY at original receiver `0x11ABC4C` with return-address gate `0x11AC6E0`; replaces x1 with separately allocated EMPTY vector before any native row read, full authenticated matching N vector only if every owned master has original safe model; preserves original 952 global GameApi vector/char pointers and caller's separate buffer lifetime. This is **SOURCE PILOT ONLY**, NOT rebuilt, installed or tested in BlueStacks, NO backend/save/Scout changes. Core matching GitHub source `client/r5_authenticated_snapshot_contract.mjs` commit `3e51ae24349b21f0cc099547cff9b7d23dbddaee`; full docs `docs/R5_VERIFIED_BASE_BRIDGE_SOURCE.md` commit `a1b3327283048d4c5db6d6edd04270494fadae37`.

**R5 STILL NEEDS** native actual Level1 display/hydration (local DummyDriver original 1★ Kirito stays native lvl70), count UI consistency, Party/Favourite authenticated PUT+refresh and earned new model hydration. Do NOT declare R5 complete because selector-pointers can be filtered. Continue these production tasks within R5, don't ask user to install incomplete prototype, don't create R4.5 or redo R4.4. When full R5 signed candidate ready, fresh single inherited APK preflight and separately explicit approval, then ONE Android actual starter/Party/relaunch acceptance. Keep existing v0.5a BASE + signed R4.4 ARM64 untouched in 5595 for now. Scout OFF.


## R5 ORIGINAL RECEIVER ONE-TIME SOURCE ANALYSIS COMPLETE; REAL OWNED UI IMPLEMENTATION IN PROGRESS — 2026-09-29 SGT

User supplied actual `SAOMD-R5-Receiver-One-Time-Evidence.zip`, SHA256 `50b0b30c72dcbe5ec14023845071d62379edabff5b856e0100628c2f271345f4`, ZIP CRC pass, exact 24,576B receiver and 208B original caller binary SHA match manifest. Original ELF/source APK hashes pinned as before. Inspected original receiver start `0x11ABC4C` through RET `0x11ABF00`, 11 key machine words verified against original bytecode. **Native lifetime question for caller's temporary vector now resolved to sufficient bounded evidence**: receiver x20=x1 at `0x11ABC8C`; reads vector [begin,end] at `0x11ABCD4`, processes each 8-byte pointer at `0x11ABD00`, reads native master ID at entry+0x10 via `0x11ABD04`, makes stack-local row descriptor and invokes UI renderer via `[x19+0x8c8]` vtable+0x700 at `0x11ABEC4`, finalizer `0x11ABED4`, returns `0x11ABF00`. The first function has only five total x20 operand instructions (callee save, mov, 2 source-header reads, restore), no observed store/escape of vector header. Caller frees original copied entry buffer after virtual call at `0x11AC70C`. Scoped R5 approach is separate per-invocation pointer-vector/header substituting only receiver x1, maintaining original character objects/global 952 unchanged. Exact source analysis in `docs/R5_RECEIVER_11ABC4C_ANALYSIS_COMPLETE.md`, commit `4968ad5ec968c7686cda0ec4be4733d891a945e7`. NO more R4.x or original receiver re-extraction.

**IMPLEMENTED SOURCE** (GitHub only, not in app): existing authenticated `client/r5_owned_scene_contract.mjs` 8/8 tests; NEW `client/r5_scoped_pointer_projection.mjs` commit `b83ca9212898986f5c236d6de57a32f52edd9229` and tests `tests/test_r5_scoped_pointer_projection.test.mjs` commit `9f48d611da49e69c37ddec68bdd13cbc1ff0f7be`, **9/9 Node PASS** locally. Input is complete authenticated dynamic N owned scene plan; given full source candidate vector (up to 4096), maps each owned master exactly once in existing UI order, excludes other 951 DummyDriver, rejects missing/ambiguous owned native mappings and reused pointer identity, never changes source vector/character memory/save/backend/Scout. Prototype is NOT connected to native; native level1 display still not achieved by filtering alone (original local generated Kirito lvl70).

**NEXT R5 ACTUAL INTEGRATION BLOCKER**: need existing v0.5a signed BASE `SaomdStandaloneOwnedProfile` verifier's actual Smali/DEX to expose ONLY already authenticated/receipt-matched complete `GET /v1/owned-profile` snapshot via restricted in-process bridge to R5 ARM64 UI filter. Source overlay v0.5a was attached in an older chat but not committed; the signed v0.5a BASE exists on user's Windows at `C:\\SAOMD-v0.5a-OwnedProfile-Base-Delta-r3\\signed\\split-00-aligned-debugSigned-aligned-debugSigned.apk`, expected SHA256 **9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b** and user previously confirmed installed hash. Ask for this ~4MB signed BASE APK only if cannot retrieve v0.5a source elsewhere. No bearer/credential/local no-backup files needed. Once bridged, build NEW R5 BASE+ARM64 candidate with owned-only native UI count/level and Party/favourite, fresh preflight and separate explicit one-update permission; ONLY THEN one Android test. Existing R4.4 on 5595 unchanged; Scout OFF. Repeated original native function/source extraction NOT needed.


## R5 SOURCE BEGUN: OWNER-ONLY SCENE CONTRACT + ONE OFFLINE RECEIVER EXTRACTION — 2026-09-29 SGT

R4.x complete. Actual user R4.4 final log: 150017ms, total 5 calls, source BLR at `0x11AC6DC` virtual slot+0x760, exact ALL 5 callee original-module RVA `0x011ABC4C`, suppressed0, other virtual slot+0x740 called0. User verified installed R4.4 ARM64 SHA256 `538f2a792e7119919928d305c7a928401bcf5eceb53b2212dadbbd5dc4f3a3a1` on 5595, 9 splits; do NOT reinstall/recapture. Background-thread Growthbeat exception at 08:26:54 same PID but observer finished08:29:24, no global harmlessness claim.

**Actual R5 CODE now committed:** `client/r5_owned_scene_contract.mjs` at `b9ee77302d3e229d360bf4b0fee77cd41bc43878`, `tests/test_r5_owned_scene_contract.test.mjs` at `37d68a8177b7818697953c4e172712a54023f0f0`. 8/8 Node tests pass for authenticated dynamic N projection: new account ONLY original 1-star Kirito master11001 SERVER level1; old native DummyDriver Kirito's level70 NOT imported, other951 unowned hidden in offline view candidate; earned character may replace starter as Party1/Favourite; wrong receipt/missing native model fail closed. Pure JS offline plan, **NOT YET LIVE NATIVE UI**.

**ONE OFFLINE NATIVE RECEIVER INSPECTION** needed because original game ELF bytes exist on USER WINDOWS original v044 signed APK, not in current conversation/GitHub. Prepared `SAOMD-R5-One-Time-Receiver-and-Owned-Scene-SOURCE-R1.zip` (20,794 bytes, SHA256 `149dcc7eff8ba269115e623d97a52b8edfa6aeffa2a8ec8073399fed7a7fc8f7`), exact source + isolated offline model; original pinned APK+ELF hashes/opcode guards, retains full 0x6000 original receiver neighbourhood binary (with full disasm and first-hop BL windows) in ONE evidence ZIP so later offline analysis can continue locally without re-running; user Android/installed R4.4/backend/Scout untouched. Local ZIP integrity PASS; 10/10 Python and 8/8 Node tests PASS. Full handoff committed `docs/R5_NATIVE_RECEIVER_AND_OWNED_SCENE_GATE.md` at `8b87e41cd2724fb988007f5433ddabe009e224e7`. The original APK itself was not available to preparer: do not claim actual original RVA lifetime already analyzed.

NEXT USER ONE COMMAND after extracting SOURCE ZIP over `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test`:
```powershell
python -X utf8 -m tools.inspect_v05b_r5_receiver_once `
  --apk "C:\SAOMD-v0.4.4-TownParty-Delta\signed\split-01-aligned-debugSigned-aligned-debugSigned.apk" `
  --out "C:\Users\chio1\Downloads\SAOMD-R5-Receiver-One-Time-Evidence.zip"
```
Then user uploads evidence ZIP. No BlueStacks app test NOW; this is offline source. Inspect retained original `0x11ABC4C` code, confirm callee consumes/copies caller's temporary pointer vector while global original 952 and object ownership remain untouched, then implement actual R5 scoped dynamic backend-owned UI projection and server-level display/count. If safe, prepare R5 signed candidate and get separate fresh installation permission and then one user in-game starter/Party/relaunch acceptance test. NO R4.5. Scout OFF until Android R5 actually works.


## R4.4 VERIFIED LIVE RECEIVER CAPTURE COMPLETE; NEXT PHASE R5 — 2026-09-29 SGT

User reported R4.4 one-split installation Success and verified the installed R4.4 ARM64 SHA256 **538f2a792e7119919928d305c7a928401bcf5eceb53b2212dadbbd5dc4f3a3a1**, nine splits still present. Provided actual **SAOMD-R44-Buffered-Full.log**. This is FINAL R4.x result: at 08:29:24.028 PID13068 emitted `SAOMD_R44 trace-finished` reason `overall-time-cap`, elapsed150017ms, **5 total calls**. Site `0x11A9254`/slot `+0x740`: zero. Exact relevant Member Selection handoff `0x11AC6DC`/slot `+0x760`: **five calls, five classified, zero suppressed, ALL target module-relative RVA `0x011ABC4C`**. R4.4 earlier `script-init/trace-started` logged at08:26:54 PID13068 in immediately preceding user console text. The user log has same PID Growthbeat background-thread `Failed create HttpURLConnection` at08:26:54.648, yet native observer emitted `trace-finished` at08:29:24; so not evidence it prevented this capture. No scene markers in buffered final excerpt, so use R4.1 marked path plus R4.4 correlated handoff, not a proven screen-exclusive callee. No R4.4 reinstall or further generic R4.x investigations.

**NEXT PHASE R5 IMPLEMENTATION (not another R4.5):** native receiver **`0x011ABC4C`** is now identified. Inspect its exact original function body/static call graph only insofar as needed for R5 safe ownership-filter integration, including whether it consumes/copies the temporary vector before caller frees buffer. Existing pure JS `client/registered_owned_ui_projection.mjs` already models authenticated backend-owned dynamic N and rejects offline 952 as proof of ownership; it is NOT connected to native UI. New registered profile has exactly one 1★ [The Swordsman] Kirito master 11001, **SERVER character level1**, Party1/default favourite initially. R5 must make actual native inventory/count/Party choices use authenticated dynamic owned-only list (initial one Kirito, after future legitimate Scout rewards N) without modifying shared global GameApi+0xe0 vector or treating offline DummyDriver level70/local ID71 as actual server-owned level1. Preserve original game object lifetime and no force-reset of user-edited Party/favourite. Scout OFF until later transaction/inventory integration and verified Android R5 gameplay. Avoid repeated timed observer captures unless a concrete R5 implementation issue requires one.


## R4.3 COMPLETE; FINAL R4.4 TWO-RECEIVER SOURCE READY — 2026-09-29 SGT

USER uploaded actual successful `SAOMD-v05b-R43-Local-List-Followup-Fixed.txt`: 831 lines/32,010 bytes/SHA256 **003de1c752f24a3f26d1962e8025bea6861ccf5ee6cdc620f2bbeaa55970f02f**. R4.3 fixed original native source report COMPLETED; all 3 helper pairs verified, mode table decoded 11 cases, six optional static previews safely unavailable. Actual original code shows `0xFA14BC` can remove/compact local vector pointers and `0xFA6208` dispatches through comparator-based ordering function `0xFAFE60` which swaps 8-byte vector entries. `0x983A40` is a PLT/GOT stub (do not assign external target without relocation). Crucially two separate shallow-copied local-list handoffs: **virtual x19+0x740 at 0x11A9254** and **virtual x19+0x760 at 0x11AC6DC**. The *actual loaded x8 callee RVA* and receiver lifetime were NOT established by static R4.3. No signed/native/Android save/backend writes or Scout enablement.

Per user request to stop indefinite investigation and progress to actual **one starter Kirito inventory**, prepared LAST BOUNDED R4.4 receiver-only source: conversation attachment **SAOMD-v05b-R44-Final-Receiver-Observer-SOURCE-R1.zip**, 18,654 bytes SHA256 **48d7cd0407224d2273b95b2fbbb199c1408d8afc7dfebbe986b959407dd4ab92**. Full exact names and technical handoff committed in `docs/V05B_R43_COMPLETE_R44_FINAL_RECEIVER.md` at **e6b617bc06435b2830053de24b6f3b60774453ce**. Six ZIP files include read-only `client/standalone_boot_v05b_r44_receiver.js` (SHA256 **9ec608fa1fa1d0460c70cf0ea6ff039fa7b009ff873adecbf8af21f9fe827866**), `tools/build_standalone_v05b_r44_receiver.py`, Node and Python test suites, README and doc. Pins original native module/accessor, eight native copy/helper BL targets, exact 2 five-instruction virtual BLR sequences with independently AArch64-assembled words; hooks ONLY these two BLR opcodes, classifies already loaded **x8 target to module-relative code RVA**, logs no raw pointers/character IDs/x19/roster/account tokens, maximum 150 sec/4096 hits/64 classifications per site. No native source/character writes, vtable replacement, backend or Scout. Builder inherits exact v0.5a signed BASE SHA **9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b** + current signed R4.1 ARM64 SHA **ab8015398187066750a881a10efcc376d6c142c7144c43dbd8d22c40ca7d8e60**, pinned cert/native/Gadget, stages only JS and signs only ONE ARM64 via existing local Windows helpers. Builder has review-only/build-only **NO INSTALL MODE**. Local source Node syntax PASS, **9/9 Node + 7/7 Python PASS**, fresh ZIP extract tests PASS, CRC and 6/6 member equality PASS. R4.4 Windows review/signing and device install/runtime still UNVERIFIED, current installed R4.1 unchanged.

**NEXT USER STEP:** Download/extract current R4.4 source ZIP over original `C:\\Users\\chio1\\Downloads\\SAOMD-BlueStacks-Bridge-Test`. Run README's Node/Python source tests then pinned build-only against `--v05a C:\\SAOMD-v0.5a-OwnedProfile-Base-Delta-r3`, `--r41 C:\\SAOMD-v0.5b-R41-Continuous-Observer-ARM64-Delta`, `--bundle C:\\SAOMD-Bridge-Build`, `--output C:\\SAOMD-v0.5b-R44-Receiver-Observer-ARM64-Delta` and send full build report/output. Build-only never changes BlueStacks. Before ANY installation perform fresh actual 5595 read-only device preflight and obtain new explicit user approval for exactly ONE inherited ARM64 update. Do not install historical v044 or overwrite BASE/clear data; no backend/save/global952/Scout change. After bounded receiver target observation **NEXT IS R5 implementation** (inspect receiver's specific callee within R5; do not invent more R4.x): actual native inventory one original 1★ [The Swordsman] Kirito master11001, server level1 on new account; only backend-owned dynamic N shown, Scout additions later, persistent player-editable Party/favourite. Existing pure JS projection R3.1 is NOT integrated into current game; no live R5 claim until Android UI passes.


## R4.3 USER REPORT STOPPED ONLY AT OPTIONAL CONFIG PREVIEW; SURGICAL SOURCE FIX READY — 2026-09-29 SGT

User ran R4.3 offline original-native command and supplied exact `STOP: R4.3 static inspection refused: STOP: unmapped static data RVA 0x1bc10b51.` Inspected the EXACT previous conversation ZIP `SAOMD-v05b-R43-Local-List-Followup-SOURCE-R1.zip` (SHA256 7282a965bc28c90f4c3a1198380c72d58e2052885eb092b74179d85356f97293). Source `render_report()` does mandatory `verify_three_paired_callers`, `decode_jump_table` and all requested executable disassembly BEFORE the six OPTIONAL `static_cstr` previews at end. First preview 0x1BC10B51 fails PT_LOAD full 48-byte mapping; this is NOT evidence of APK hash/instruction mismatch or a device crash, and `main()` creates report only after full rendering (so original STOP generated no TXT). Exact reason why that preview is unfilebacked is not yet known and is not essential to main report.

FIXED SOURCE-ONLY R4.3 package **SAOMD-v05b-R43-Optional-Preview-Fix.zip**, 13,928 bytes, SHA256 **cea61d64daedb139fb2399bed2a774f6f5f8693cc2c2e6902c773f77b24b58cc**. Conversation attachment in latest turn. 5 files: exact previous unchanged R4.2 helper `tools/trace_v05b_r42_static_path.py`, surgically patched `tools/trace_v05b_r43_local_list_followup.py` (SHA256 bbd74671757a5aee77f355d11dc8dc906bea51326fff64da4c9a1b73a79d5b86), enhanced tests `tests/test_trace_v05b_r43_local_list_followup.py`, README-v05b-R43-PREVIEW-FIX.txt, docs/V05B_R43_OPTIONAL_PREVIEW_FIX.md. **Production diff is ONLY one new helper `preview_optional_static_cstr` + replacing one invocation in six-optional-preview loop**. It catches ONLY exact `STOP: unmapped static data RVA 0xADDR.` thrown by optional preview and prints explicit unavailable label. All other StopUnsafe propagate. No changes to pinned SHA, ELF mapper, code-bound checks, 3+3 XREFs, mandatory 11-mode jump decoding, no-overwrite, no device/network/backend calls. Local clean-extracted ZIP Python py_compile PASS; 16 tests run **15 PASS, 1 SKIP (optional Capstone missing in preparer), 0 fail**; ZIP CRC and 5/5 byte equality PASS. User real original-file retry NOT YET RECEIVED, no claim of its success.

NEXT ONE USER STEP: extract fixed ZIP over `C:\\Users\\chio1\\Downloads\\SAOMD-BlueStacks-Bridge-Test` retaining tools/tests; run `python -X utf8 -m unittest discover -s tests -p "test_trace_v05b_r43_local_list_followup.py" -v`, then same offline static script against historical v044 signed input with **NEW output path `C:\\Users\\chio1\\Downloads\\SAOMD-v05b-R43-Local-List-Followup-Fixed.txt`** and upload TXT. No need to run R4.1 scene test again. This is an **R4.3 BUGFIX, NOT R4.4**. User explicitly wants finish targeted work, then R5 actual inventory showing only legitimate account-owned 1★ Kirito level1 starter initially; subsequent Scout rewards dynamically add to server-owned inventory; editable Party/favourite, not generic 952 DummyDriver list. Do not prolong unbounded investigation, change native shared 952 vector, install historical APK, mutate backend/save or enable Scout prematurely. Installed v0.5a BASE + R4.1 ARM64 on5595 unchanged.


## R4.2 USER STATIC REPORT ANALYSED; R4.3 OFFLINE SOURCE READY — 2026-09-29 SGT

USER provided `SAOMD-v05b-R42-Static-List-Path.txt`, 883 lines/35,221 bytes, actual ORIGINAL signed historical APK + ELF hashes PASS; all R4.2 instruction guards PASS. Source report shows **three direct call pairs** to helpers `0xFA14BC` / `0xFA6208`: `0x1122184/190`, `0x11A9234/240`, `0x11AC6BC/C8`. Helper ONE source instructions `0xFA174C` onward read local vector/entries and `0xFA1A34..0xFA1A68` conditionally compact and modify **local [x19,#8] end**. This supports temporary-vector filtering/erasure, NOT an authenticated owned-character predicate. Helper TWO reads configuration and dispatches among **11 jump-table modes** at `0xFA63AC..0xFA63C8`, table at `0xFA68C8`, often forwarding vector range + static callback to `0xFAFE60`; actual mode semantics/order and comparator meanings remain unverified. Virtual x19 slot +0x760 at caller `0x11AC6DC` still unresolved. Full grounded findings: `docs/V05B_R42_RESULT_R43_HANDOFF.md` commit `8f38e7070001602b87b9df25e0121336f49dd3ea`.

**NEW R4.3 SOURCE-ONLY ZIP** attached to conversation: `SAOMD-v05b-R43-Local-List-Followup-SOURCE-R1.zip`, **13,495 bytes**, SHA256 `7282a965bc28c90f4c3a1198380c72d58e2052885eb092b74179d85356f97293`. Includes exact reusable R4.2 helper script + new R4.3 offline static script + R4.3 synthetic tests + README + handoff doc (five files). R4.3 verifies exact pinned historical signed v044 APK/original ELF and all R4.2 callsites/XREFs, statically decodes 11 mode jump table entries and disassembles the three callers, previous missing helper tails, dispatch `0xFAFE60`, local compaction `0x983A40`, previews bounded source config strings. No device/ADB/Frida/runtime/installation/backend/save/Scout calls; refuses overwriting report. Python py_compile PASS; **12 tests: 11 PASS, 1 SKIP optional Capstone**, zero fail; clean ZIP extraction suite PASS; CRC + 5/5 byte equality PASS. **User actual Windows R4.3 report NOT YET RUN**. Historical v044 input is static source ONLY; DO NOT install/downgrade.

**NEXT ONE USER STEP:** Extract R4.3 ZIP into existing `C:\\Users\\chio1\\Downloads\\SAOMD-BlueStacks-Bridge-Test`, run README's Python source tests, then offline static module against exact historical `C:\\SAOMD-v0.4.4-TownParty-Delta\\signed\\split-01-aligned-debugSigned-aligned-debugSigned.apk`, output new `C:\\Users\\chio1\\Downloads\\SAOMD-v05b-R43-Local-List-Followup.txt`. User uploads full TXT or STOP diagnostics. Do NOT re-run/reinstall R4.1, edit native global 952 roster or character objects, attach R3.1 owned projection, modify backend/Party/save, or enable Scout. Installed v0.5a BASE + R4.1 ARM64 on actual5595, build555/nine APKs remains unchanged.


## R4.2 PINNED STATIC LOCAL-LIST SOURCE OVERLAY PREPARED — 2026-09-29 SGT

Continued after the confirmed responsive R4.1 150-second trace (18 calls/150 bins); **NO further R4.1 install, repeated timed observation or on-device patch needed**. Existing user R2 disassembly covered the native local-vector caller at 0x11AC65C but did NOT include the bodies of helper entries 0xFA14BC/0xFA6208 or resolve x19's vtable +0x760 receiver. An unsafe direct owned-only native projection would be premature.

New source-only overlay: **SAOMD-v05b-R42-Static-List-Path-SOURCE-R1.zip**, 10,165 bytes, SHA256 **ff0ce9bc11cdac6cbd04c95d7aa7938d646af81c080ebfa71aaca73dd2edaea8**, attached in user's conversation. Four ZIP members: tools/trace_v05b_r42_static_path.py, tests/test_trace_v05b_r42_static_path.py, docs/V05B_R42_STATIC_LOCAL_LIST_PATH.md, README-v05b-R42.txt. New documentation also committed to branch at f2710bae360bbcc39401a44bb817da882f9ea8ee; script/test are in the attached ZIP (NOT separately committed to GitHub). The tool only accepts historical ORIGINAL signed v044 ARM64 APK SHA 55a15c29c430395a81535c553a930c30ef0445a4535bfe6b2074fd88887bce03 and pinned original ELF SHA 71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952. Verifies ELF header, exact original GameApi accessor opcodes, local four callsite BL targets and BLR x8, scans only executable segments for direct refs to helper entries and statically disassembles bounded original-code windows with Capstone. No device access, native hooks, GETTER calls, installed APK or backend writes; refuses report overwrite. Source py_compile PASS; synthetic guard tests 8 PASS, 1 Capstone-dependent smoke test SKIPPED locally because Capstone unavailable; archive CRC/exact four-member equality PASS. No user Windows real-original-ELF result yet.

**NEXT ONE STEP:** User extracts the attached ZIP to existing C:\\Users\\chio1\\Downloads\\SAOMD-BlueStacks-Bridge-Test, runs README's test and OFFLINE static script against existing C:\\SAOMD-v0.4.4-TownParty-Delta\\signed\\split-01-aligned-debugSigned-aligned-debugSigned.apk, then uploads **SAOMD-v05b-R42-Static-List-Path.txt**. Do NOT install historical v044 APK. Only after review of that static report identify helper operations and plan subsequent investigation of virtual +0x760 target/lifetime if unresolved. Do NOT globally hook 0xCB060C, alter global 952 pointers/objects, force starter Kirito as permanent leader or favourite, enable Scout, change native save or backend. Installed v0.5a BASE + R4.1 ARM64 on 5595 / build555 / nine inherited splits remains unchanged. This phase is SOURCE PREPARED, NOT an on-device v0.5b R4.2 installation.


## USER CONFIRMS R4.1 RESPONSIVE REPEATED NAVIGATION; STATIC PATH NARROWED — 2026-09-29 07:39 SGT

User explicitly confirms repeated Party -> Member Selection navigation after Town return and game remained open/responsive throughout. Later unmarked cycles are consistent with this repeated navigation, but no exact per-cycle timing can be assigned retrospectively. Growthbeat startup exception remains recorded; no observed app closure/unresponsiveness in this run. R4.1 installed/runtime checkpoint PASSED for this scenario, not universal stability proof. No repeat installation or identical timing test needed.

Reviewed actual existing SAOMD-v05b-Focused-UI-Builders-R2.txt (lines542–938 and1751 onward) against runtime sites. Important distinction: 0x11AA35C feeds a vector-length-to-text path; 0x11AC684 is inside routine0x11AC65C, copies GameApi vector via0xCB060C into a stack-local vector, calls helpers0xFA14BC/0xFA6208, then passes vector to virtual slot+0x760. Copy helper allocates separate entry storage and copies 8-byte entries shallowly, NOT character objects. Temp storage is freed after virtual call. This is a candidate UI list handoff, not proof of owned projection or receiver lifetime. Full instruction-backed analysis in docs/V05B_R41_CORRELATED_LIST_PATH.md.

NEXT engineering target: determine local list transformations and actual virtual receiver at the 0x11AC6DC handoff before designing any projection. Prefer focused static analysis of0xFA14BC/0xFA6208 and relevant class/vtable; if runtime required, bounded read-only count/header observations scoped to this routine only, with guards and no native getter calls or object writes. Do not globally hook/replace generic0xCB060C or modify GameApi vector, shared character objects, or temporary vector ownership. UI count display is a separate path needing consistency later. Existing pure R3.1 owned projection remains unattached. Current phase completed confirmation+static investigation, not a new observer build or install.


## R4.1 FIRST ACTUAL CONTINUOUS TRACE COMPLETE — 2026-09-29 07:37 SGT

User uploaded SAOMD-R41-Scenes-20260929-073244.log, SHA256 267b7c54e0492510116e4976a7204cb29c36302cfdadb3734a6e73f008bbc224. Parsed all150 sequential aggregate bins from PID11564, trace-started07:32:58.663 to trace-finished07:35:28.667, elapsed150006ms, overall-time-cap. Exactly18 observed/classified callbacks, zero suppression/capping, 12 nonzero bins. Site totals: 0xE91590=3, 0x11B4C40=7, 0x11AA35C=4, 0x11AC684=4. No unknown/external return categories. Continuous trace functioning; installed R4.1 should NOT be rebuilt/reinstalled.

Manual markers TownReady07:33:16.503, PartyReady07:33:30.073, BeforeMemberSelection07:33:43.113, MemberSelectionReady07:34:00.853, TownReturnReady07:34:12.989. Bin51 ended07:33:49.783 and contains 0x11AA35C once and 0x11AC684 once, inside explicit before-tap/after-render Member Selection interval. This corroborates earlier original R4 timing association. It does NOT prove exclusive scene ownership, vector contents, or safe projection hook. Later matching cycles after final marker lack action labels; ask whether user repeated navigation before attributing them.

Also actual AndroidRuntime FATAL EXCEPTION growthbeat-thread at07:32:59.085, GrowthbeatException Failed create HttpURLConnection, SAME PID11564. Unlike bare crash-buffer header, this is a real exception record; however same PID continues observer bins through normal finish. Do not infer process termination or claim harmlessness. Ask whether game stayed open/responded normally; investigate existing Java exception handling if necessary, without broad network/security changes. Full evidence in docs/V05B_R41_FIRST_CONTINUOUS_LOG_RESULT.md.

NEXT: clarify later unmarked navigation and observed responsiveness, then focused source analysis of the two correlated native functions and their UI vector use before any further observer/projection design. Preserve native952 local objects, backend registered starter and Scout OFF. No roster patch or new installation authorized by this log.


## R4.1 ACTUALLY INSTALLED AND POSTCHECK PASSED — 2026-09-29 07:30 SGT

User supplied complete one-split updater output: fresh actual5595 BASE + R4 ARM64 preflight passed, ONE inherited update returned Success, then installed BASE and ARM64 were pulled from the new package directory and postchecks passed. BASE remains exact v0.5a SHA **9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b**; installed ARM64 is NOW **R4.1 SHA ab8015398187066750a881a10efcc376d6c142c7144c43dbd8d22c40ca7d8e60**. Build555 and the same nine split names retained. Current signer is same pinned **1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953**, implied by exact signed byte hashes. User was told do not rerun updater. This supersedes all prior installed-R4 baseline notes.

NEXT: capture actual new R4.1 runtime before any additional edits. Restart only the game process on 5595 (am force-stop package; no data clear), start Logcat BEFORE manually opening game, filter SAOMD_R41:I + SAOMD_SCENE:I + AndroidRuntime:E. Save timestamped SAOMD-R41-Scenes log. In separate PowerShell window issue factual manual v0.5b-r41 event markers: TownReady, PartyReady, BeforeMemberSelection immediately before actual tap, MemberSelectionReady immediately after rendered, TownReturnReady. Repeat Party -> MemberSelection if comfortably within 150-second continuous trace. Do not label scenes based on timers. Observe script-init / trace-started, aggregate-bin counts and trace-finished. Wait for final trace-finished (up to150sec from native module observation; may stop early at120000 calls). If trace-unavailable, no start, cap early, lag or crash, return log; no reinstall.

R4.1 observation itself and actual scene correlation are still UNVERIFIED until log arrives. It is a read-only diagnostic; native owned-only UI projection remains unimplemented, backend starter/Scout OFF/global952 local roster unchanged. Update success does not prove gameplay or diagnostic runtime success.


## USER AUTHORIZED ONE R4.1 ARM64 UPDATE ON 5595 — 2026-09-29 07:27 SGT

User replied **yes** to the explicit question approving replacement of ONLY ARM64 split on emulator5595 while preserving the other eight APKs and app data. This authorization applies to the exact signed R4.1 candidate SHA ab8015398187066750a881a10efcc376d6c142c7144c43dbd8d22c40ca7d8e60.

Prepared self-contained PowerShell block at docs/V05B_R41_AUTHORIZED_UPDATE.md. It rechecks local candidate, copies it into a unique local temporary directory and rechecks that copy, verifies fresh actual5595/build555/nine unique split names and exact current installed v05a BASE + R4 ARM64 bytes, then executes ONE inherited ARM64 update. Postcheck re-queries paths, compares nine split names, verifies unchanged BASE and exact new R4.1 ARM64 hashes. Exact byte equality covers pinned signing identity. No automatic retry/rollback/uninstall/data clear; temporary local APK copies removed afterward. No separate extra confirmation required: user already explicitly approved. PowerShell block reviewed against prior successful commands; not executed in this environment.

NEXT: user runs provided block once and sends complete output. Installation success is NOT yet established. If failure/uncertainty, STOP and inspect outcome before further action. Only after verified postcheck should actual scene capture start. Backend/Scout/native roster projection unchanged.


## R4.1 ACTUAL 5595 READ-ONLY PREFLIGHT PASSED — 2026-09-29 07:26 SGT

User supplied complete successful preflight output: installed BASE pulled (4,000,351 bytes), installed ARM64 pulled (48,538,204 bytes), actual 5595 build555/nine distinct APK paths verified, installed v0.5a BASE SHA 9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b and R4 ARM64 SHA ac06c532f70a1e8964dc1e0a86d41983b69ccebd4498a9dc53896d56abfe8487 matched. Local new R4.1 ARM64 SHA ab8015398187066750a881a10efcc376d6c142c7144c43dbd8d22c40ca7d8e60 matched. Final explicit READ-ONLY completion; nothing installed.

Windows source tests, local signed-baseline review, signed R4.1 build and actual device preflight have now passed. R4.1 remains NOT INSTALLED. NEXT: obtain explicit new user authorization to replace only ARM64 split01 on 127.0.0.1:5595, inheriting existing BASE plus seven other splits and preserving app data. This successful read-only output is not installation authorization. Prior R4 permission does not authorize R4.1. Explain this separate approval gate comes from the project handoff.

After user agrees, prepare/provide guarded R4.1 installation with fresh preflight immediately before ONE inherited update, exact candidate hash, same package, post-install BASE/new ARM64 hashes/build555/nine splits checks, and no automatic retry on uncertainty. Do not reuse old R4 installer unchanged. No uninstall, data clear, backend or Scout changes. Runtime scene capture follows only after installation success.


## R4.1 USER WINDOWS SIGNED BUILD PASSED — 2026-09-29 07:24 SGT

User supplied successful signer summary (1 APK, zero errors, 1.00 seconds) and full R4.1 build report. New ARM64 SHA256 **ab8015398187066750a881a10efcc376d6c142c7144c43dbd8d22c40ca7d8e60**, signer **1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953**, embedded source **3bd6fabd72c96e533c0ef669b1cdb4e74b266a6e971333f713e8cf3f32ba751f**. Version0.5b-r41/build555/target5595/replace01/inherit8; original native/Gadget hashes preserved. All no-write flags false; device_verified=false. Actual APK bytes are on user's PC; report is user-supplied evidence, not an independent remote device check.

NO R4.1 installation yet. NEXT: read-only actual5595 preflight command in docs/V05B_R41_BUILD_AND_DEVICE_PREFLIGHT.md checks new local APK hash and pulls only currently installed BASE/ARM64 to unique Windows temporary folder, checks exact existing v05a/R4 hashes, build555 and nine distinct package APK paths. Exact installed byte hashes imply the previously verified signing certificate. No connect, push, installation or game/backend data access. New PowerShell command statically reviewed but not yet executed on user's Windows. Obtain complete output. Dedicated guarded installation and explicit new authorization remain later steps; do not reuse old R4 installer.


## R4.1 WINDOWS LOCAL SIGNED-BASELINE REVIEW PASSED — 2026-09-29 07:23 SGT

User supplied all three PASS lines from R4.1 --review-only: agent syntax/source guards, exact signed v0.5a BASE + R4 ARM64, original game/Gadget assets and signing certificate validated. New R4.1 source SHA256 **3bd6fabd72c96e533c0ef669b1cdb4e74b266a6e971333f713e8cf3f32ba751f**. No APK signed and no device/ADB/game/backend write. Earlier 13 Node + 6 Python Windows tests also passed.

NEXT: build ONE signed R4.1 ARM64 locally with tools.build_standalone_v05b_r41_probe, using --v05a C:\SAOMD-v0.5a-OwnedProfile-Base-Delta-r3, --r4 C:\SAOMD-v0.5b-R4-Scene-Observer-ARM64-Delta, --bundle C:\SAOMD-Bridge-Build, --output C:\SAOMD-v0.5b-R41-Continuous-Observer-ARM64-Delta, --build-only. Output directory must be new; do not overwrite an existing build. Request complete build output/report to review actual APK SHA and certificate. Build command has no installer. No R4.1 APK build success or runtime success established yet.

Installed baseline remains v0.5a BASE + R4 ARM64 on 5595. Fresh read-only actual-device preflight and separate explicit installation approval remain later steps. Do not reuse old R4 installer against new R4.1 APK, reinstall the base, or change backend/Scout/roster.


## R4.1 USER WINDOWS SOURCE CHECKS PASSED — 2026-09-29 07:21 SGT

User supplied complete PowerShell results from existing Bridge-Test folder: Node syntax check returned successfully, Node observer suite **13/13 PASS, zero failures** (150.1624 ms), Python builder source/archive suite **6/6 PASS** (0.054 s). This confirms Windows source tests only; R4.1 signed-baseline review, APK build and actual Android runtime remain unverified. Installed v0.5a BASE + R4 ARM64 on 5595 unchanged.

NEXT: run `python -X utf8 -m tools.build_standalone_v05b_r41_probe --v05a "C:\SAOMD-v0.5a-OwnedProfile-Base-Delta-r3" --r4 "C:\SAOMD-v0.5b-R4-Scene-Observer-ARM64-Delta" --bundle "C:\SAOMD-Bridge-Build" --review-only` from existing Bridge-Test directory and send full output. Paths are grounded in the prior successful R4 build. This validates local signed baseline, reports, certificate, original assets and new source; no APK signing, device operations or backend writes. A later signed build and fresh device preflight precede separately authorized installation.


## R4.1 CONTINUOUS OBSERVER SOURCE READY — 2026-09-29 SGT

Continued from focused R4 repeat at commit `2f63fdf45c5c856ab6433cb861aa863d9f35c12c`. Installed baseline remains v0.5a BASE + R4 ARM64 on **127.0.0.1:5595**. No APK built/installed, no backend deployment or account changes.

- Added `client/standalone_boot_v05b_r41_continuous.js`: same original accessor/two opcodes/21 BL target guards, ONE continuous hook, 1000 ms aggregate bins, 2400 classifications per bin, 120000 total callback cap including suppressed calls, 150-second elapsed deadline, final partial-bin flush and cleanup.
- Added `tools/build_standalone_v05b_r41_probe.py`: review/build-only; requires exact CURRENT signed R4 ARM64 (ac06c532...) and v0.5a BASE. Copies all other payload bytes unchanged. Uses existing Bridge-Test helpers. No device installer.
- Local verification: Node syntax + **13 observer tests / 6 Python archive tests PASS**, repeated from clean archive extraction. Android/Frida runtime, Windows signed-baseline review and signing remain UNVERIFIED.
- Source archive: **SAOMD-v0.5b-R41-Continuous-Observer-SOURCE-R1.zip**, SHA256 `b64410443013323a8b54f96239bc56a157616145ec4d674d35ec33db1b201dbf`; saved downloadable artifact. New source file names preserve R4.
- **NEXT: user extracts overlay into existing Bridge-Test folder and runs only source checks in README-v05b-R41.txt, returning complete output.** Then confirm real local v0.5a/R4/bundle directories for --review-only. Signed-build review, fresh actual-5595 read-only preflight and explicit installation permission remain separate later gates.
- Continuous coverage removes deliberate sampling gaps; callback overhead and runtime timer delays remain limitations. Count-cap termination is truncated evidence. Zero calls during confirmed in-range scene transitions still cannot exclude cached UI access. See `docs/V05B_R41_CONTINUOUS_OBSERVER.md`.
- Source below supersedes old “prepare R4.1” next action only. All current installed/backend lineage and original log evidence below remain applicable.



## FOCUSED R4 REPEAT: two marked Member Selection transitions, zero sampled hits — 2026-09-29 SGT

USER uploaded SAOMD-R4-Focused-20260929-070225.log. New actual on-device observer native process PID10550 script-init 07:02:42.439, trace-started 07:02:42.445, 21 original direct callsites and GameApi accessor RVA 0xDDA7F0 pinned; FULL 50/50 windows finish normally 07:05:09.036 reason window-count-cap elapsed146593ms; **ALL 50 observer windows returned observed:0/suppressed:0/capped:false**. Manual factual transitions: attempt1 PartyReady 07:03:07.599, BeforeMemberSelection 07:03:16.051, MemberSelectionReady 07:03:20.421; attempt2 PartyReady 07:03:24.724, BeforeMemberSelection 07:03:33.010, MemberSelectionReady 07:03:36.613. Unlike original first PID9800 full recovered 50/50 run (two hits 0x11AA35C and 0x11AC684 in window14 while going Party→MemberSelection), focused repeat captured ZERO original accessor hits even during two actual transitions. Their consistent scene correlation is NOT established. R4 observation itself working; 750ms windows/2200ms gaps leave ~75% unobserved, as do indirect/cached vector paths. Do NOT modify global 952 local objects, native UI, backend server ownership/one-Kirito starter, or claim R4 has already applied pure JS R3.1 owned projection.

Complete comparative evidence and next stage detailed in docs/V05B_R4_FIRST_REAL_SCENE_LOG_RESULT.md commit 71a16f588c8db2dfa1e22ece59b3ec64c73d0730. Recommended next source-only engineering stage R4.1: continuous, capped, read-only observer of the exact same pinned original accessor, attached ONCE for <=150sec and reporting 500–1000ms AGGREGATE bins without per-call traces/IDs/pointers, preserving same module/BL instruction validation and separate actual before-tap/after-render SAOMD_SCENE markers. This removes 2200ms sampling blind spots; if no calls, pivot to native R2 candidate cached/virtual UI vector builders instead of blind patches. Need separate source tests/build, Windows signed APK review, fresh read-only actual5595 preflight, and explicit new user approval before any future ONE ARM64 split update. Current installed v0.5a BASE SHA 9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b, R4 ARM64 SHA ac06c532f70a1e8964dc1e0a86d41983b69ccebd4498a9dc53896d56abfe8487, same signed package555/nine splits remain unchanged. No need to repeat present R4 sample again.


## R4 BUFFERED LOG RECOVERED FULL 50/50, NORMAL COMPLETION — 2026-09-29 SGT

USER uploaded buffered Android logcat `SAOMD-R4-Buffered-Full-20260929.log` after initial 28-window foreground capture. Complete original single PID9800 session now recovered: windows indices **1 through 50 inclusive**, final `trace-finished` at **06:57:50.268 SGT**, `reason:"window-count-cap",windowsCompleted:50,elapsedMs:146586`. This proves expected bounded auto-detach rather than a failed/stalled trace. Windows29–50 each `observed:0,suppressed:0,capped:false`. TOTAL across all 50 windows is EXACTLY TWO sampled calls, both in window14 ended **06:56:03.872**, `0x11aa35c:1` and `0x11ac684:1`, no suppressed/capped calls. User's four factual completion markers: Town 06:55:47.218, Party 06:55:57.119, MemberSelection 06:56:06.691, TownReturn 06:56:16.096. Both calls occurred during Party→MemberSelection interval and before the scene completion marker, but timing DOES NOT prove scene ownership: 750ms sampling + 2200ms gaps, cached/virtual calls not covered. SOURCE existing `docs/V05B_R4_FIRST_REAL_SCENE_LOG_RESULT.md` contains first-upload analysis (28 windows; update with full buffer is required). Existing installed R4 is diagnostically functioning and should not be reinstalled.

NEXT: one TARGETED REPEAT using CURRENT installed R4, new game process (fully close and relaunch normally so agent starts a fresh 50-window sequence, verify new PID `script-init`/`trace-started`). Two PowerShell windows, first capture new tagged Logcat stream to `SAOMD-R4-Focused-MemberSelection-<timestamp>.log`, second manually mark BEFORE tap as well as AFTER actually rendered Party and MemberSelection (via only Android `adb shell log -t SAOMD_SCENE "v0.5b-r4 event=..." `), ideally two successive Party→MemberSelection transitions if normal UI permits. Do not use logcat -c or alter device native objects. Upload file; seek repeated correlation at `0x11AA35C`/`0x11AC684`. Do not claim v0.5b R4 already filters owned character UI; registered-only owned projection R3.1 is still pure Node source. Preserve verified existing base v05a + installed R4 ARM64 nine-split on 5595, saved account/Edge v16/Scout OFF; no APK rebuild/install needed for repeat.


## R4: actual first scene log — 2026-09-29 SGT

User uploaded SAOMD-R4-Scene-20260929-065455.log. Actual installed observer process 9800 emitted script-init 06:55:23.679 and trace-started 06:55:23.684; validated original arm64 accessor RVA 0xDDA7F0 and all 21 direct caller instructions. Four user scene completion markers: Town 06:55:47.218; Party 06:55:57.119; MemberSelection 06:56:06.691; TownReturn 06:56:16.096. Captured windows 1–28: 27 zero, index14 06:56:03.120–03.872 registered exactly TWO calls, 0x11AA35C once and 0x11AC684 once (uncapped, unsuppressed). These two R2-candidate native routines fired during the Party-to-MemberSelection interval. Screen ownership and authoritative roster filtering still UNPROVEN; sampling covers 750ms of each ~2950ms cycle. No trace-finished in truncated user capture; Logcat buffer "beginning of crash" is not evidence of fatal stacktrace. No rerun of installer needed.

Complete analysis in docs/V05B_R4_FIRST_REAL_SCENE_LOG_RESULT.md (commit 266a33f23a180bee8fbc8461f72bdc6b78ad6333). Next: user can recover Logcat-buffered continuation using adb -s 127.0.0.1:5595 logcat -d -v threadtime -s SAOMD_R4:I SAOMD_SCENE:I '*:S', writing output to new TXT; if available, examine windows 29–50 and trace-finished. Subsequent repeated Party/MemberSelection test should mark BEFORE tap as well as AFTER visible. Do not reinstall or modify backend/global native character vector. Existing R4 is only diagnostic; pure JS owned projection R3.1 is not connected to live game.


## v0.5b R4 GUARDRAILED ARM64 INSTALL USER-SUPPLIED COMPLETE SUCCESS — 2026-09-29 SGT

USER explicitly authorized changing **only ARM64 split-01** on original BlueStacks **127.0.0.1:5595**. User ran `tools/Install-SAOMD-v05b-R4-ARM64-Guarded.ps1 -Apply` and entered exact interactive phrase `INSTALL SAOMD V05B R4 ARM64 ON 5595`. Actual Windows output:
```
PASS: all R4 JSON fields individually validated (strict exact values and flags).
PASS: pinned local v0.5a BASE, prior v0.4.5 ARM64 and NEW R4 ARM64 APK hashes, reports and certificate.
PASS: exact already-connected 5595 installed package, versionCode555 and nine split APK paths.
PASS: read-only pull of installed BASE completed.
PASS: read-only pull of installed ARM64 completed.
PASS: actual installed BASE and ARM64 byte-equal the signed v0.5a + v0.4.5 baseline and match signer.
PASS: v0.5b R4 PRE-FLIGHT ONLY on 127.0.0.1:5595. NO package update session exists.
PASS: ADB confirmed one inherited ARM64-only package update succeeded.
PASS: post-install BASE remains exact v0.5a SHA + cert; ARM64 is exact new R4 SHA + cert.
PASS: package build555, exactly nine same-named splits retained on pinned 5595.
STOP: do not rerun updater. Open existing game and collect scene-labelled R4 logs separately.
```
R4 native accessor observer is now **ACTUALLY INSTALLED** on target 5595, with unchanged v0.5a BASE SHA256 `9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b`, NEW installed R4 ARM64 SHA256 `ac06c532f70a1e8964dc1e0a86d41983b69ccebd4498a9dc53896d56abfe8487`, same signer SHA256 `1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`, same nine split names, build555. This is not evidence scene observer actually ran or altered UI; real gameplay and tagged Logcat are NEXT. NO further install. Existing app package state preserved by partial install but user should verify Town/Party/Member Selection launch/display and observer logs to confirm runtime. R4 source `client/standalone_boot_v05b_scene_calls.js` emits `SAOMD_R4` event JSON via `__android_log_write` on script init, trace start, 750ms sample windows separated by 2200ms gaps and auto-detach at 50 windows or 150s. Pin manual factual scene markers `tools/Mark-SAOMD-v05b-Scene.ps1 -Scene Town|Party|MemberSelection|TownReturn` via `adb -s 127.0.0.1:5595 shell log -t SAOMD_SCENE "v0.5b-r4 scene=<SCENE>"` immediately AFTER actual visible transition. Capture full Android Logcat `-v threadtime -T 1 -s SAOMD_R4:I SAOMD_SCENE:I '*:S'` BEFORE OPENING game to one timestamped TXT/log (PowerShell Tee-Object); use separate second PS for manually triggered marks, without guessing timing; complete circuit inside bounded 150 sec and leave 10s per scene when feasible. If no `trace-started`, inspect `script-init` or `trace-unavailable`, don't reinstall and send log. Keep source R3.1 dynamic-owned pure preview distinct from installed R4 diagnostic; owned-only native UI, Scout, backend inventory sync & ranking are NOT installed.


## v0.5b R4 USER Windows GUARDED REVIEW ONLY: 9/9 PASS and fresh actual 5595 PRE-FLIGHT PASS — 2026-09-29 SGT

USER extracted `SAOMD-v0.5b-R4-5595-Guarded-ARM64-Review-R1.zip` and executed `python -X utf8 -m unittest discover -s tests -p "test_v05b_r4_guarded_installer_source.py" -v`: **Ran 9 tests in 0.002s, OK**. Then executed dedicated `tools/Install-SAOMD-v05b-R4-ARM64-Guarded.ps1` with `-ReviewOnly` and correct V05a, V045 and R4 local artifact root directories. ACTUAL user output:
```
Running exact pinned R3 actual-5595 read-only device preflight immediately before continuing.
PASS: all R4 JSON fields individually validated (strict exact values and flags).
PASS: pinned local v0.5a BASE, prior v0.4.5 ARM64 and NEW R4 ARM64 APK hashes, reports and certificate.
PASS: exact already-connected 5595 installed package, versionCode555 and nine split APK paths.
PASS: read-only pull of installed BASE completed.
PASS: read-only pull of installed ARM64 completed.
PASS: actual installed BASE and ARM64 byte-equal the signed v0.5a + v0.4.5 baseline and match signer.
PASS: v0.5b R4 PRE-FLIGHT ONLY on 127.0.0.1:5595. NO package update session exists.
The NEW signed R4 ARM64 is verified locally, but NOT installed. App data and backend untouched. STOP HERE and send complete output.
PASS: R4 GUARDED REVIEW ONLY. Fresh actual device baseline confirmed. ZERO APK installation commands run.
STOP HERE. A separate explicitly authorized -Apply command is necessary to install.
```
Thus actual **R4 GUARDED REVIEW PASSED** after source tests and verified fresh installed baseline. Signed NEW ARM64 still only local under `C:\SAOMD-v0.5b-R4-Scene-Observer-ARM64-Delta\signed\split-01-aligned-debugSigned-aligned-debugSigned.apk` SHA256 `ac06c532f70a1e8964dc1e0a86d41983b69ccebd4498a9dc53896d56abfe8487`, signer SHA `1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`. Installed v05a BASE SHA `9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b` and old ARM64 v045 SHA `b6ff062c7727453b482a2767ab3c49e0ebb8188667ad522c9c569be2495908d2`. NO INSTALL YET, no package update session, no game/backend/Scout/data edits.

**NOW REQUIRE USER EXPLICIT AUTHORIZATION** whether to change installed split01 using `-Apply`. The prior user message with successful `-ReviewOnly` output is not permission to install. After the user clearly agrees, supply only exact new guarded `-Apply` invocation pinned 5595/V05a/V045/R4, explain interactive typed phrase `INSTALL SAOMD V05B R4 ARM64 ON 5595`, fresh preflight-before-install, ONE inherited split01 partial package update, post-install BASE+new ARM64 SHA and signer/nine splits/build555 checks. No automatic retry if partial failure. Never run v05a BASE updater, full reinstall, clear storage, alter 5575/5585, move 952 manual account, DB/Scout changes. After success, collect bounded `SAOMD_R4` tag and user-action `SAOMD_SCENE` markers to attribute Town/Party/MemberSelection; do NOT claim the R3.1 pure JS projection already filters native UI.


## R4 PRE-FLIGHT USER PASS + GUARDED ARM64-ONLY REVIEW SOURCE ZIP READY — 2026-09-29 SGT

USER passed the ACTUAL exact R3 Windows read-only v05b R4 preflight on the installed existing 127.0.0.1:5595; seven PASS messages including complete R4 JSON individual validation, local SHA/cert/report/lineage, pinned actual package555/nine split paths, read-only pull of installed BASE and ARM64, actual signed v0.5a BASE `9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b` and old inherited v0.4.5 ARM64 `b6ff062c7727453b482a2767ab3c49e0ebb8188667ad522c9c569be2495908d2` byte/cert verified. User's newly signed R4 ARM64 remains **NOT INSTALLED**, local SHA `ac06c532f70a1e8964dc1e0a86d41983b69ccebd4498a9dc53896d56abfe8487`/same signer already PASS. NO installation is approved by a read-only preflight log.

Prepared new source ZIP `SAOMD-v0.5b-R4-5595-Guarded-ARM64-Review-R1.zip` (7,743 bytes, SHA256 `958fc87bbfd9bf306b992f47c3a829ce6b0fb32fa8d20cb8de9f302b00240167`), containing `tools/Install-SAOMD-v05b-R4-ARM64-Guarded.ps1` SHA `2f5aa8b9182fb73f89885a9a6f9ba466791605276aa7fa61db9d0277fa70f94a`, 9 static source-safety tests and README. ZIP CRC and exact member-byte roundtrip and clean extraction `9/9 Python static tests PASS`. Explicitly **no Windows PS5.1 or emulator test of NEW guard script yet**. `-ReviewOnly` never invokes APK install; it pins exact already proven R3 `Test-SAOMD-v05b-R4-PreflightOnly.ps1` SHA `ae3fb40f3711a342a09cdcf23d029c6912e38796b34a1d1b9cb6c0ffb8155b22` and reruns that exact real-device check. Later `-Apply` (not yet authorized) requires typed interactive `INSTALL SAOMD V05B R4 ARM64 ON 5595`, fresh preflight and ONE inherited ARM64-only `adb -s 127.0.0.1:5595 install-multiple -r -p com.bandainamcoent.saomdeu <NEW_SIGNED_SPLIT01>`, never BASE, with post-install installed SHA/cert/pinned serial/nine splits/versionCode555 read-only pulls and no automatic retries/rollbacks/uninstall/save/backend operations. Full implementation and only source-review command in `docs/V05B_R4_GUARDED_ARM64_UPDATE_REVIEW_R1.md` commit `e7a6c4189753289052ec6e6acf28e8cdb00e8605`.

**NEXT USER SAFE CMD (NOT INSTALL):** unzip ONLY new guarded script/test/README over existing Bridge-Test, do not overwrite R3 preflight; `python -X utf8 -m unittest discover -s tests -p "test_v05b_r4_guarded_installer_source.py" -v`; if 9 pass, invoke `powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\Install-SAOMD-v05b-R4-ARM64-Guarded.ps1 -V05a "C:\SAOMD-v0.5a-OwnedProfile-Base-Delta-r3" -V045 "C:\SAOMD-v0.4.5-PhaseBurst-Delta" -R4 "C:\SAOMD-v0.5b-R4-Scene-Observer-ARM64-Delta" -ReviewOnly`. Expect prior R3 device PASS messages and final `PASS: R4 GUARDED REVIEW ONLY. Fresh actual device baseline confirmed. ZERO APK installation commands run.` Send complete output and STOP. Request explicit approval later before any -Apply. No rerun of old v05a BASE installer. After future separately approved install, only R4 scene-labelled read-only observer logs are next; NOT actual native owned-only UI projection yet.



## v0.5b R4 ACTUAL USER WINDOWS 5595 PRE-FLIGHT PASSED — 2026-09-29 06:08 SGT

USER successfully ran corrected R3 `tools/Test-SAOMD-v05b-R4-PreflightOnly.ps1 -PreflightOnly` on Windows and supplied COMPLETE PowerShell log (no errors):
```
PASS: all R4 JSON fields individually validated (strict exact values and flags).
PASS: pinned local v0.5a BASE, prior v0.4.5 ARM64 and NEW R4 ARM64 APK hashes, reports and certificate.
PASS: exact already-connected 5595 installed package, versionCode555 and nine split APK paths.
PASS: read-only pull of installed BASE completed.
PASS: read-only pull of installed ARM64 completed.
PASS: actual installed BASE and ARM64 byte-equal the signed v0.5a + v0.4.5 baseline and match signer.
PASS: v0.5b R4 PRE-FLIGHT ONLY on 127.0.0.1:5595. NO package update session exists.
The NEW signed R4 ARM64 is verified locally, but NOT installed. App data and backend untouched. STOP HERE and send complete output
```
Thus R4 signed new ARM64 SHA256 **`ac06c532f70a1e8964dc1e0a86d41983b69ccebd4498a9dc53896d56abfe8487`** (same signer SHA256 **`1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`**) is locally verified, and exact *currently installed* nine-split `127.0.0.1:5595` application is original build555 with byte-verified v0.5a BASE **`9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b`** and v0.4.5 ARM64 **`b6ff062c7727453b482a2767ab3c49e0ebb8188667ad522c9c569be2495908d2`**. No device write has occurred. Earlier R1/R2 preflight failures were identified as R1 broad validation and typed PowerShell `[string]$R4` vs case-insensitive `$r4` parsed-report variable collision; fixed R3 `$r4Report` proves the actual report is valid. Do not rerun R1/R2 or rebuild signed R4.

**NEXT GATE** only after source-verified dedicated R4 installer and user EXPLICIT acceptance: ONE `adb -s 127.0.0.1:5595 install-multiple -r -p com.bandainamcoent.saomdeu <NEW signed split-01>` inherited ARM64 update, keep installed v05a BASE and other eight splits, app data/receipt/Keystore, package build555. Installer must perform fresh actual-device read-only baseline and exact SHA/cert preflight immediately before ACTION and require user typed confirmation `INSTALL SAOMD V05B R4 ARM64 ON 5595`. On success pull/verify installed new ARM64 SHA `ac06...`, unchanged installed BASE SHA `9bdc...`, package555, 9 split paths/signing cert. Never uninstall, `install -r` full base, clear storage, reset keys or touch 5575/5585, database/Scout/manual 952. First runtime user test only after guarded install, logcat `SAOMD_R4` and external manually event-labelled `SAOMD_SCENE` for Town/Party/MemberSelection/TownReturn; native observer is read-only and bounded. USER'S PASTED PRE-FLIGHT RESULT IS NOT INSTALL APPROVAL. If no dedicated tested installer yet, STOP with summary and request approval separately.


## v0.5b R4 R2 preflight "version mismatch": ROOT CAUSE IDENTIFIED; R3 fix source-tested — 2026-09-29 SGT

USER ran the R2 granular preflight against the ACTUAL signed R4 report. It stopped immediately with `STOP: R4 report: version mismatch. No device package was changed by this script.`. The signed R4 builder's actually posted report has **`"version": "0.5b-r4"`**, matching the expected value. **Confirmed R2 SCRIPT BUG, not a bad report:** at top it declares mandatory **`[string]$R4`** as the signed R4 output directory, then executes **`$r4=... | ConvertFrom-Json`** for the parsed report. Windows PowerShell variable identifiers are CASE INSENSITIVE: `$R4` and `$r4` denote the SAME statically `[string]` typed variable. Assignment stringifies the report PSCustomObject, losing the `.version` property. R1 generic "unsafe report" and R2 specific "version mismatch" are both explained. The assertion was correctly stopping rather than touching device. Never edit user's valid JSON or rebuild the already-signed APK to work around this.

**NEW R3 surgical source correction:** download `SAOMD-v0.5b-R4-5595-Preflight-CaseCollision-Fix-R3.zip`, **15,133 bytes**, SHA256 **`414cf7fa0c672584034fd00bf020a8d6fa1db75aa27461d1ffb90953eeaff32c`**, FIVE files. New runtime file `tools/Test-SAOMD-v05b-R4-PreflightOnly.ps1`, SHA256 **`ae3fb40f3711a342a09cdcf23d029c6912e38796b34a1d1b9cb6c0ffb8155b22`**. EXACT R2 script preserved except (a) one assignment `$r4Report=Get-Content ... | ConvertFrom-Json` instead of illegal `$r4=...`; (b) all JSON property reads and both hash-map checks now use distinct `$r4Report.*`; (c) one additional mandatory assertion `Assert ($r4Report -is [pscustomobject])` before unchanged exact version/scope/build/report-flag checks. `$R4` remains user's typed [string] path throughout, enabling later local new-signed-APK reading. Signed v05a BASE/v045 ARM64/new R4 ARM64 hash pins, full cert checks and read-only nine-split 5595 ADB device logic/postflight preserved. Absolutely NO installation or backend writes. Archive includes original R2 fixture for byte-normalized diff and two revised Python static source test modules + README. ZIP CRC/member-byte verified after clean extraction, Python **14/14 tests PASS**, including exact normalized R2-to-R3 change and no write paths. **No Windows PowerShell runtime available locally**; user actual PS5.1 preflight R3 remains pending.

**NEXT USER COMMAND** extract R3 ZIP OVER existing `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test` (overwrite only `tools\Test-SAOMD-v05b-R4-PreflightOnly.ps1` as executable tool, fixture/test files are harmless), then run:
```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\Test-SAOMD-v05b-R4-PreflightOnly.ps1 `
  -V05a "C:\SAOMD-v0.5a-OwnedProfile-Base-Delta-r3" `
  -V045 "C:\SAOMD-v0.4.5-PhaseBurst-Delta" `
  -R4 "C:\SAOMD-v0.5b-R4-Scene-Observer-ARM64-Delta" `
  -PreflightOnly
```
Expected R4 JSON individual field validation PASS then local pinned cert/SHA checks, then exact selected ACTUAL 5595 device baseline only read-only. User to send FULL output or exact first STOP; **do not install R4 yet**, do not rebuild R4, do not use old v05a installer, do not change JSON, old manual 952 inventory, 5575/5585, Supabase v16, Keystore or Scout. Existing signed R4 new ARM64 SHA **`ac06c532f70a1e8964dc1e0a86d41983b69ccebd4498a9dc53896d56abfe8487`** unchanged, target 5595.


## v0.5b R4 R1 ACTUAL WINDOWS PRE-FLIGHT stopped at opaque R4 JSON guard; R2 granular diagnostic source READY — 2026-09-29 SGT

USER attempted `tools/Test-SAOMD-v05b-R4-PreflightOnly.ps1 -PreflightOnly` after successful signed R4 ARM64 Windows build. Actual PowerShell stopped at preflight R1 helper `Assert` line33 with **`STOP: Unexpected or unsafe R4 build report. No device package was changed by this script.`** This corresponds to source line92–103 combined single Boolean R4 JSON report validation and occurred **BEFORE local SHA/cert or ANY ADB/device operations**. The earlier user-pasted JSON visually matches the pinned R4 metadata, but the generic R1 assertion masks the exact mismatched field. Do not assume tampering or invent cause; never edit the real report or bypass checks. Existing working signed v0.5a BASE + v045 ARM64 remains installed on original 5595; new R4 ARM64 built signed but NOT installed.

Prepared **`SAOMD-v0.5b-R4-5595-Preflight-Report-Diagnostic-R2.zip`**, 14,325 bytes, SHA256 **`84a5cf5981b1c0e363047b7be5eacd3deb25efc75604737d477062aa43c0f266`**; FIVE source files (R2 `tools/Test-SAOMD-v05b-R4-PreflightOnly.ps1` SHA256 `2ebd12c6e8c7af5d648c8f3baa72fd7af1ed3e95c44d57ad2a300a29d0eccce6`, two source test .py files, exact prior R1 .ps1 source fixture and README). R2 replaces ONLY original combined R4 JSON assertion with **granular required individual field assertions**, keeping ALL original version/scope/build/serial/mode/split/inheritance SHA/cert/native/Gadget flags/changed-payload validations, explicit strong Boolean type checks, and a named field STOP message if mismatch. Entire original preceding PS1 code and all FOLLOWING signed-hash-map/actual local APK SHA and signer and read-only selected installed-device 5595 checks preserved EXACT byte-for-byte. No installer/update option; R2 mandatory `-PreflightOnly` alone, no ADB writes. Clean ZIP extraction, CRC/member-byte verification, and **14/14 source-static tests PASS** (8 original + 6 new diff/coverage/pins/no-write tests). No local Windows PowerShell binary available; actual Windows R2 execution **pending**. This is diagnostic correction NOT proof R4 report itself is valid or new APK installed.

**NEXT:** extract R2 over existing Bridge-Test, overwrite old `tools/Test-SAOMD-v05b-R4-PreflightOnly.ps1`. Re-run same R1 command unchanged:
```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\Test-SAOMD-v05b-R4-PreflightOnly.ps1 `
  -V05a "C:\SAOMD-v0.5a-OwnedProfile-Base-Delta-r3" `
  -V045 "C:\SAOMD-v0.4.5-PhaseBurst-Delta" `
  -R4 "C:\SAOMD-v0.5b-R4-Scene-Observer-ARM64-Delta" `
  -PreflightOnly
```
If it STOPs again, request exact first `STOP: R4 report: <field>` line, do NOT change JSON to pass; inspect true origin and scope. If completes local/device R2 read-only PASS, separately review and explicitly authorize a future one-ARM64 inherited install (not supplied/approved yet). **Never install, retry old v05a BASE installer, uninstall/clear data, touch other 5575/5585, backend Edge v16, old manual account, Scout or draws.**


## v0.5b R4 one-ARM64 signed Windows BUILD verified; separate ACTUAL 5595 DEVICE PREFLIGHT R1 prepared — 2026-09-29 SGT

USER has already posted actual Windows Node suite **9/9 PASS**, Python builder suite **6/6 PASS** and R4 `--review-only PASS`, then actual successful `--build-only` on the existing Windows project. ONE NEW signed ARM64 APK in `C:\SAOMD-v0.5b-R4-Scene-Observer-ARM64-Delta\signed\split-01-aligned-debugSigned-aligned-debugSigned.apk` has SHA256 **`ac06c532f70a1e8964dc1e0a86d41983b69ccebd4498a9dc53896d56abfe8487`**, v1/v2/v3 verified, signer `1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`, user report `C:\SAOMD-v0.5b-R4-Scene-Observer-ARM64-Delta\standalone-v05b-r4-scene-probe.json`. User pasted COMPLETE JSON in chat. **NO APK installed yet.** Current installed 5595 v05a BASE prior pinned hash `9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b`; v045 inherited ARM64 expected hash `b6ff062c7727453b482a2767ab3c49e0ebb8188667ad522c9c569be2495908d2`; must now reconfirm ACTUAL device bytes, no assumptions.

Prepared standalone read-only preflight package **`SAOMD-v0.5b-R4-5595-Device-PreflightOnly-R1.zip`** (7,961 bytes, SHA256 **`7a8d01f76cdea58eb4a17be77712b3e2d0968477559891e0b4f143d5bd4310f4`**; THREE files):
- `tools/Test-SAOMD-v05b-R4-PreflightOnly.ps1` (SHA256 **`88f566b23b4fd498d1d749468ca6e846b90186d18aed9014fdf23b919412f3e8`**)
- `tests/test_v05b_r4_device_preflight_source.py`
- `README-v05b-R4-PREFLIGHT-ONLY.txt`.

Source test suite: **8/8 PASS when ZIP extracted into a completely EMPTY independent folder**, ZIP CRC and exact member bytes PASS. Windows PowerShell 5.1 runtime NOT locally available; **actual user device test PENDING**. The PS1 only accepts mandatory `-PreflightOnly`; has NO install/update option. Local: checks EXACT one signed v05a BASE, one v045 ARM64, one NEW R4 ARM64, exact three JSON report scopes/maps/lineage/8 inherited split count/zero writes, all three pinned hashes and signer via keytool. Device: requires already-connected `127.0.0.1:5595` only, ADB get-state/get-serialno, `pm path` nine unique splits, `dumpsys package` build555, read-only `adb pull` of ACTUALLY INSTALLED BASE and ARM64 into disposable WINDOWS temp, hash/cert byte-compare to **v05a BASE + v045 ARM64** predecessor. Reuses actual prior Windows-proven PS5.1 ADB-progress-stderr fix: `Start-Process -Wait -PassThru -NoNewWindow -RedirectStandardOutput/RedirectStandardError` and strict ExitCode/file check. Cleans temp. Does not access logs/tokens/app saves, install or push, silently connect/create other emulator, enable Scout, touch Supabase. If installed ARM64 already equals new R4 or unexpected digest, STOP, do not retry any installer.

**NEXT USER STEP**: extract ZIP over `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test` and run exact read-only check:
```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\Test-SAOMD-v05b-R4-PreflightOnly.ps1 `
  -V05a "C:\SAOMD-v0.5a-OwnedProfile-Base-Delta-r3" `
  -V045 "C:\SAOMD-v0.4.5-PhaseBurst-Delta" `
  -R4 "C:\SAOMD-v0.5b-R4-Scene-Observer-ARM64-Delta" `
  -PreflightOnly
```
Expected final `PASS: v0.5b R4 PRE-FLIGHT ONLY on 127.0.0.1:5595. NO package update session exists.` User sends COMPLETE output. No new install script/permission yet. After FULL device PASS, design separate guarded one-ARM64 inherited package update only with user explicit authorization and fresh preflight, preserving v05a BASE, 8 other splits, game saves/Keystore. User eventually uses `SAOMD_SCENE` manual action markers to attribute 21 accessor calls from R4, not time-guessed scenes. Keep no backend changes/Scout off, old manual 952 account parked.


## v0.5b R4 USER WINDOWS Node 9/9 + actual ONE signed ARM64 build SUCCESS — 2026-09-29 05:50:56 SGT

User posted full PowerShell output from `node --test tests/test_v05b_r4_scene_probe.test.cjs`: **9 tests, 9 PASS, 0 FAIL** (~83.3862ms), completing the prior six Python tests and `--review-only` PASS. User then executed SOURCE-ONLY `python -X utf8 -m tools.build_standalone_v05b_scene_probe --v05a "C:\SAOMD-v0.5a-OwnedProfile-Base-Delta-r3" --v045 "C:\SAOMD-v0.4.5-PhaseBurst-Delta" --bundle "C:\SAOMD-Bridge-Build" --output "C:\SAOMD-v0.5b-R4-Scene-Observer-ARM64-Delta" --build-only`. Actual Windows pinned preflight PASS; uber-apk-signer v1.3.0 processed ONE ARM64 APK with 0 errors, zipalign and signature [v1,v2,v3] PASS, cert SHA256 **`1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`**; signed R4 ARM64 APK SHA256 **`ac06c532f70a1e8964dc1e0a86d41983b69ccebd4498a9dc53896d56abfe8487`**. Original signed installed target baseline as verified by builder: v05a BASE SHA **`9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b`**, v045 ARM64 SHA **`b6ff062c7727453b482a2767ab3c49e0ebb8188667ad522c9c569be2495908d2`** (the builder verified local source files only, not actual currently installed device). New source agent embedded SHA **`ca64d0c16bc8ae427d4d88a1a5ebc9a50ea9045060e0b6f52f3f7f2ab9849e5e`**, unchanged original native `.so` SHA **`71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952`**, Gadget SHA `c87c53efc10a9b6f2f4259b7b962d403cac729d6ee6f6a83f679489f92671a3a`. Build report JSON `version:"0.5b-r4"`, build555, target 5595, inherit-existing mode, replace split01 only/eight inherited, `device_verified:false`, `native_save_modified:false`, `global_roster_modified:false`, `backend_write_endpoints_called:false`, `scout_enabled:false`, `charged_draws_enabled:false`, and final line **`PASS: ONE signed R4 ARM64 source-observer build. NO APK INSTALLED; request separate device preflight.`** Installed game remains working v05a BASE + old v045 ARM64 until a separately authorized guarded inherited one-ARM64 update.

User says they cannot find the 'standalone json file', though the FULL JSON is already printed in their PowerShell log. Inspected exact builder Python source from R4 ZIP: `(output/'standalone-v05b-r4-scene-probe.json').write_text(json.dumps(report,indent=2)+'\\n','utf-8')` BEFORE `print(json.dumps(report,indent=2))`. Therefore it SHOULD exist at precisely `C:\SAOMD-v0.5b-R4-Scene-Observer-ARM64-Delta\standalone-v05b-r4-scene-probe.json`; NOT inside `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test`, nor `signed` subfolder. Ask user to `Test-Path -LiteralPath "C:\SAOMD-v0.5b-R4-Scene-Observer-ARM64-Delta\standalone-v05b-r4-scene-probe.json"`, then `Get-Content -LiteralPath ... -Raw`. If True, no need resend file since user's pasted log includes report. If False, `Get-ChildItem -LiteralPath "C:\SAOMD-v0.5b-R4-Scene-Observer-ARM64-Delta" -Recurse -Filter *.json | Select-Object FullName,Length`; STOP if actual report missing, do not recreate report from console as proof. No installer command yet: NEXT prepare separate READ-ONLY actual installed 5595 -PreflightOnly script that verifies currently installed v05a BASE SHA and v045 ARM64 SHA via ADB pull, package555/nine splits/cert, new signed R4 ARM SHA/cert and exact report; no device writes. Only after actual preflight PASS should independently request user approval for one-ARM64 inherit-existing install; never rerun old v05a guarded BASE updater. No backend writes, old manual 952 parked, Scout disabled.



## v0.5b R4 USER Windows 6/6 Python + local review-only PASS; Node result outstanding — 2026-09-29 SGT

USER extracted `SAOMD-v0.5b-R4-Event-Labelled-Scene-Observer-SOURCE-R1.zip` into actual existing Bridge-Test and supplied Windows PowerShell output. `python -X utf8 -m unittest discover -s tests -p "test_standalone_v05b_r4_builder.py" -v`: all SIX named tests PASS, in 0.058s. `python -X utf8 -m tools.build_standalone_v05b_scene_probe --v05a "C:\SAOMD-v0.5a-OwnedProfile-Base-Delta-r3" --v045 "C:\SAOMD-v0.4.5-PhaseBurst-Delta" --bundle "C:\SAOMD-Bridge-Build" --review-only`: **PASS** agent syntax/source guard, exact signed v05a BASE + old v045 ARM64, original game/Gadget assets and signing certificate; agent SHA256 `ca64d0c16bc8ae427d4d88a1a5ebc9a50ea9045060e0b6f52f3f7f2ab9849e5e`; explicit `PASS: REVIEW ONLY. No APK signed, no device/ADB/game/backend write.` **User did not include the separate nine-test Node output**, so do NOT mark that suite user-Windows-PASS. Local isolated Node 9/9 passed during source package preparation, but user runtime needs confirmation.

**NEXT SAFE STEP:** enforce Node suite PASS before SOURCE BUILD ONLY; avoid one more unnecessary review-only repeat. User PowerShell:
```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
node --test tests/test_v05b_r4_scene_probe.test.cjs
if ($LASTEXITCODE -ne 0) { throw "R4 Node tests failed. Build cancelled." }
python -X utf8 -m tools.build_standalone_v05b_scene_probe `
  --v05a "C:\SAOMD-v0.5a-OwnedProfile-Base-Delta-r3" `
  --v045 "C:\SAOMD-v0.4.5-PhaseBurst-Delta" `
  --bundle "C:\SAOMD-Bridge-Build" `
  --output "C:\SAOMD-v0.5b-R4-Scene-Observer-ARM64-Delta" `
  --build-only
```
Output directory MUST NOT already exist (builder refuses overwrites). The build performs pinned source+asset preflight again, stages and SIGNS **one ARM64 split only**, verifies cert/full non-script payload byte preservation and emits `standalone-v05b-r4-scene-probe.json` with new signed ARM64 SHA; **NO ADB or installation**. User to supply full Node and Windows Java signer/build output + JSON before next separate *actual-device, installed-v05a-baseline read-only -PreflightOnly* script. No `-Apply` installer for R4 exists or approved. Never use old v05a installer again, uninstall/clear storage or change 5595 other splits/Keystore. Keep Scout OFF, Edge v16 and old legacy manual account parked.



## v0.5b R4 BOUNDED SCENE-READER OBSERVER SOURCE R1 READY; clean extracted tests PASS — 2026-09-29 SGT

After USER Windows Node v24.15.0 self-contained R3.1 preview **13/13 PASS**, prepared follow-up source overlay **`SAOMD-v0.5b-R4-Event-Labelled-Scene-Observer-SOURCE-R1.zip`**, **17,326 bytes**, SHA256 **`5a5e4fc50687336861c833b0ffa6e93c387333f435d86dd04b61dd1bd45eca02`**; seven files: `client/standalone_boot_v05b_scene_calls.js`, `tools/build_standalone_v05b_scene_probe.py`, `tools/Mark-SAOMD-v05b-Scene.ps1`, `tests/test_v05b_r4_scene_probe.test.cjs`, `tests/test_standalone_v05b_r4_builder.py`, `docs/V05B_R4_EVENT_LABELLED_NATIVE_SOURCE.md`, `README-v05b-R4.txt`. ZIP CRC/byte equality verified and entire 7-member ZIP clean-extracted into a separate directory: Node syntax and **9/9 mocked Frida tests PASS**, Python compile and **6/6 Python source/synthetic ZIP tests PASS**, builder `--help` PASS. No actual Windows predecessor review/build or emulator install yet.

The new Frida script is BOUNDED/read-only and checks exact module size 40330480, two accessor opcodes `0x91038000`/`0xD65F03C0` and all 21 direct BL targets to original GameApi character-vector accessor RVA `0xDDA7F0` BEFORE hooking ONLY that accessor. It counts caller return RVAs in 750ms windows/2200ms gap, max 50 independent windows and 2400 calls/window, auto-detaches by ~150s. Logs only aggregate counts/tag `SAOMD_R4`; screen attribution is manual via future PowerShell helper Android Logcat tag `SAOMD_SCENE` (must not assume fixed schedule). No tokens, character data, addresses or native pointer logs; no memory edits or global vector/Save/backend changes. Build-only helper verifies exact **installed-proven** new signed v05a BASE SHA256 `9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b`, old v045 ARM64 SHA256 `b6ff062c7727453b482a2767ab3c49e0ebb8188667ad522c9c569be2495908d2`, cert `1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`, full original native game SHA `71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952` and Gadget via existing helper, and stages/signs just one ARM64 split without touching device if later explicitly `--build-only` requested. Sources in ZIP are not yet committed individually; full package handoff also appended `docs/V05B_R4_EVENT_LABELLED_NATIVE_UI_GATE.md` (commit `a6adcf5062c97ed673ae8d68371b489b8c9799fa`).

**NEXT USER STEP: OVERLAY ZIP onto EXISTING Bridge-Test (not an empty standalone project), then SOURCE TESTS AND READ-ONLY LOCAL ASSET REVIEW ONLY**:
```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
node --test tests/test_v05b_r4_scene_probe.test.cjs
python -X utf8 -m unittest discover -s tests -p "test_standalone_v05b_r4_builder.py" -v
python -X utf8 -m tools.build_standalone_v05b_scene_probe `
  --v05a "C:\SAOMD-v0.5a-OwnedProfile-Base-Delta-r3" `
  --v045 "C:\SAOMD-v0.4.5-PhaseBurst-Delta" `
  --bundle "C:\SAOMD-Bridge-Build" `
  --review-only
```
Expected Node9/Python6/local SHA/cert/asset checks PASS. Submit full output; STOP before `--build-only`, do not install any APK. `--review-only` uses two exact local signed APKs and existing helper modules used by user's prior v045 successful build; no ADB, no BlueStacks connection, no signing/output folder. Later separately BUILD only, inspect signer report/new SHA, then new actual installed v05a baseline -PreflightOnly before any explicitly approved one-ARM64 partial install. Original v05a user-verified Town/Party/Selector and owned-profile inventoryCount1 partyCount1 remain protected on 5595; Edge v16, Keystore, 9 splits, old legacy manual account and Scout OFF unchanged.



## v0.5b R3.1 SELF-CONTAINED PREVIEW: USER WINDOWS NODE v24.15.0 PASS — 2026-09-29 SGT

USER extracted corrected five-file `SAOMD-v0.5b-ReadOnly-Owned-UI-Projection-SelfContained-R3.1.zip` over local Bridge-Test folder and supplied Windows PowerShell output. `Test-Path .\client\registered_owned_roster_policy.mjs` → **True**. Actual `node --test tests/test_registered_owned_ui_projection.test.mjs` on their earlier-reported Node **v24.15.0** yielded **13 tests, 13 PASS, 0 FAIL, 0 skipped, 87.1738 ms**. Passed all named cases: starter-only preview uses backend Kirito level1 not DummyDriver70; legitimately earned second character replaces Party leader and favourite without deleting Kirito ownership; favourite nullable; missing owned native master BLOCKS whole projection; wrong player receipt fails; incomplete snapshots fail; duplicate native/master and malformed server rows rejected; immutable preview/no native/backend writes or secret logging; 3-slot dynamic party; synthetic EXACT 952 DummyDriver local members → exactly 1 proposed server-owned Kirito, 951 excluded from preview WITHOUT deleting/modifying global native entries. This is the FIRST real user Windows Node PASS after R3 original ZIP packaging error; no APK/game/database changes. The current working installation is v0.5a signed BASE + inherited v0.4.5 ARM64, nine splits, target 127.0.0.1:5595, authenticated GET /v1/owned-profile verified on Android, Town/Party/Member Selection visually normal.

**NEXT**: investigate scene-specific original build555 UI-local list-builder ownership with bounded, manually labelled Town/Party/MemberSelection read-only observation; do NOT patch or splice GameApi +e0 global vector, assume hardcoded 11001 gate general, import old legacy roster, or claim the pure R3.1 JS preview already filters installed UI. The 13 tests only verify data projection in Node, not native runtime. Avoid making another redundant R3.1 ZIP; move into purposeful native scene attribution. Backend Edge saomd-api v16 and Scout/draw policy untouched.



## v0.5b R3 Windows Node missing dependency ZIP packaging HOTFIX — 2026-09-29 SGT

USER extracted initial source-only `SAOMD-v0.5b-ReadOnly-Owned-UI-Projection-R3.zip` and ran `node --test tests/test_registered_owned_ui_projection.test.mjs` under **Node v24.15.0**. It stopped before test execution at **ERR_MODULE_NOT_FOUND** because `client/registered_owned_ui_projection.mjs` imports sibling `client/registered_owned_roster_policy.mjs` which was already on the GitHub branch but NOT INCLUDED in original FOUR-member downloadable R3 ZIP. This was a release-packaging oversight; no tests actually ran on Windows, no installed APK/data/backend changes. Do not change source import path or bypass validation.

Prepared complete replacement five-member ZIP **`SAOMD-v0.5b-ReadOnly-Owned-UI-Projection-SelfContained-R3.1.zip`**, **10,878 bytes**, SHA256 **`c0f02b10116900d5fa7c768df8ccee37ac0706f5c60ad051c26350e0fb2bd7c4`**. It includes exact current GitHub branch `client/registered_owned_roster_policy.mjs` verified BYTE-EXACT by Git blob SHA **`90a0fb5a08845aa63ed02d843b392e7125113ad6`**, unchanged R3 `client/registered_owned_ui_projection.mjs` and unchanged synthetic regression `tests/test_registered_owned_ui_projection.test.mjs`, plus doc and updated README. ZIP CRC/member-byte roundtrip PASS. **Most importantly, extracted the ZIP into a BRAND NEW EMPTY test directory (only five files) and ran `node --check` on both client modules and `node --test tests/test_registered_owned_ui_projection.test.mjs` under Node v22.16.0: 13/13 PASS, 0 fail.** User's v24.15.0 runtime still needs one actual Windows rerun; no local v24 claim.

**NEXT USER INSTRUCTION:** extract entire R3.1 ZIP over `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test` (overwrite original R3 source when prompted). Run:
```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
Test-Path .\client\registered_owned_roster_policy.mjs
node --test tests/test_registered_owned_ui_projection.test.mjs
```
Expect `True`, then `# tests 13, # pass 13, # fail 0`. User sends full output. This source-only preview test does not require BlueStacks/ADB; keep proven v0.5a BASE + v0.4.5 native ARM64, original 5595, all nine splits, Keystore, Supabase Edge v16 unchanged. Do NOT re-run v0.5a installer, uninstall/clear data or enable Scout. Need later identify screen-specific safe native UI surface before live owned-only character display can be implemented.



## v0.5b USER R2 STATIC REPORT ANALYZED; OWNED UI PURE PROJECTION R3 COMMITTED + TESTED — 2026-09-29 SGT

USER supplied actual user-generated `SAOMD-v05b-Focused-UI-Builders-R2.txt` (1,937 lines, SHA256 **`8bdcde4812fed91df906a74e86a7701c3ae26c476c3ae3ed72206fed96c91ce3`**) after successful R2 Windows static-only operation. Confirms pinned original ELF hash and +e0 accessor exact instructions, 21 direct executable reader sites, 13 expanded candidates, helper bodies. **NEW finding:** `0xCB060C` provably makes a SHALLOW separate copy of the original pointer vector: allocate `count*8`, memcpy 8-byte member pointers, no cloning/filtering/source-vector mutation. **NEW finding:** `0x13B75E0` fetches game-data table rows and implements a comparison predicate; account ownership NOT established. `0x13B709C` builds separate 32-bit `x19+0x808..0x818` values after predicate. `0x13B8930` and `0x13BA120` iterate character data and construct UI-like objects via `0x13B8BD0`, but NONE yet attributed to a specific Town/Party/Member Selection scene. Protected getter target names alone cannot classify field: char+0x18 master, char+0x290 unverified. Hardcoded Kirito gate `0xE91590` not general owned roster. User has already explicitly confirmed post-v05a **Town, Party, Member Selection DISPLAY NORMALLY**; real 05:05 PID8242 `SAOMD_PROFILE owned-profile-verified inventoryCount=1 partyCount=1 native-save-unchanged`. This completes v05a smoke, NOT v05b UI filtering.

Implemented pure, fail-closed **`client/registered_owned_ui_projection.mjs`** on `codex/personal-backend` (create commit `898ab823c9dc926c2d790d6d47ec534f914337ca`), importing current `client/registered_owned_roster_policy.mjs`. New **`tests/test_registered_owned_ui_projection.test.mjs`** committed (create `c34ee8ef92eb556a3d9376401ab1596c249b24e6`, 952-size regression commit `e464ae41e90b1be9c35d6edc1a8c13ac4198ae39`). Pure module proposes dynamic N backend-owned display metadata at server levels, Party, favorite and formation revision; local DummyDriver local ID only for master-ID mapping, not ownership, cannot import historical 952. If any truly server-owned character lacks native mapping, returns **blocked preview with NO partial entries**. Kirito default is NOT permanently pinned. Result explicitly `nativeMutationAllowed:false`, `globalGameApiVectorMutationAllowed:false`, `nativeSaveModified:false`, `backendMergeAllowed:false`, `scoutEnabled:false`. No game runtime hook/install/API write.

LOCAL Node v22.16.0 `node --test tests/test_registered_owned_ui_projection.test.mjs` passed **13/13** (including synthetic exactly 952 DummyDriver entries -> one server owned Kirito level1, 951 unowned excluded from *preview* only, no source mutation; multi-character Party1/favorite changes, missing native master abort and identity errors). Tests integrated a local behavior-equivalent current branch `registered_owned_roster_policy.mjs`. Full doc committed `docs/V05B_R2_VERIFIED_AND_UI_PREVIEW_R3.md` (commit `5205dcf0a4db58785039a4be7d6a0d4f015c23f9`).

Downloadable SOURCE-ONLY 4-file overlay **`SAOMD-v0.5b-ReadOnly-Owned-UI-Projection-R3.zip`**, final 8,203 bytes, SHA256 **`91cd38e856add846066b4b4d4a4c381b87ec1af20b675047814de7bd57bc13ef`** (module/test/doc/README; ZIP CRC and exact member-byte roundtrip PASS). Zip doc and committed doc have same facts but different wording, both safe. Extract into existing `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test` without deleting old source, optional `node --test tests/test_registered_owned_ui_projection.test.mjs` read-only unit test (NO ADB/BlueStacks needed). This is NOT a signed APK or v05b on-device integration; **installed game remains v05a BASE + v045 ARM64** and visible native DummyDriver list has NOT yet been filtered.

**NEXT real engineering gate:** identify actual Town/Party/Selector UI-specific builder/surface among `0x13B8930`, `0x13BA120` or other vector readers using controlled SCENE-LABELLED bounded read-only observation (not the misleading old schedule-based getter-only bursts), prove stable safe temporary UI-local collection before any native write. Never mutate global +e0 vector, patch predicate globally, retain expired native pointers, uninstall/reinstall, clear Keystore, import manual legacy 952 inventory or enable Scout yet. Main registered account only one free master11001 level1 with initial Party1/favorite, future legitimately owned N character choices can replace Kirito; Edge v16 unchanged.


## v0.5a UI SMOKE USER PASS + v0.5b R1 21-SITE USER FILE ANALYZED; focused static R2 READY — 2026-09-29 SGT

USER explicitly confirms Town, Party and Member Selection all **display normally** after installed v0.5a. Alongside on-device `SAOMD_PROFILE v0.5a owned-profile-verified inventoryCount=1 partyCount=1 native-save-unchanged`, signed BASE post-install hash/cert and retained v045 ARM64/nine splits, v0.5a authenticated profile AND visual UI regression are now **PASS**. Do not confuse this with yet-unimplemented native owned-only list filtering: DummyDriver generated 952 local objects still exist, registered backend owns only 1 starter Kirito level1.

USER uploaded exact 858-line `SAOMD-v05b-UI-Vector-Readers.txt` (SHA256 `4cdeeb7fad115da23f1d5c41fae8392fdb04291ce0eef68a007e1895d8280eba`). This validates original build555 ELF hash, exact `GameApi +0xe0` vector accessor RVA `0xDDA7F0`, **21 direct executable BL sites**; does not establish scene ownership or show indirect/cached reads. IMPORTANT technical correction: R1 “master-getter” and “level-getter” labels are shared protected-value call-target names; actual field depends on pointer offset, e.g. `char+0x40` at `0xB58554` is NOT automatically master ID; `char+0x290` is NOT necessarily level. `0xE91590` and `0xE90DF0` relate to hardcoded Kirito search, not dynamic Party. v045 Party-B 71 getter returns at `0xE915B0` reflect the one 11001 match after 70 others, not 71 owned. Old MemberSelection sampled getter zero is inconclusive about UI vector/caching.

Source-only follow-up `SAOMD-v0.5b-Focused-UI-Builder-Static-R2.zip` **19,913 bytes**, SHA256 `3c3e8328a357ee16a149745fbb53e9684cbebd2dfbe09559af77d2220fca854a`. It layers original unchanged helper source plus NEW `tools/trace_v05b_focused_ui_builders.py`; expands 13 selected candidates (including group `0x11218C0,0x11A7F04,0x11AA35C,0x11B4C40,0x11B8D88,0x11B9D94,0x13B709C,0x13B8930`) and helper bodies `0xCB060C`/`0x13B75E0` without hooking the live device. Local ZIP CRC/member-byte verification PASS; `py_compile` PASS; 15/15 isolated synthetic ELF/unit tests PASS. NOT YET executed on user's real pinned Windows static signed native file. Full evidence analysis and instructions `docs/V05B_VECTOR_READER_CORRELATION_RESULT.md` at commit `c9b306967cb31cef4b794f0a2c4d54de431cd1d1`.

**NEXT USER COMMAND** after extracting R2 source ZIP into existing `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test`:
```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
python -X utf8 -m tools.trace_v05b_focused_ui_builders `
  --apk "C:\SAOMD-v0.4.4-TownParty-Delta\signed\split-01-aligned-debugSigned-aligned-debugSigned.apk" `
  --out "C:\Users\chio1\Downloads\SAOMD-v05b-Focused-UI-Builders-R2.txt"
```
Upload TXT. Uses old v044 APK only as same pinned original game ELF STATIC evidence: DO NOT INSTALL/DOWNGRADE. Stop if pinned hash/instruction fails. Current v05a installed 5595, original v045 inherited ARM64, Keystore/account and backend Edge v16 unchanged. No Scout/native changes/DB writes.



## v0.5b source-only static UI vector-reader investigation PACKAGE READY — 2026-09-29 SGT

v0.5a Android runtime owned profile is ALREADY USER-PROVEN on original 5595 (05:05:44, inventoryCount1 partyCount1, native-save-unchanged; preceding v04 /me and player-state PASS). Distinguish this from original UI owned-only rendering, which is **not yet implemented or visually confirmed** after v05a. No second v05a install.

Prepared **`SAOMD-v0.5b-ReadOnly-UI-Vector-Reader-Study-R1.zip`** (12,615 bytes; SHA256 **`5a566295ce5e8e26ed3c9172654d7fcb7db230b7886a5b5aa592c466381964c1`**) as SOURCE-ONLY 5-file overlay: unchanged previous `tools/trace_v045_callers_static.py` and `tools/trace_v045_kirito_lookup.py`, new `tools/trace_v05b_ui_vector_readers.py`, `tests/test_trace_v05b_ui_vector_readers.py`, README. ZIP CRC and member-byte roundtrip PASS; seven isolated synthetic ARM64 ELF/unit tests PASS; Python py_compile PASS. NOT YET run on user's real signed old ARM64; report is pending user execution. Full precise handoff: `docs/V05B_UI_NATIVE_READER_STUDY.md` (commit `02d3a76eb7b4a36aae510a34f8891cab86de005f`).

The static reader verifies original signed v0.4.4 ARM64 SHA256 `55a15c29c430395a81535c553a930c30ef0445a4535bfe6b2074fd88887bce03`, original embedded build555 `libcocos2dcpp.so` SHA256 `71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952`, and GameApi +e0 vector accessor at RVA `0xDDA7F0` actual two AArch64 words `add x0,x0,#0xe0; ret`. It requires EXACTLY 21 executable direct B/BL XREFs (previous research count), shows a full bounded disassembly of each and nearby protected getter BL calls, with warnings that proximity is NOT UI scene proof, BLR/vtables/cached refs omitted. No game/device/APK/database changes, and output TXT creation refuses to overwrite existing report.

**NEXT USER COMMAND** after extracting ZIP over current Bridge-Test (NO INSTALL):
```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
python -X utf8 -m tools.trace_v05b_ui_vector_readers `
  --apk "C:\SAOMD-v0.4.4-TownParty-Delta\signed\split-01-aligned-debugSigned-aligned-debugSigned.apk" `
  --out "C:\Users\chio1\Downloads\SAOMD-v05b-UI-Vector-Readers.txt"
```
Send generated text report plus Town/Party/Member Selection visual yes/no on current v05a. This uses the v044 signed artifact for STATIC original native image analysis only; DOES NOT downgrade/replace installed v05a/v045. Next: correlate candidate 21 vector consumers with v045 timed phase-burst samples before proposing a safe dynamic N-character UI-owned list implementation. Do not blindly splice 951 DummyDriver-generated objects, rewrite global getter, conflate 11001 Kirito gate with roster. Preserve current 5595 and Edge v16; starter Level1 Kirito editable Party/favourite; Scout OFF.


## v0.5a ACTUAL ON-DEVICE READ-ONLY OWNED PROFILE VERIFIED — 2026-09-29 05:05:44 SGT

USER ran focused read-only `adb -s 127.0.0.1:5595 logcat -d -v time -s SAOMD_PROFILE:I "*:S" | Select-String "v0.5a|v0.4"` after guarded BASE-only v05a installation. This is actual installed emulator output, PID8242 on **2026-09-29**:
```
09-29 05:05:42.547 I/SAOMD_PROFILE( 8242): v0.4 authenticated-me-ok
09-29 05:05:44.128 I/SAOMD_PROFILE( 8242): v0.4 server-state-read-only-ok inventoryCount=1
09-29 05:05:44.129 I/SAOMD_PROFILE( 8242): v0.4 installation-to-backend-uuid-verified; native-save-unchanged
09-29 05:05:44.414 I/SAOMD_PROFILE( 8242): v0.5a owned-profile-verified inventoryCount=1 partyCount=1 native-save-unchanged
```
Older PID6585 v0.4 entries at 02:58 from pre-update logcat buffer must not be mistaken for current run. Current PID8242 demonstrates real v05a new read-only authenticated `GET /v1/owned-profile` validated account ID/code/contract, backend-owned one-character inventory, one selected Party member, and count matches prior read-only v04 state. No native SAVE modification and no backend mutation/Scout/draw from v05a. **Device verification of this owned-profile contract is now PASS.** Installation SHA verification previously PASS for v05a BASE, inherited v045 ARM64, same cert, nine splits, build555.

Remaining open check: user has NOT YET explicitly supplied visual yes/no for Town, Party and Member Selection after v05a install. Ask for those observations before marking whole game UI regression PASS. Current native DummyDriver's 952 generated local character objects are still NOT server-owned. No roster-hydration or native roster splice implemented. Next design stage after visual confirmation: plan a read-only safe, dynamic N-backend-owned native/UI character visibility from validated snapshot without touching 21 GameApi +0xe0 direct readers blindly, preserving last-valid authenticated snapshot, Party/favourite choices and exact master vs backend-owned vs local ID distinction. Keep current 5595, Edge v16, protected Keystore receipt, one-time Kirito Level1 starter not permanently forced into Party, original v045 ARM64, old manual 952 inventory parked. No installer reruns/uninstall/clear storage. Scout/charged draws still OFF.


## v0.5a GUARDED BASE-ONLY -Apply USER DEVICE INSTALL PASS; read-only runtime capture NEXT — 2026-09-29 SGT

USER explicitly ran `tools/Install-SAOMD-v05a-Base-Guarded.ps1 -Apply` on existing `127.0.0.1:5595`, after already successful `-ReviewOnly`. Script re-ran full R3 preflight and printed PASS local pinned v05a signed BASE and old signed v04/v045 SHA/reports/cert, installed v045 nine paths and original installed BASE+ARM64 predecessor hashes. Prompted interactive phrase; USER typed exact `INSTALL SAOMD V05A BASE ON 5595`. ADB then reported `PASS: ADB reported one inherited BASE-only package update succeeded.` Post-install read-only checks printed **`PASS: installed BASE hash and signing certificate verified.`** and **`PASS: installed ARM64 hash and signing certificate verified.`**, finishing `PASS: v0.5a BASE installed on 5595, original ARM64 inherited, nine splits retained, versionCode555.` This is signed package installation verification, NOT yet evidence of v0.5a Android GET owned-profile success or Town/Party/Selector runtime. Do not run updater a second time, uninstall/clear/retarget other emulator. Pins: new installed BASE SHA256 `9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b`, old ARM64 SHA256 `b6ff062c7727453b482a2767ab3c49e0ebb8188667ad522c9c569be2495908d2`, cert SHA256 `1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`.

**NEXT (read-only runtime verification):** User opens existing game on the same BlueStacks 5595 and observes Town/Party/Member Selection without Scout/draw. New `android/smali/SaomdStandaloneOwnedProfile.smali` writes INFO via tag `SAOMD_PROFILE`, with expected success `v0.5a owned-profile-verified inventoryCount=...`; other statuses `v0.5a owned-profile-failed-closed; previous read disagrees`, `v0.5a owned-profile-unavailable; native-save-unchanged`, `v0.5a owned-profile-invalid; native-save-unchanged`. Source verified directly from original five-file v0.5a overlay; no token/UUID logged in these messages. Run from PowerShell after opening game:
```powershell
$adb = "C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe"
& $adb -s "127.0.0.1:5595" logcat -d -v time -s "SAOMD_PROFILE:I" "*:S" | Select-String "v0.5a|v0.4"
```
Send returned lines and whether Town, Party and Member Selection visually open and respond. If no v0.5a lines, collect focused complete `SAOMD_PROFILE` log since start (do not reinstall/clear data). Keep Edge saomd-api v16 and old manual 952 inventory unchanged. This v05a is read-only authenticated contract probe only, does NOT yet swap displayed native DummyDriver inventory or enable Scout or Party writes.


## v0.5a Guarded updater -ReviewOnly USER DEVICE PASS — 2026-09-29 SGT

USER ran `tools/Install-SAOMD-v05a-Base-Guarded.ps1` using `-ReviewOnly` after extracting `SAOMD-v0.5a-5595-Guarded-BASE-Update-Review-R1.zip`. Exact Windows output shows it RE-RAN pinned R3 full read-only preflight successfully: local signed v05a BASE, signed v04 BASE and v045 ARM64 SHA+reports+cert; installed target `127.0.0.1:5595` package/build555/nine distinct paths; pull of installed BASE/ARM64; actual installed predecessors byte-match signer. Final message `PASS: REVIEW ONLY, ready for optional v0.5a BASE-only update. Nothing installed or pushed.` No APK update session or app/backend data mutation yet. This adds real Windows validation of -ReviewOnly updater mode; **-Apply path still not executed or device-verified**. 

Optional next user-driven install, ONLY if user explicitly chooses to change installed game BASE: invoke exact same command with `-Apply` instead of `-ReviewOnly`. New script freshly reruns strict pinned preflight, then requires interactive exact typed phrase `INSTALL SAOMD V05A BASE ON 5595` before ONE `adb -s 127.0.0.1:5595 install-multiple -r -p com.bandainamcoent.saomdeu <new signed BASE>` to inherit existing eight splits; checks successful ADB result, nine installed splits, build555, NEW installed BASE SHA `9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b`, retained ARM64 SHA `b6ff062c7727453b482a2767ab3c49e0ebb8188667ad522c9c569be2495908d2`, signer pin. Do not issue -Apply silently; user must make this explicit choice and type confirmation. After attempted installation error, STOP and inspect output; do not rerun blindly or uninstall/clear storage. After fully PASS successful installation, launch existing game, read only generic SAOMD_OWNED_PROFILE logs, manually verify Town/Party/Member Selection. Backend Edge v16, historical banners/charged draws and manual legacy account unchanged.



## v0.5a entire 5595 R3 installed-baseline PREFLIGHT PASSED; guarded one-BASE update review package READY (2026-09-29 SGT)

USER returned complete Windows output from R3 `tools/Test-SAOMD-v05a-PreflightOnly.ps1`:
- PASS signed new v05a BASE and previous v04 BASE/v045 ARM64 SHA256, reports and certificate.
- PASS original 5595 online, correct installed `com.bandainamcoent.saomdeu`, versionCode555 and **nine** distinct installed APK paths.
- PASS read-only ADB installed BASE pull and ARM64 pull.
- PASS both actual installed APKs byte-equal pinned signed predecessors and signer match.
- FINAL: `PASS: v0.5a PRE-FLIGHT ONLY on 127.0.0.1:5595. NO package update session exists.` / `No APK installed or pushed; app data untouched.`
Thus v0.5a Windows signed BASE **build succeeded** and actual old installation predecessor **device preflight succeeded**. Native runtime **v0.5a itself NOT yet installed/tested**. Existing working v045 remains unchanged. New signed BASE SHA256 `9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b`; installed old BASE `c61b4267f49bb1a0adad3db3b11a8c91ed2a4e3b0baa088158c89d290dbee38b`; installed existing ARM64 `b6ff062c7727453b482a2767ab3c49e0ebb8188667ad522c9c569be2495908d2`; certificate `1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`.

Prepared **`SAOMD-v0.5a-5595-Guarded-BASE-Update-Review-R1.zip`** (9,517 bytes, SHA256 `b26c423c1c30f8ef2c7863e7525a05b86507a98e7855e904c5e16e83d97d95dd`). Contains unchanged actual user-proven R3 `tools/Test-SAOMD-v05a-PreflightOnly.ps1` (source SHA256 `1226f57125f9c6e07d693dd6adc2819f97a7ccdbbf2f0de61d00bbd7b557d28b`), new `tools/Install-SAOMD-v05a-Base-Guarded.ps1`, README. ZIP CRC/member bytes pass. The new updater is **SOURCE-REVIEWED, NOT YET WINDOWS RUNTIME TESTED**. It has TWO mutually exclusive modes: `-ReviewOnly` executes pinned R3 full read-only preflight, reports READY then exits with no install; separate `-Apply` re-runs same pinned preflight and requires interactive typed phrase before one documented `adb -s 127.0.0.1:5595 install-multiple -r -p com.bandainamcoent.saomdeu <exact-signed-v05a-BASE.apk>`. ADB package partial install inherits existing eight splits; no uninstall/clear/save/credential/backend writes. After successful ADB result, read-only postcheck confirms package/version555/nine splits and pulled installed BASE equals NEW v05a SHA, inherited ARM64 equals old v045 SHA, both cert pin. No automatic retries/rollbacks on ambiguous outcome. Android inherits rest by package manager partial install semantics; old v045 native payload remains. Official ADB `install-multiple -p` documents partial application install (Android adb docs). Never use `adb install` ordinary single-APK replacement on split package.

**NEXT USER SAFE STEP** (not an install): extract ZIP over existing `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test`, then:
```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\Install-SAOMD-v05a-Base-Guarded.ps1 `
  -V05a "C:\SAOMD-v0.5a-OwnedProfile-Base-Delta-r3" `
  -V04 "C:\SAOMD-Standalone-v0.4-Profile-Delta-r2" `
  -V045 "C:\SAOMD-v0.4.5-PhaseBurst-Delta" `
  -ReviewOnly
```
Collect user output. Do not send/execute `-Apply` command or claim v05a device verification until explicit user installation approval. If ReviewOnly throws, examine output and don't bypass safety guard. Need capture v05a run-time `SAOMD_OWNED_PROFILE` generic count-only logs, and user Town/Party/Selector observation after any later successful install. Never touch 5575/5585 or old manual backend 952 inventory. Active Edge v16 unchanged.



## v0.5a Preflight initial device checks PASS; ADB progress on stderr exposed PS5.1 stop; R3 read-only pull wrapper prepared — 2026-09-29 SGT

USER ran previous R2 `tools/Test-SAOMD-v05a-PreflightOnly.ps1` on Windows PowerShell 5.1:
- **PASS** local signed v05a BASE + predecessor v04 BASE/v045 ARM64 SHA256, reports, matching signer cert.
- **PASS** existing target `127.0.0.1:5595` online, installed package `com.bandainamcoent.saomdeu`, versionCode555, exactly nine distinct APK paths.
- Actual installed `base.apk` ADB pull completed (reported 4,000,351 bytes) but its success/progress on **native stderr** was merged by `2>&1` and promoted by Windows PowerShell 5.1 `$ErrorActionPreference='Stop'` to **`NativeCommandError` at script line143**. It STOPPED before comparing pulled BASE hash and before pulling/checking installed ARM64; thus **full device preflight has NOT PASSED**. No APK installation, native game writes or backend changes.

Prepared complete replacement source-only ZIP **`SAOMD-v0.5a-5595-PreflightOnly-ADB-Stderr-Fix-R3.zip`**, 6,391 bytes, SHA256 **`d725f2d862ca649e1f022c4803ba1775956c0ceb999d9b2a50d2b2b91ed867e5`**. Exact two file members: `tools/Test-SAOMD-v05a-PreflightOnly.ps1` and `README-v05a-PreflightOnly.txt`; ZIP CRC/member-byte roundtrip PASS and script-diff verified only former TWO ADB pull call invocations replaced. R3 launches those read-only pulls through `Start-Process -Wait -PassThru -NoNewWindow` with separate Windows temp stdout/stderr files, strict `ExitCode -eq 0` plus file-existence checks, guards unusual remote path characters; then **retains** old installed BASE and ARM64 SHA256/signer assertions and temp cleanup. All pinned digests, report validation, package/version/nine splits, target serial, -PreflightOnly-only mode and absence of APK install/push intact. No Windows PowerShell runtime available in preparation environment; actual user Windows R3 test still pending.

**NEXT:** User extracts R3 over current `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test` and reruns exact preflight command (no new build required):
```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\Test-SAOMD-v05a-PreflightOnly.ps1 `
  -V05a "C:\SAOMD-v0.5a-OwnedProfile-Base-Delta-r3" `
  -V04 "C:\SAOMD-Standalone-v0.4-Profile-Delta-r2" `
  -V045 "C:\SAOMD-v0.4.5-PhaseBurst-Delta" `
  -PreflightOnly
```
Paste entire Windows output. Do not install/push or modify game/Android data. If all checks PASS, design a **separate** and guarded *BASE-only inherit-existing* update requiring user's explicit approval. Active Edge v16, v045 native split, original manual 952 inventory unchanged.



## v0.5a Preflight PowerShell 5.1 parser correction R2 — 2026-09-29 SGT

USER attempted original v0.5a `Test-SAOMD-v05a-PreflightOnly.ps1` and Windows PowerShell stopped **at parse time** (before any checks or ADB) with four `InvalidVariableReferenceWithDrive` errors on lines 36/38/41/42: quoted `"$what: ..."` was interpreted as an invalid PowerShell variable token. No install, device read/write, game data or Supabase change occurred; original v0.4.5 remains installed. Only the script's four quoted string interpolation expressions need replacement with `"${what}: ..."` to explicitly delimit the variable.

Produced full replacement **`SAOMD-v0.5a-5595-PreflightOnly-PowerShell51-Fix-R2.zip`**, 5470 bytes, SHA256 **`5285d64c7ef7936849ad6a37718bbe44c60647f955583317108d0cda2d3ca6cf`**. Contains `tools/Test-SAOMD-v05a-PreflightOnly.ps1` plus updated README. Verified ZIP CRC, exact two names and strict member-byte equivalence to the original script after reversing ONLY those four string interpolation fixes; all SHA pins, target serial, no-install-only mode, signer checks and device read-only conditions unchanged. Local PowerShell executable unavailable: **actual Windows 5.1 parse/run not yet verified**. Do not claim complete device preflight until user's new output.

**NEXT:** extract R2 over `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test`, overwrite old `tools/Test-SAOMD-v05a-PreflightOnly.ps1`, rerun SAME command:
```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\Test-SAOMD-v05a-PreflightOnly.ps1 `
  -V05a "C:\SAOMD-v0.5a-OwnedProfile-Base-Delta-r3" `
  -V04 "C:\SAOMD-Standalone-v0.4-Profile-Delta-r2" `
  -V045 "C:\SAOMD-v0.4.5-PhaseBurst-Delta" `
  -PreflightOnly
```
Send complete PowerShell output; stop on any mismatch. NO installation or device changes until successful preflight and a separately reviewed, explicitly approved inherited-BASE-only update.



## v0.5a R3 signed Windows BASE SUCCESS; separate read-only preflight supplied — 2026-09-29 04:36 SGT

USER pasted COMPLETE successful Windows build after R3 patch: Apktool **3.0.3** decoded signed pinned v04 BASE, smali compiled cleanly to `classes.dex`, replaced ONE BASE split, Uber APK Signer v1.3.0 zipalign/sign and v1/v2/v3 verification PASS **0 errors**. Output folder `C:\SAOMD-v0.5a-OwnedProfile-Base-Delta-r3`; signed new BASE `signed\split-00-aligned-debugSigned-aligned-debugSigned.apk` SHA256 **`9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b`**. Signer cert SHA256 remains **`1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`**. Auth GET only `/v1/me`, `/v1/player-state`, `/v1/owned-profile`; no credential embedded, native save modification or backend WRITE, Scout/draw disabled. New report `standalone-v05a-owned-profile.json` prints `scope=signed-standalone-v05a-base-readonly-owned-profile-inherits-v045`, build555, serial `127.0.0.1:5595`, split00 replaced/eight inherited, `device_verified:false`. Its previous pinned signed v04 BASE SHA `c61b4267f49bb1a0adad3db3b11a8c91ed2a4e3b0baa088158c89d290dbee38b`, existing v045 ARM64 SHA `b6ff062c7727453b482a2767ab3c49e0ebb8188667ad522c9c569be2495908d2`. This is proof of actual Windows BUILD/SIGNING, NOT installed/device verification. Old working 5595 Android v0.4.5 unchanged.

To avoid an unguarded install, prepared separate **`SAOMD-v0.5a-5595-ReadOnly-PreflightOnly-20260929.zip`** (5,314 bytes, SHA256 **`e80296c351f07568373603d413dd1e2d0f0f16d719e7b44730a4ee2e708846eb`**): exact `tools/Test-SAOMD-v05a-PreflightOnly.ps1` and README. ZIP CRC+member-byte roundtrip PASS; source static invariants checked including no ADB install/push/session/pm clear/uninstall commands. PowerShell actual Windows runtime NOT yet checked. Script REQUIRES switch `-PreflightOnly` and has **no update mode**. It checks pinned local new/old SHA/cert and reports (v04 is two-split; v045 ARM64-only; v05a BASE-only), then read-only ADB checks exactly target `127.0.0.1:5595`, `pm path` nine DISTINCT package APKs, versionCode555, pulls ONLY actually installed `base.apk` and `split_config.arm64_v8a.apk` to Windows temp, verifies SHA+signer vs local pinned predecessors, deletes Windows temporary copies. No game/private data, credentials, receipt or user tokens accessed; does NOT `adb connect` automatically (existing connected serial required), no installs or writes to device.

**NEXT USER COMMAND** after extracting ZIP to existing Bridge-Test:
```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\Test-SAOMD-v05a-PreflightOnly.ps1 `
  -V05a "C:\SAOMD-v0.5a-OwnedProfile-Base-Delta-r3" `
  -V04 "C:\SAOMD-Standalone-v0.4-Profile-Delta-r2" `
  -V045 "C:\SAOMD-v0.4.5-PhaseBurst-Delta" `
  -PreflightOnly
```
If existing 5595 ADB disconnected, separately `& "C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe" connect 127.0.0.1:5595` then re-run. Paste ENTIRE preflight output, no secrets. Stop on ANY mismatch; do NOT install or update until a NEW separately reviewed guarded base-only inherit-existing updater is prepared, preflight passes and user explicitly approves installation. Edge v16 and legacy manual 952 untouched.



## v0.5a R2 Windows patch guard failed; R3 source-only spacing-safe patch supplied — 2026-09-29 SGT

USER's R2 Windows command stopped during `patch_decoded`, **before APK compile/sign/install**, with:
`non-sensitive checks={"already_injected":0,"jumbo_success_log":0,"me_url":1,"plain_success_log":0,"player_state_url":1,"private_get_json":1,"read_only_entry":1}`.
The R2 guard expected two adjacent literal Smali source lines, but actual Apktool/baksmali disassembly can add blank lines/directives and change `const-string` to `const-string/jumbo`. Exact underlying formatting on USER's Windows artifact is not yet directly inspected. This is source-guard pattern mismatch; pin checks before patch were passed. Existing 5595 BlueStacks v0.4.5 remains unmodified.

Prepared **v0.5a R3 source-only hotfix ZIP** `SAOMD-v05a-Decoded-Smali-Guard-Hotfix-R3-20260929.zip`, 9,045 bytes, SHA256 **`49e00d6dc265fb45930185dcedd3e1b53d5d04a1d4c14e34b9c209b0a15a4bdf`**; ZIP CRC and member-byte verification PASS. Three member files: replacement `tools/build_standalone_v05a_owned_profile.py`, replacement `tests/test_standalone_v05a_owned_profile.py`, `README-v05a-r3.txt`. This is layered ON TOP OF original five-file v0.5a overlay (it does not include full OwnedProfile Smali).

R3 identifies **exactly one** complete success tail within `readOnlySync`: exact historical success string, `const-string` or `const-string/jumbo` to captured vN, same-register `SaomdStandaloneProfile.log` invocation, then direct `goto`, tolerating only whitespace/optional `.line` between instructions. Still requires unique originally private `getJson`, old `/me` and `/player-state`, receipt JSONObject in v5, public UUID v6, inventory count produced in v11, `.locals 13`, prior inventory summary and no duplicate injection. New call is placed **before** existing success goto; it does not edit labels or bypass error branches. Failure reports **non-sensitive structural counts only**. Original signed v04 BASE/v045 ARM64 SHA pins, signing cert/Apktool, no-install and read-only owned-profile guards unchanged. NO Scout/paid draw/native save/backend write.

Local source-only `tests/test_standalone_v05a_owned_profile.py` **14/14 PASS** using lightweight import stubs for unavailable APK build dependencies, and patch smoke tests against both original v0.4 catchall-hotfixed source and simulated realistic baksmali blank-line formatting PASS; `py_compile` PASS. **Real Windows decoded source and smali compilation/signing remain UNVERIFIED.** If R3 still fails, obtain its full non-sensitive diagnostics, then inspect actual decoded `readOnlySync` success-log instruction window rather than guessing another bypass.

**NEXT USER STEP:** Extract R3 onto `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test` over original source overlay, then build to NEW output (old directories must remain):
```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
python -X utf8 -m tools.build_standalone_v05a_owned_profile `
  --bundle "C:\SAOMD-Bridge-Build" `
  --v04 "C:\SAOMD-Standalone-v0.4-Profile-Delta-r2" `
  --v045 "C:\SAOMD-v0.4.5-PhaseBurst-Delta" `
  --output "C:\SAOMD-v0.5a-OwnedProfile-Base-Delta-r3"
```
Collect ENTIRE Windows output and `standalone-v05a-owned-profile.json` if created. Absolutely NO APK installation/ADB or BlueStacks changes until a *separate* guarded `-PreflightOnly` compares actual installed base+ARM64 split hashes, signing cert/versionCode555/nine splits on existing `127.0.0.1:5595`; require explicit install approval after passing preflight. Edge v16 and old manual 952 inventory stay untouched.



## v0.5a Windows first-build source-guard diagnostic and r2 hotfix — 2026-09-29 SGT

USER ran the original v0.5a source overlay builder on Windows, and it stopped **before smali compilation/signing/install** in `patch_decoded` at line80: `ValueError: Unexpected original v0.4 profile smali; refusing to patch`. This means the narrow source-text validation did not match Apktool-disassembled signed v0.4, NOT that the signed baseline SHA or signer check failed; latter were passed earlier in the build. Working BlueStacks 5595 is untouched. Suspected cause: Apktool can re-emit the signed large DEX's original `const-string` success log as equivalent `const-string/jumbo`, whereas the source-only fixture used pre-hotfix v0.4 text and original patcher checked exact plain opcode.

Delivered **source-only 3-member hotfix ZIP** `SAOMD-v0.5a-Source-Guard-Hotfix-r2.zip`, **7,404 bytes**, SHA256 `a4a4c681a17969327e9f00bb73cf7df122e8faf9fd0f8674d5fbd005d298897a`. Its files are replacement `tools/build_standalone_v05a_owned_profile.py`, updated `tests/test_standalone_v05a_owned_profile.py`, and `README-v05a-r2.txt`; overlay/extract into existing Bridge-Test, overwriting only these two matching code/test paths. Patch accepts exactly one of semantically equivalent plain/jumbo success-log instructions but still requires unique private getJson, /me and /player-state URLs, readOnlySync, success-tail direct goto, no preexisting injection, pinned signed v04 base/v045 ARM64 digest+cert, original verifier, and no install. On future mismatch, it prints only non-sensitive check counts (no bearer/UUID/profile). Local isolated source regression tests **8/8 PASS**, actual v04 catchall-hotfixed-source patch smoke test PASS in both plain and simulated jumbo forms; ZIP CRC/member-bytes PASS. Windows real decoded smali compilation/signing/device test **NOT YET VERIFIED**. Do not overclaim the root cause until the user's r2 output confirms it.

Next user command after extracting r2 (first failed builder created old output directory, so use NEW `-r2` output):
```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
python -X utf8 -m tools.build_standalone_v05a_owned_profile `
 --bundle "C:\SAOMD-Bridge-Build" `
 --v04 "C:\SAOMD-Standalone-v0.4-Profile-Delta-r2" `
 --v045 "C:\SAOMD-v0.4.5-PhaseBurst-Delta" `
 --output "C:\SAOMD-v0.5a-OwnedProfile-Base-Delta-r2"
```
Get COMPLETE Windows output/report or just `non-sensitive checks` if it stops again. Do not bypass source-guard, no APK install/ADB until distinct guarded `-PreflightOnly` has passed and another explicit installation approval. Active Edge v16 and original Android v0.4.5 unchanged.


## v0.5a BASE-only Android owned-profile SOURCE overlay READY; Windows build is next (2026-09-29 SGT)

Prepared source-only five-file user ZIP `SAOMD-v0.5a-ReadOnly-OwnedProfile-BASE-Source-Overlay.zip`, **13,795 bytes**, SHA256 `3feee24f849f0fdb16f41319e0fab7c05e6a0dc0fd85e24d3372c124b7ec52ea`; CRC and member-byte roundtrip PASS, local **6/6 Python source/patch tests PASS**, builder `py_compile`+CLI help PASS. **NOT** a signed APK, Windows smali compilation and real device testing have NOT occurred. Full product/build handoff `docs/STANDALONE_V05A_BASE_ONLY_HANDOFF.md`, commit `6f35cea361c8beaa9063240f1d1042f41e182dbb`.

New `android/smali/SaomdStandaloneOwnedProfile.smali` only reads existing authenticated `GET /v1/owned-profile` using background worker's reused on-device Keystore Bearer and locally saved public receipt, checks exact UUID+Player Code, complete version1/build555/scope, positive safe formation revision, rank/EXP/wallet, unique backend-owned inventory master IDs/backend-owned integer ID pairing, levels/rarity/copies/metadata, distinct Slot1..3 truly owned Party+favourite, and previously GET older player-state inventory count. Logs GENERIC counts only; never persists, merges 952 local generated offline characters, logs credentials, enables Scout or invokes backend writes. Dynamic N-character owned, not permanent Kirito-specific filter.

Source-only builder `tools/build_standalone_v05a_owned_profile.py` requires user-confirmed **signed v045 ARM64 predecessor SHA256 `b6ff062c7727453b482a2767ab3c49e0ebb8188667ad522c9c569be2495908d2`**, known existing signed v04 base SHA256 `c61b4267f49bb1a0adad3db3b11a8c91ed2a4e3b0baa088158c89d290dbee38b`, fixed cert/Apktool/signer. Rebuilds & signs **ONE replacement BASE classes.dex only**, inheriting existing ARM64 v0.4.5 and seven other splits in potential future guarded update. No ADB/install. This is safer/smaller than replacing base + unchanged ARM64. The exact source overlay can be obtained via user's conversation attachment, not yet necessarily committed as runnable source to GitHub; this doc preserves details for future reconstruction.

**NEXT ONE STEP user prompted:**
```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
python -X utf8 -m tools.build_standalone_v05a_owned_profile `
 --bundle "C:\SAOMD-Bridge-Build" `
 --v04 "C:\SAOMD-Standalone-v0.4-Profile-Delta-r2" `
 --v045 "C:\SAOMD-v0.4.5-PhaseBurst-Delta" `
 --output "C:\SAOMD-v0.5a-OwnedProfile-Base-Delta"
```
Get COMPLETE Windows output / report, including one signed BASE SHA; stop if Apktool/smali compile error and patch source, never bypass. THEN create separate guarded `-PreflightOnly` updater, requiring actual installed v04 base+v045 ARM64 hash and same signer certificate/versionCode555/nine splits on only existing `127.0.0.1:5595`; no push/install in preflight. Only after another explicit successful preflight may user run one BASE-only inherit-existing update. Never uninstall/Clear Storage/change emulator or use 5575/5585. Old manual TwinSky234 backend parked. Active Edge v16 stays unchanged.


## v0.4.5 signed Windows ARM64 SHA received and pinned for read-only v0.5 Android successor — 2026-09-29 SGT

USER ran Windows `Get-FileHash` on exact signed installed predecessor artifact `C:\SAOMD-v0.4.5-PhaseBurst-Delta\signed\split-01-aligned-debugSigned-aligned-debugSigned.apk`. Reported authoritative v0.4.5 signed ARM64 SHA256 **`b6ff062c7727453b482a2767ab3c49e0ebb8188667ad522c9c569be2495908d2`**. This resolves previously unknown actual local v045 SHA for next guarded builder. Previous signed original v0.4 BASE SHA256 `c61b4267f49bb1a0adad3db3b11a8c91ed2a4e3b0baa088158c89d290dbee38b`; original game library SHA256 `71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952`; Gadget SHA256 `c87c53efc10a9b6f2f4259b7b962d403cac729d6ee6f6a83f679489f92671a3a`; pinned signing cert `1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`.

Installed Android remains original 5595 with working v0.4 Java base + v0.4.5 read-only ARM64 (Town, Party, Member Selection previously user-confirmed normal). Backend has LIVE additive once-only starter migration and Edge v16 dynamic owned Party/Favourite, main owns one Kirito level1 and selected slot1; old manual account parked.

NEXT build should be **read-only Android Java owned-profile verification** and MUST use existing Keystore secret and no-backup public receipt with BOTH `player_id` and `player_code`, then authenticated `GET /v1/owned-profile` and validate version1/build555/scope registered-owned-profile/complete/formation_revision positive/rank1..255, owned inventory IDs+master IDs+character level/Party slot1/unique slots+members/favourite owned, never carry 952 DummyDriver members or generated level70 into authenticated inventory. Only summary log, no save/Frida native writes, no Party PUT and no Scout/charged draws. Original v0.4 `SaomdStandaloneProfile.smali` lives in the signed BASE APK, so an ARM64-only script patch cannot implement this: successor can replace only the base DEX and **inherit the pinned existing v0.4.5 ARM64 plus other seven splits**, but must create signed NEW base APK, verify BOTH signed base and installed base+ARM64 in a separate PreflightOnly before attempting same-installation inherit-existing update. Do not alter current emulator/data yet.


## BACKEND MILESTONE: one-time starter SQL deployed; dynamic Party/Favourite saomd-api v16 ACTIVE — 2026-09-29 SGT

USER instruction: `ok continue` following completed `turn476file0` static Kirito lookup study. Stopped conflating native hardcoded Kirito11001 prerequisite check with a fixed party. **User product requirement:** every newly registered account receives one-time initial free 1★ Kirito master11001 *character level1*, initially slot1 and favourite, but subsequently players can earn characters, replace/remove Kirito in PARTY, choose any owned favourite, and selections persist. Kirito remains owned, not locked as Party leader.

**LIVE Supabase MIGRATION SUCCESS** `once_only_starter_and_formation_revision`, committed SQL source `supabase/migrations/20260929030900_once_only_starter_and_formation_revision.sql` safety-reviewed commit `828190c4e01a88f25725a9538f5fd58d4ac03013`. New RLS-private `saomd.registered_starter_grants` one-time grant marker and `saomd.player_formation_revisions` optimistic revision token; registration trigger now does NOT reseed on changed non-null public Player Code; new registration seeds marker/starter/rank/Party default/favourite/revision atomically once and blocks automatic conversion of an already populated manual legacy account. Existing registered player backfilled as ALREADY GRANTED (no new items). Supabase connector reported `success:true`, then live read-back confirmed actual installed new trigger def, marker count **1**, formation rows **1**, main revision **1**, legacy grants **0**. Before/after production data match exactly: main registered account `inventoryCount1` Kirito11001, Slot1 Kirito, Favourite Kirito, 0 draws; old manual separate account inventory **952**, 51 historical draws, Party0; no account changes to owned items, wallet or previous draws. Direct public/anon/authenticated access revoked with RLS.

**LIVE `saomd-api` EDGE v16 ACTIVE** (prior v15). Deployed exact six GitHub files `index.ts`, `step_up.mjs`, `historical_rules.mjs`, `owned_profile_contract.mjs`, NEW `formation_contract.mjs`, `deno.json` after verifying proposed v16 `index.ts` stripped of intended edits was BYTE-FOR-BYTE SAME as previous live v15 and all unchanged dependencies identical. Post-deployment `get_edge_function` returned status ACTIVE/version16 and six uploaded files all byte-equal GitHub; existing `verify_jwt:false` deliberately preserved because Edge performs its own bearer token digest lookup (not a public unauthenticated data API). Existing Scout/Ranking/merge-local routes unchanged. Registered `GET /v1/owned-profile` now joins `player_formation_revisions` and includes validated **top-level `formation_revision`** in full owned/rank/Party/favourite snapshot. Read-only production JOIN returned main `formation_revision:1`, Kirito11001 **level1**, slot1 and favourite Kirito. Still no Android v0.4 GET owned-profile call.

NEW REGISTERED-only authenticated transactional endpoints:
- `PUT /v1/party` expects `{"expected_revision":1,"slots":[{"slot":1,"character_id":11001}]}`. Server validates 1–3 unique slots and masters, slot1 mandatory, no extraneous client-supplied IDs, ownership against authenticated SAME PLAYER inventory; locks players row and formation revision, rejects stale expected revision with HTTP409; deletes and inserts party slots within single SQL transaction, increments revision, responds selected Party with actual `backend_owned_id`. Supports arbitrary later-owned members, including swapping Kirito out entirely.
- `PUT /v1/favorite` expects `{"expected_revision":n,"character_id":<master or null>}`; same-player owned or null, same lock and revision protection, update profile atomically. Input cannot change inventory, native game save, Scout/wallet or other player's formation.
- Incomplete/legacy registered requirements HTTP409; malformed/unowned HTTP422; existing custom auth HTTP401. Composite PostgreSQL party/favourite foreign keys enforce same-player ownership.

GitHub commits: new pure `supabase/functions/saomd-api/formation_contract.mjs` `5eecbd7a9cc857c90b5ef11324b63eb257e6def4`; `tests/formation_contract.test.mjs` `4fe5506d4ca897780cfd86befb0ee9b012cb4810`; owned-profile revision validation `24facceb0d7b7c1259d404efeadb65d225f5ba07`; registered preview revision validation `0b0602161da11893f95c34e38974ab33927f3fdd`; both legacy fixture tests updated incl dynamic non-Kirito leader and favourite `f3ca5c278b11560caafa6d64f9de4133e8836ba3` and `7214f5935ef9464c0d0c6063987c4fcb35140e2d`; new Edge index `e8d5f02ca7412e72d501cf44e2a15c0dc7e80b44`. Local `node --test` **8/8** new formation pure tests PASS and **11/11** representative integration including owned-profile read model/revision + dynamic leader test PASS. Real authenticated production WRITE endpoints not yet exercised using user's account (do not silently mutate their party); no actual Android UI tests. Full contract/handoff `docs/DYNAMIC_FORMATION_BACKEND_V16.md` commit `3de8289e3179ce166a3d6bb87ba204a0086588c9`.

**NEXT PHASE:** produce READ-ONLY Android (v0.4 Java smali `android/smali/SaomdStandaloneProfile.smali`) authenticated `GET /v1/owned-profile` using existing Keystore-decoded bearer on background thread, validate UUID/public Player Code/complete/build555/formation revision/rank1..255/party/favourite belong to owned inventory, bounded response and safe fail-closed; only summary logs; do not install/modify native roster/save just yet. Since Java smali is inside original v0.4 BASE APK, future on-device work requires **base+ARM64 inherited multi-split update**, not one ARM64-only patch. Must obtain actual signed v045 ARM64 digest from full on-disk build report or hash, exact signed unchanged cert, compare actually installed base/v045 hashes in separate -PreflightOnly before considering install. Original working BlueStacks `127.0.0.1:5595` v0.4.5 remains untouched, user visually confirmed Town/Party/Member Selection all fine. Other 5575/5585 untouched. Never uninstall/Clear Storage/new emulator, import DummyDriver 952, use generated local ID71 as backend-owned ID, inherit offline generated level70, enable Scout/paid draws. Future v0.5 native owned-only UI must map ALL authenticated owned masters and user-selected formation dynamically; native GameApi+e0 vector has 21 direct readers, so no blind splice of 951 unowned pointers and no global native getter rewrite.


## v0.4.5 focused STATIC XREF COMPLETE — Kirito predicate is prerequisite gate, not Party ownership (2026-09-29 SGT)

User uploaded **`SAOMD-v0.4.5-Kirito-Lookup-Xrefs.txt`**, 603-line report, current chat file reference `turn476file0`. Script verified signed v044 ARM64 and exact original game SHA, explicit Kirito MOVZ master11001, protected native master+level getter direct callsites. This is purely static, NO game install or backend change.

**Confirmed routine `libcocos2dcpp.so+0xe9157c`** accesses GameApi's **`+0xe0`** character pointer vector via accessor `+0xdda7f0` (just `add x0,x0,#0xe0; ret`), loops searching hardcoded Kirito master **0x2AF9 (11001)**, reads his **DummyDriver generated** character level via getter `+0xb2d224`, then reads `char+0x268`, calls `+0xc6f930`, compares computed result to Kirito level. If its conditions pass, accesses DIFFERENT GameApi vector at **`+0xc8`** via `+0xdda7f8`, searches object ID **0xBB9 (3001)** and requires its `object+8` protected value nonzero; returns 1 else 0. Specific purpose of 3001 and +c6f930 not proven; boolean result used as **feature/prerequisite gate**, not Party roster enumerator. v045's 71 master lookups with one Kirito are the **linear search steps** until the single Kirito, NOT number of user-owned members.

Exactly **3 DIRECT executable B/BL incoming XREFs** to Kirito gate found: `0xcb7c6c` after release/check with `w1=0xb` (11), `0xe894d0` conditional branch after `w1=0x13` (19) and +e90530, and `0xe8b5a0` near release/check with IDs 11/12. Do not overclaim precise scene; indirect calls BLR/vtables not scanned. GameApi character vector accessor `+0xdda7f0` has **21 DIRECT callers** from quite different code areas including `0xb5853c`, `0xb59460`, `0xda8cc4`, `0xe90df0`, `0x11218c0`, `0x11a7f04`, etc. This reinforces NO blanket vector splice/free of 951 DummyDriver objects, NO global protected getter rewrite, NO level70 import into server starter. Full analysis GitHub `docs/V045_KIRITO_LOOKUP_XREFS_RESULT.md` at commit `3a4dafd4163c491dbd918c224bb626e45925c446`.

**USER DESIGN CLARIFICATION (per previous turn) governs v0.5 onward:** 11001 1★ Kirito LEVEL1 is a **one-time account registration starter and initial party/favourite DEFAULT ONLY**, NOT forever locked in Town/Party. Players may acquire N truly owned characters, swap Kirito out of active party, change favourite to another owned master, keep Kirito in inventory; choices survive restart/code update. Do not build permanent Kirito filter around +e9157c. Backend-owned inventory IDs, master IDs and local DummyDriver IDs are all distinct. Main server currently owns only Kirito (no Scout/charged draws); old manual TwinSky234 account's 952 records parked untouched.

**Source-only dynamic party regression tests ADDED to GitHub:** `tests/registered_owned_roster_policy.test.mjs` commit `11bb35244f299125cb6e191cb11ba13543848efa` and `tests/owned_profile_contract.test.mjs` commit `75980ba8ff9f3d030f9f7df244ac34af12ba1d86`. Both simulate legitimately owned second master12001 (backend-owned 68997), Party slot1 swapped to 12001, favourite to 12001, with starter Kirito still present in owned inventory but not Party. Existing parser/planner is already general, no production code altered by these two test edits. CI/test run status pending verification; do not claim success without checking. The migration trigger `initialize_registered_starter` currently re-runs on UPDATE OF player_code, so audit one-time marker/no-reseed before implementing actual editable Party endpoints (documented in `docs/OWNED_PROFILE_RESTORATION_PLAN.md`). No live SQL writes performed.

**NEXT WORK:** stop pursuing the Kirito-specific gate for general ownership/Party UI; prepare one-time starter trigger hardening and authenticated mutable party/favourite backend with same-player ownership FK and transactional writes, plus Java read-only `GET /v1/owned-profile` (still v0.4 Java GETs old player state). Before v0.5 native owned-only visibility, identify UI-owned-list construction for general N player-owned, preserve complete last-valid authenticated server snapshot and native Town safe failure path; do not just delete DummyDriver vector. v0.4.5 remains installed and user has confirmed Town, Party, Member Selection all normal. Same existing BlueStacks **5595** only, no new instance/uninstall/Clear Storage, Scout off.


## USER DESIGN CLARIFICATION — Kirito is a one-time starter, not a locked party member (2026-09-29 SGT)

User corrected a potentially misleading emphasis on Kirito-only native analysis: **EVERY NEW PLAYER gets exactly ONE free initial 1★ Kirito (master11001, character level1) ONCE at registration, initially placed in party slot1 (and default favourite). After onboarding the player CAN swap Kirito out, rearrange formation, remove Kirito from active party and change favourite/showcase as soon as they own alternatives. Kirito stays in their inventory. None of restart, login, re-enrollment, profile refresh, party save, changes to Player Code or native default checks may unconditionally restore Kirito to party slot1 or reset chosen favourite.** Future server-owned N-character inventory, party and Town displays are dynamic and limited to each player's actual authenticated owned set. Starter grant idempotency is separate from later legitimate Scout duplicates.

**Interpretation of v045 evidence:** the hardcoded master11001 search at native `+0xe9157c` (first hit `+0xe915b0`, 71 return calls) is useful to understand original startup/default logic, but MUST NOT become permanent gameplay/party hydration rule. It is NOT a general owned-character/party reader. v0.5 should initially show only Kirito because backend currently owns only Kirito, but after Scout/rewards it must support arbitrary owned roster/party choices by complete authenticated `GET /v1/owned-profile` and transactional writes. Existing `saomd.initialize_registered_starter()` was described in migrations as AFTER INSERT or Player Code UPDATE; **AUDIT full trigger before implementing mutable party/favourite/player-code endpoints** so it cannot reinsert Kirito into intentionally changed/empty party slot1 or override favourite when update paths execute. Add initialization marker/registration-only condition if necessary and automated tests for starter provision once, retained new slot1 after reload/profile/code update, no unwanted reseeding, and proper favourite persistence.

Updated canonical contract `docs/OWNED_PROFILE_RESTORATION_PLAN.md` at commit `846f1b88fabe80f0271362afb380317e05f18d50`. Current APK v0.4.5 remains read-only diagnostic; no native owned-only visibility, mutable Party or Scout yet. Keep existing original BlueStacks 5595 and parked old manual account unchanged. NEXT pending user file remains source-only `SAOMD-v0.4.5-Kirito-Lookup-Xrefs.txt` from previously provided local static command, but treat output as default-Kirito routine archaeology rather than long-term party implementation.


## v0.4.5 Kirito-only lookup identified STATIC; follow-up XREF source ready — 2026-09-29 03:09 SGT

The USER uploaded `SAOMD-v0.4.5-Caller-Static-Analysis.txt` (file ref `turn464file0`, 264 lines) produced using the EXACT previously signed v044 ARM64 split and pinned unchanged original build555 native image. **All SEVEN** native master getter return RVAs from live v045 resolve to direct BL to `+0xb2c9d0`. Most notably observed **`0xe915b0`** return is in routine around **`0xe9157c`**, starts with `bl +0xdce210` GameApi then `bl +0xdda7f0` and a vector begin/end read. `mov w22,#0x2af9` at **`0xe915a0` sets 0x2af9=decimal 11001 (Kirito master)**; loops pointers, passes each `char+0x18` to master getter at `0xe915ac`, and on match enters `0xe915c4`, invokes **protected character LEVEL getter** `+0xb2d224` using `char+0x70` at instruction **`0xe915c8`**. The 71 getter returns from v045 expected `Party-B` phase (1 Kirito / 70 others) are a **hardcoded Kirito search**, NOT evidence of 71 party members, a UI owned-characters-list reader, or 71 owned native items. The phase label was expected based on clock only; does not establish actual scene/function owner. DummyDriver native Kirito local ID71 with generated character level70 remains distinct from backend-owned Kirito master11001 level1. The other 6 calls operate on different structures (incl `+0x1e8`, `+0x88`, adjacent `+0x278` read) so DO NOT change protected master getter globally or splice/free 951 pointers. Member selector/Town return visually normal, zero reads during only their 650ms observed windows cannot disprove caches/direct pointer access. Existing device v045 unchanged; Java authenticates registered main `inventoryCount=1`, native state still 952 offline generated.

Created **pure local STATIC four-file ZIP `SAOMD-v0.4.5-Kirito-Lookup-Static-Xrefs.zip`**, 10,327 bytes, SHA256 `6ef96a401de52496253c17718cce840a109aedae089c30e3debb329e9c3f2aaf`, CRC/exact source byte comparisons PASS; contains previous hash-pinned signed-APK static helper unchanged, new `tools/trace_v045_kirito_lookup.py`, 8 synthetic unit tests, detailed docs. It validates exact v044 signed ARM64 APK/original game native hashes, expected Kirito-specific MOVZ and two direct master/level getter BLs, prints extended routine `0xe9157c..0xe916a0` including post-level logic, scans EXECUTABLE ARM64 ELF64 segments for direct incoming B/BL XREFs to `0xe9157c` and candidate vector getter `0xdda7f0` (cap16M aligned instructions and 30 printed sites/target), outputs local TXT only. No ADB, new APK, Android install, save/backend writes, or secrets. **8/8 unittest PASS**, compile PASS, CLI help PASS, ZIP roundtrip PASS. IMPORTANT: not run against user's on-disk native image yet. Full GitHub `docs/V045_KIRITO_LOOKUP_STATIC_HANDOFF.md` commit `7d0d0e4330249dd34e5d8091712b55abe7e720d1`.

NEXT user instruction: download latest source ZIP, extract over existing `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test`, and run ONLY:
```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
python -X utf8 -m tools.trace_v045_kirito_lookup `
 --apk "C:\SAOMD-v0.4.4-TownParty-Delta\signed\split-01-aligned-debugSigned-aligned-debugSigned.apk" `
 --out "$env:USERPROFILE\Downloads\SAOMD-v0.4.5-Kirito-Lookup-Xrefs.txt"
```
Ask user to upload `SAOMD-v0.4.5-Kirito-Lookup-Xrefs.txt`; STOP on SHA/MOVZ/ELF/BL mismatch, do not bypass. This informs **which callers invoke the Kirito-specific level lookup** and what it does after reading level. Need separate server-authoritative authenticated Java `GET /v1/owned-profile` + safe UI presentation design before any v0.5 native ownership filtering. Other BlueStacks 5575/5585 untouched. No uninstall, Clear Storage, merge of manual parked 952 inventory or Scout.


## v0.4.5 all eight live windows complete; Town/Party/Selector visually normal — 2026-09-29 ~03:00 SGT

USER explicitly confirmed **Town, Party and Member Selection ALL displayed normally** on SAME existing BlueStacks `127.0.0.1:5595` after v0.4.5 single-ARM64 in-place inherited install. User uploaded full 42-line `SAOMD-v0.4.5-PhaseBurst-Test.log` (conversation FileCite `turn457file0`). Version `v0.4.5` native script actually loaded, read-only probe attached, v0.4 Java kept encrypted installation identity, enrollment confirmed existing, health/manifest HTTP200, authenticated `/v1/me` succeeded, **`server-state-read-only-ok inventoryCount=1`**, verified installed-to-backend UUID, native save unchanged. At 02:59:02.745 complete DummyDriver **952** vector observed. At 02:59:06.452 protected native master getter scanned all 952, unique master11001 Kirito matched once with generated offline native owned ID **71** and generated offline level **70**. SERVER owns character11001 at **level1**, player rank1; these namespaces/levels must not be conflated.

**Crucial v044 problem FIXED:** all **8 independent spaced 650ms getter hook bursts completed**, total **7,466** calls, reason `all-spaced-bursts-complete` at 03:00:52.463, `noNativeChanges:true`, `serverOwnedRosterApplied:false`, native vector stayed `complete-vector(952)` across 16 synchronous observation windows. Per burst:
- Town-A @02:59:18–19: 2,435 calls, 0 Kirito, 1,808 other, 627 zero/invalid. High-frequency return RVAs `0xb7eb2c` 1,378; `0xd7b7d8` 627; `0xb80424` 235; `0xb80748` 117; `0xb649a8` 39; `0xb64b20` 39.
- Town-B @02:59:26–27: 2,480 (0 Kirito, 1,840 other, 640 invalid), same caller distribution.
- Party-A @02:59:41–42: 2,480 (0 Kirito, 1,840 other, 640 invalid), same caller distribution.
- **Party-B @02:59:49–50: 71 getter calls, 1 Kirito11001, 70 other, no invalid, all one return-address RVA `0xe915b0`**. Since the expected phase is a timing guide and this sample occurs ~64s after initial game launch near the scripted Party→MemberSelection boundary, DO NOT claim `0xe915b0` necessarily belongs to Party or that 71 is a true party count/owned subset. Disassemble/trace this site before deciding visibility interception.
- MemberSelection-A/B @03:00:06/14 and TownReturn-A/B @03:00:31/39 each 0 protected master getter calls **within their 650ms sample windows**. This DOES NOT rule out cached/direct pointer/owned-ID reads outside the hook or sampled interval. User confirmed all UI visually stable.
- Not all 952 generated objects are authenticated ownership, no native server-owned filtering yet and no Scout/draw.

**NEXT ACTION (safer than immediately another APK/Frida broad hook):** Perform STATIC callsite analysis on user's ALREADY EXISTING signed v0.4.4 ARM64 APK because the original native `libcocos2dcpp.so` has byte-identical SHA through v045. Prepared source-only THREE-file companion ZIP `SAOMD-v0.4.5-Static-Getter-Callsite-Analysis.zip`, **6,179 bytes**, SHA256 `47e33a47e41a2ffca4c56660b7908547add7ac9b7c7e455c6beea75fc26f51c5`, CRC and exact member byte checks PASS. Contains `tools/trace_v045_callers_static.py`, five synthetic `tests/test_trace_v045_callers_static.py` (**5 passed** using `python -m pytest`; pure Python compilation and CLI help PASS), `docs/V045_CALLSITE_STATIC_READONLY.md`. Static helper uses only Python stdlib by default (Capstone OPTIONAL), refuses inputs unless v044 signed APK matches SHA256 `55a15c29c430395a81535c553a930c30ef0445a4535bfe6b2074fd88887bce03` and embedded game original native SHA256 `71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952`, validates AArch64 ELF64 PT_LOAD virtual address to file offsets, prints exact BL target at **return site minus 4** and ±0x40 code context (disassembly if Capstone installed, raw branch decode otherwise) for seven caller RVAs `0xe915b0`, `0xb7eb2c`, `0xd7b7d8`, `0xb80424`, `0xb80748`, `0xb649a8`, `0xb64b20`. No ADB, network, APK install/changes, game/save/server modifications or secret output.

**User's proposed next command after extracting source ZIP over existing helper folder** (NO Android changes; no new v0.4.6 install):
```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
python -X utf8 -m tools.trace_v045_callers_static `
  --apk "C:\SAOMD-v0.4.4-TownParty-Delta\signed\split-01-aligned-debugSigned-aligned-debugSigned.apk" `
  --out "$env:USERPROFILE\Downloads\SAOMD-v0.4.5-Caller-Static-Analysis.txt"
```
Ask user to upload output TXT and STOP on any hash failure. Then inspect `0xe915b0` code context to find native consumer pattern; may need more static/function-boundary analysis before any new active observer or v0.5 actual Town filter. Keep v045 installed and other emulators untouched; never uninstall/Clear Storage, merge 952 unowned, enable Scout, or prematurely apply offline level70.


## v0.4.5 verified device preflight — 2026-09-29

User confirms local hashes/signatures for v0.4 base, v0.4.4 ARM64 and newly built v0.4.5 ARM64 all PASS. The guarded preflight connected to the existing 127.0.0.1:5595, pulled and compared the actually installed base (4,000,351 bytes) and v0.4.4 ARM64 (48,538,203 bytes): PASS. No files pushed or installed and no app data changed at this point.

Next: same updater without PreflightOnly for single ARM64 inherited update. Only after installer success, clear logcat, launch SAOMD, collect the spaced read-only Town, Party, Member Selection and Town return trace for v0.4.5; don't save party changes. Stop on any install error. Preserve the existing account, emulator and APK splits; Scout is disabled. This is diagnostic, not native ownership integration.


Last updated: 2026-09-29 (Singapore time)

## Purpose

Restore Sword Art Online: Memory Defrag (SAOMD) for personal use, using the original build-555 Android client where possible.

Current order of work:
1. Restore Scout / gacha with original artwork and historically verified banner rules.
2. Keep player inventory, wallet, retries, and duplicate handling persistent through the private Supabase backend.
3. Expand historical banners only when pool/rates/prices are sufficiently verified.
4. After Scout restoration is stable, connect solo online ranking to the original client.

This is the canonical cross-chat handoff. Read it first in a new SAOMD chat and update it after every meaningful milestone, device test, deployment, verified banner, important failure, or priority change.

## v0.4.5 Windows builder reports ONE read-only ARM64 APK; preflight pending — 2026-09-29 SGT

User extracted v0.4.5 source overlay and ran previously provided `python -X utf8 -m tools.build_standalone_v045_spaced_reader` with lineage through v0.4.4, producing `C:\SAOMD-v0.4.5-PhaseBurst-Delta`. Only the **tail** of Windows output was pasted: report fields confirm `java_profile_version_remains:0.4.0`, `native_probe:read-only spaced 650ms Town/Party getter-caller samples, eight independent caps`, `credential_embedded:false`, `scout_enabled:false`, `charged_draws_enabled:false`, `device_verified:false`, `no_uninstall_no_clear_data:true`; builder printed **`Built ONE read-only v0.4.5 ARM64 APK. Request guarded -PreflightOnly BEFORE installation.`** The actual signed v045 SHA256 and signing program's one-APK zero-error line were not present in pasted excerpt and should not be invented or marked as independently verified.

**NEXT ACTION ALREADY DELIVERED — PRELIGHT ONLY**, existing `127.0.0.1:5595`, SAOMD closed:
```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
powershell -ExecutionPolicy Bypass -File .\tools\Upgrade-Standalone-v045-On5595.ps1 `
 -Bundle "C:\SAOMD-v0.4.5-PhaseBurst-Delta" `
 -V04Bundle "C:\SAOMD-Standalone-v0.4-Profile-Delta-r2" `
 -V044Bundle "C:\SAOMD-v0.4.4-TownParty-Delta" `
 -Adb "C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe" `
 -PreflightOnly
```

The updater validates local signed v0.4/v0.4.4/v0.4.5 hashes and certificate, then pulls ACTUALLY INSTALLED v0.4 base (SHA256 `c61b4267f49bb1a0adad3db3b11a8c91ed2a4e3b0baa088158c89d290dbee38b`) and v0.4.4 ARM64 (SHA256 `55a15c29c430395a81535c553a930c30ef0445a4535bfe6b2074fd88887bce03`) to verify before ANY installation. Ask user for full PASS/error output and separately instruct without `-PreflightOnly` only if it passes. If any mismatch, STOP and do not bypass/uninstall/clear data/new instance or touch 5575/5585. User still has not expressly answered whether all prior v044 Town/Party/MemberSelection screens remained normal; request that confirmation when collecting next results.

Once a subsequent inherited single ARM64 install succeeds, clear LOGCAT ONLY before SAOMD launch and perform v045 phase-spaced Town to ~40sec, Party to ~65sec, one member selector (NO save) to ~90sec, Town to ~125sec, capture `SAOMD-v0.4.5-PhaseBurst-Test.log` with tags `SAOMD_AUTOSTART:V`, `SAOMD_IDENTITY:V`, `SAOMD_PROFILE:V`. v0.5 server-owned visibility remains NOT implemented; new backend owns only Kirito11001 character-level1/rank1, native generated 952/71/70 remains separate. Never merge/charge Scout or delete native 951.

## v0.4.4 live reader trace hits first-window 20,000 cap; v0.4.5 SOURCE overlay READY — 2026-09-29 ~02:41 SGT

User uploaded complete `SAOMD-v0.4.4-TownParty-Trace.log` (file ref `turn451file0`, 28 lines) after v0.4.4 Android one-ARM64 update on existing BlueStacks **5595**. Native script `v0.4.4` executed; v0.4 Java authenticated same installation, manifest/health HTTP200, `inventoryCount=1`. Native generated DummyDriver vector again complete at **952** on sample17, unique Kirito master11001 at local generated ID**71**, local generated level**70** (new backend level1; preserve distinct namespaces). v0.4.4 read-only native getter trace started at 02:41:15.330 but hit **20,000 globally capped getter returns by FIRST ten-second window at 02:41:25.338**, 14,850 positive non11001 results / 5,150 zeros or undecodable / 0 returned Kirito11001, 25 callsite groups but 14,818 reads were collapsed under `additional-callsites` (MAX_SITES=24). End `reason:bounded-read-cap`, getter hook detached, `noNativeChanges:true`, `serverOwnedRosterApplied:false`. This does NOT cover Party or MemberSelection reliably and zero observed Kirito returns does not mean cached/direct references absent. Do NOT delete/free/filter the 951 native character objects or assume any Party behavior from this incomplete capture. User has not separately confirmed ALL v0.4.4 Town/Party/selector UI screens in text; ask if needed.

Prepared NEW v0.4.5 SOURCE-only six-file overlay (NOT an APK): `SAOMD-v0.4.5-Spaced-Town-Party-ARM64-Overlay.zip`, size **23,594 bytes**, SHA256 **`3dd1e2f3584b1c3acb62b8b28a8dda0e89b8fef634f328abeb11acce3a5cb01d`**. Includes standalone Frida `client/standalone_boot_v045.js`, one-split source builder `tools/build_standalone_v045_spaced_reader.py`, strict PS5.1 on-5595 updater `tools/Upgrade-Standalone-v045-On5595.ps1`, Python/Node native/mock tests, and `docs/STANDALONE_V045_PHASE_BURSTS.md`. AFTER live synchronous GameApi factory / three valid 952 vectors / unique Kirito master-ID gate, protected getter `+0xb2c9d0` is attached ONLY during eight independent **650ms** burst observations spaced **+12,+20,+35,+43,+60,+68,+85,+93 sec from Kirito/native roster confirmation** (Town×2, Party×2, Member Selector×2, Town Return×2). Each burst has its own max2,500 getter returns (saturation DOES NOT stop future bursts), keeps up to128 named module-relative callsite RVA buckets + overflow and top12, fully detaches reader hook outside bursts. Finish ~106sec post native-ready. Still does not prove all pointer caches, or mutate game/backend/party/save/wallet/Scout; agent version 0.4.5 but Java profile remains v0.4.

v0.4.5 builder hard-pins actually prior **signed** v0.4.4 ARM64 SHA256 `55a15c29c430395a81535c553a930c30ef0445a4535bfe6b2074fd88887bce03`, original v0.4 signed base SHA256 `c61b4267f49bb1a0adad3db3b11a8c91ed2a4e3b0baa088158c89d290dbee38b`, original native/Gadget/signer/cert and intermediate v041/v042/v043 lineage; produces ONLY one new signed split in fresh new output directory, no Android installation. Updater verifies signed reports/local hashes/cert AND installed base/v044 hashes on ONLY 5595 in `-PreflightOnly` before any separate inherit-existing one-split install; avoids known PowerShell digest/FileInfo case-insensitive name collision.

**Verified local tests:** combined **66 Python passed**, **22 Node passed**, v0.4.5 JS syntax and Python compile PASSED; ZIP six members CRC + exact byte roundtrip PASSED. Initial 2 v045 Node test assertion failures were test index assumptions when intervening legitimate zero-call phases completed; phase-lookup assertions fixed, subsequent full 22 tests PASS. **Real Windows build, v0.4.5 APK signing, v0.4.5 device preflight/installation and Town/Party UI testing have NOT occurred.** Full source handoff GitHub `docs/STANDALONE_V045_PHASE_BURST_HANDOFF.md` commit `c7a6b593d947637be7d38277b7b329aac48cfbf8`.

**NEXT USER STEP: source ZIP extract over existing `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test`, then BUILD ONLY**:

```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
python -X utf8 -m tools.build_standalone_v045_spaced_reader `
  --v04 "C:\SAOMD-Standalone-v0.4-Profile-Delta-r2" `
  --v041 "C:\SAOMD-v0.4.1-LateRoster-Delta" `
  --v042 "C:\SAOMD-v0.4.2-Return-Delta" `
  --v043 "C:\SAOMD-v0.4.3-Kirito-Mapping-Delta" `
  --v044 "C:\SAOMD-v0.4.4-TownParty-Delta" `
  --bundle "C:\SAOMD-Bridge-Build" `
  --output "C:\SAOMD-v0.4.5-PhaseBurst-Delta"
```

Ask for COMPLETE Windows signer/report output **BEFORE any installation**. If passed, separately request `Upgrade-Standalone-v045-On5595.ps1` with `-Bundle C:\SAOMD-v0.4.5-PhaseBurst-Delta`, `-V04Bundle C:\SAOMD-Standalone-v0.4-Profile-Delta-r2`, `-V044Bundle C:\SAOMD-v0.4.4-TownParty-Delta`, pinned ADB and **-PreflightOnly**. Require PASS of actually installed base+v044 hashes. Only then separately instruct update without preflight, safe single ARM64 split inherit-existing on 5595. After success, reset LOGCAT ONLY and navigate app-launch Town until ~40s, Party to ~65s, one member selector without saving to ~90s, back Town until ~125s, capture `SAOMD-v0.4.5-PhaseBurst-Test.log` and ask if UI works. Stay away from Scout/paid draws, deleting native 951 objects or merging main registered inventory. Old manual TwinSky234 account parked. v0.5 owned-only integration **NOT YET IMPLEMENTED**.

## v0.4.4 actual installed v0.4.3 lineage preflight PASS — 2026-09-29 SGT

User ran `tools/Upgrade-Standalone-v044-On5595.ps1 -PreflightOnly` using signed v0.4.4 bundle `C:\SAOMD-v0.4.4-TownParty-Delta`, v0.4 base `C:\SAOMD-Standalone-v0.4-Profile-Delta-r2`, v0.4.3 predecessor `C:\SAOMD-v0.4.3-Kirito-Mapping-Delta` and pinned Windows ADB. Complete user output:
```text
v0.4 base + v0.4.3 ARM64 + new v0.4.4 ARM64 signatures and hashes: PASS.
already connected to 127.0.0.1:5595
/data/app/com.bandainamcoent.saomdeu-JpjyD3U6aHvOK-19dy1jz... pulled, 0 skipped. (4000351 bytes)
/data/app/com.bandainamcoent.saomdeu-JpjyD3U6aHvOK-19dy1jz... pulled, 0 skipped. (48538204 bytes)
Installed 5595 v0.4 base and v0.4.3 ARM64 byte hashes: PASS.
PASS: v0.4.4 one-split preflight; no APK pushed, no install session, no app data changed.
```
Thus BOTH local signed v0.4.4 APK SHA256 `55a15c29c430395a81535c553a930c30ef0445a4535bfe6b2074fd88887bce03` and the actual installed v0.4.3 lineage on existing 5595 are verified. **At this point v0.4.4 not yet installed** and data remained unchanged during preflight.

NEXT USER ACTION DELIVERED: rerun SAME PowerShell script/parameters but omit `-PreflightOnly` for one ARM64-only inherit-existing update. If Android installer errors, STOP; do not uninstall, clear storage, modify other emulators or replace base/other splits.

After Android installer SUCCESS: set `$adb = "C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe"`, `$serial = "127.0.0.1:5595"`, clear **only** tagged logcat with `& $adb -s $serial logcat -c` BEFORE launching game. Launch SAOMD normally. Trace window begins after first ~12–16sec when 952 complete vector and unique Kirito11001/local ID71 observed. User navigate Town ~25sec → Party ~25sec → enter member selector ~20sec (DO NOT confirm/save) → return Town ~20sec within the diagnostic 120-second reader cap. Wait until ~130sec total elapsed from launch, then `& $adb -s $serial logcat -d -v time -s 'SAOMD_AUTOSTART:V' 'SAOMD_IDENTITY:V' 'SAOMD_PROFILE:V' '*:S' | Set-Content -Encoding UTF8 "$env:USERPROFILE\Downloads\SAOMD-v0.4.4-TownParty-Trace.log"` and upload log. Confirm Town, Party, selector remained usable. Do not open Scout or run charged draws. Probe logs aggregated getter callers; absence of getter calls cannot rule out caches or direct pointer reads. Backend main remains exactly one Kirito master11001 level1/rank1, old manual account parked, v0.5 server-owned filter not yet implemented.

## v0.4.4 Windows ARM64 one-split signed build SUCCESS — 2026-09-29 02:37 SGT

User extracted v0.4.4 source-only overlay and ran `python -X utf8 -m tools.build_standalone_v044_reader_trace` with existing signed v0.4/r2, v0.4.1, v0.4.2, v0.4.3 bundles and output `C:\SAOMD-v0.4.4-TownParty-Delta`. Windows signer `v1.3.0` reported **Successfully processed 1 APKs and 0 errors in 1.35 seconds.** Signed report: scope `signed-standalone-v044-arm64-readonly-town-party-getter-trace-from-v043`, build555, target ONLY `127.0.0.1:5595`, `inherit-existing`, replaces ONLY split01 and inherits eight original splits. Existing v0.4 base pinned SHA256 `c61b4267f49bb1a0adad3db3b11a8c91ed2a4e3b0baa088158c89d290dbee38b`; existing v0.4.3 ARM64 pinned SHA256 `483b4da140f3b54894819916a3d67e1d35503e6f9dbc8908fa86ffa3c428d2c1`. **NEW v0.4.4 signed ARM64 SHA256 `55a15c29c430395a81535c553a930c30ef0445a4535bfe6b2074fd88887bce03`**; same certificate SHA256 `1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`, original game library SHA256 `71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952`, original Gadget SHA256 `c87c53efc10a9b6f2f4259b7b962d403cac729d6ee6f6a83f679489f92671a3a`, new Frida agent SHA256 `ba29a98b00a0487e5624d19d32669789b5633a89f5dbc9e7608a00828cd0e6bd`, base APK unmodified, embedded credential false, Scout/charged draws false, probe read-only bounded120s. Builder `device_verified:false` — **this means actual device installation has not occurred**.

**NEXT USER STEP DELIVERED: guarded preflight ONLY** against existing BlueStacks 5595 (keep SAOMD closed):

```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
powershell -ExecutionPolicy Bypass -File .\tools\Upgrade-Standalone-v044-On5595.ps1 `
 -Bundle "C:\SAOMD-v0.4.4-TownParty-Delta" `
 -V04Bundle "C:\SAOMD-Standalone-v0.4-Profile-Delta-r2" `
 -V043Bundle "C:\SAOMD-v0.4.3-Kirito-Mapping-Delta" `
 -Adb "C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe" `
 -PreflightOnly
```

Wait for user's FULL preflight result, including **actually installed** base and v0.4.3 ARM64 byte hash PASS before instructing removal of `-PreflightOnly`. STOP on mismatches, keep other emulators 5575/5585 untouched; no uninstall, Clear Storage, new emulator, global roster import or native writes. Following a successful separate inherited ARM64 install, read-only 120-sec bounded getter caller trace requires Town → Party → member selector (NO saving) → Town; capture tagged log `SAOMD-v0.4.4-TownParty-Trace.log`; inspect `native-kirito-master-confirmed` and `town-party-reader` aggregate events for which RVA callers appear. This does NOT establish all cached references or owned-only v0.5 support. User's new main account owns only Kirito master11001 level1/rank1, manual TwinSky234 account parked.

## v0.4.4 Town/Party bounded reader trace SOURCE OVERLAY READY — 2026-09-29 SGT

Verified user response: **YES, Town remains normal with installed v0.4.3**; complete live `turn434file0` 15-line log confirms 952 DummyDriver character objects and UNIQUE master11001 Kirito at generated local owned ID **71**, generated level **70**. New registered main backend *actually owns only master11001 level1*, player rank1/EXP0/party slot1 Kirito. ID namespaces remain distinct. Existing native app still shows offline 952; backend-owned roster is NOT applied; no Scout.

Produced SOURCE-ONLY six-file overlay `SAOMD-v0.4.4-Town-Party-ReadOnly-ARM64-Overlay.zip` **21,552 bytes, SHA256 `120ea0c36035ebee45d0a851d874037f7943de24b8295c1c730090d111c7660e`**. Contains `client/standalone_boot_v044.js`, `tools/build_standalone_v044_reader_trace.py`, `tools/Upgrade-Standalone-v044-On5595.ps1`, Python/Node safety/native/mock signing tests and detailed Windows instructions `docs/STANDALONE_V044_TOWN_PARTY_READER.md`. Read-only Frida observer uses synchronous factory `+0xdce210` to verify 3 stable complete vectors and one Kirito before installing a bounded protected getter **onEnter/onLeave** hook `libcocos2dcpp.so+0xb2c9d0`. Records only module-relative return site RVAs, aggregated Kirito/other/invalid master-return counts and 10-sec window totals over Town/Party navigation; 120-sec startup / 120-sec reader trace cap, max1024 local scan, 20,000 getter calls, up to24 named caller sites (+overflow), at most16 synchronous later factory vector observations. Does not keep GameApi pointer after callback or assume absent getter sites prove absent cached refs. No native memory writes, no save, backend, wallet, party, authentication changes, Scout or charged draws. Old v0.4 Java and other eight installed splits unchanged.

New builder requires original prior v0.4 signed base SHA `c61b4267f49bb1a0adad3db3b11a8c91ed2a4e3b0baa088158c89d290dbee38b`, actual signed v0.4.3 ARM64 SHA `483b4da140f3b54894819916a3d67e1d35503e6f9dbc8908fa86ffa3c428d2c1` + intermediate v041/v042 lineage, original game/Gadget byte equality and matching signing cert. Builds/signs only ONE ARM64 split to a new folder. New PS5.1 guard avoids prior case-insensitive digest variable collision, checks *installed v0.4 BASE + v0.4.3 ARM64* bytes on SAME EXISTING 5595; `-PreflightOnly` never pushes/installs; separate approval for one-split inherit-existing update.

**Local tests:** 59 Python helper/source/signature/mock tests PASSED with existing v0.2 manifest source hotfix layered into disposable test fixture; 13 Node native simulations PASSED (including 8 new v044 specific), Node syntax and Python compilation PASSED, ZIP six member CRC+exact byte comparisons PASSED. Earlier test attempt using superseded v0.2 manifest source had one unrelated legacy binary-manifest decode failure; applying the already-existing v0.2 manifest hotfix resolved it. No real Windows signing or device v044 preflight/installation has happened. Detailed GitHub `docs/STANDALONE_V044_TOWN_PARTY_TRACE_PLAN.md` extended in commit `86c09654dff52a9c71eb58bce0fcb86d2b1a3b1e`.

**NEXT USER ACTION:** download exact v044 overlay from this conversation, extract OVER `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test`, **BUILD ONLY**:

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

Ask for COMPLETE output from actual Windows signer; signed new ARM64 hash will be generated **by user's build** (do not invent). Then separately offer `tools/Upgrade-Standalone-v044-On5595.ps1 -PreflightOnly` with Bundle v044, V04Bundle v04, V043Bundle v043 and pinned ADB. Require local signed/cert/hash AND actually installed base+v043 SHA PASSED before separately instructing install without preflight. Once installed, gather tagged log by observing Town → Party → open member selection (DO NOT save changes) → return Town, within 120sec reader window. Remain on original 5595; no new instance/uninstall/Clear Storage, no changes to 5575/5585. Use reader trace as one input to determine safe future v0.5 owned-only Town/party integration; this stage alone does not prove cached refs or deliver gameplay changes.

## v0.4.3 Town confirmed normal; v0.4.4 Town/party read-only trace design — 2026-09-29 SGT

USER explicitly replied **YES: Town still displays normally with installed v0.4.3** after native read-only scan. Combined with `turn434file0` device log's exact Kirito master11001 → generated offline local ID71, DummyDriver level70, count952/unique masters952 and server inventoryCount1, v0.4.3 native mapping+Town stability gate is COMPLETE. Original native save was not changed; original local DummyDriver 952 are not authenticated ownership. Do not carry offline level70 into backend owned Kirito character level1. BlueStacks existing port remains **5595**; no data clears/new instances.

CREATED planning document `docs/STANDALONE_V044_TOWN_PARTY_TRACE_PLAN.md` at commit `51fb9e2994e6226c0f75b7ac9233320a88a272f1`, for next **read-only v0.4.4**: discover which native callsites read protected character master IDs from Town/Party (candidate bounded `Interceptor.attach` at verified master getter RVA+0xb2c9d0, installed AFTER immediate factory onLeave roster capture; log only bounded relative caller RVAs and Kirito-vs-unowned aggregate; do not retain GameApi pointer or infer all caches absent). Need investigate party/equipment references before any central vector filtering/cleanup. Exact future signed lineage MUST pin v0.4.3 ARM64 `483b4da140f3b54894819916a3d67e1d35503e6f9dbc8908fa86ffa3c428d2c1` plus v0.4 base `c61b4267f49bb1a0adad3db3b11a8c91ed2a4e3b0baa088158c89d290dbee38b` and cert `1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`. At time of this note, v0.4.4 APK **NOT BUILT** or tested, so do not offer install command yet. Maintain guarded one-split PS5.1 `-PreflightOnly` first and no app data wipe.

For v0.5 also upgrade v0.4 Java loader to securely fetch registered-only complete `GET /v1/owned-profile` (it currently GETs only `/v1/me` and old `/v1/player-state`) and verify via existing account UUID, public code, rank, favourite, party, ownership. Link that to tested pure `client/registered_owned_roster_policy.mjs` and safe native reader visibility after actual UI reference behavior is known; never delete/splice 951 generated native objects or import them into main account. Scout/gacha stays off until Town/party owned-only device-tested.

## v0.4.3 LIVE device result: protected Kirito master read succeeds — 2026-09-29 02:13 SGT

**USER UPLOADED COMPLETE CAPTURE:** `SAOMD-v0.4.3-Kirito-Live-ID.log`, chat file citation `turn434file0`, 15 log lines. This proves the **v0.4.3 ARM64-only Android replacement actually got installed and its native script executed** on existing `127.0.0.1:5595` without requesting another emulator. At 09-29 02:13:29–30, java-loader v0.4 had manifest/health HTTP200, existing enrollment confirmed, authenticated me OK, **`server-state-read-only-ok inventoryCount=1`**, installation-to-backend UUID verified, native save unchanged. Startup output may include `--------- beginning of crash` which is Logcat buffer header, not by itself a stack trace or evidence of app crash.

v0.4.3 read-only synchronous factory-return observer: at **02:13:31.561 sample1**, `vector-uninitialized`; at **02:13:43.466 sample17**, `complete-vector generatedCount=952`; at **02:13:47.422**, the log recorded `native-kirito-master-confirmed` with `source:DummyDriver-generated-offline-roster`, **`expectedMasterId:11001`, `localOwnedId:71`, `dummyGeneratedLevel:70`, `scanned:952`, `uniqueMasters:952`, `matchCount:1`, `targetRegisteredOwnedCount:1`, `serverStarterExpectedLevel:1`, `localIdIsNotBackendOwnedId:true`**. The next line `native-master-probe-finished reason:unique-kirito-master-captured-synchronously` indicates **2888 native factory returns, 19 samples (16 uninitialized, 3 complete), `noNativeChanges:true`, `serverOwnedRosterApplied:false`**. This validates the earlier static offline-roster candidate's predicted local ID71 and generated level70 on a REAL running device, without making level70 server-owned. The generated 952 are **NOT** a recovered original save or automatically the registered account's property. Main server-only inventory contains Kirito master11001 at level1 with rank1/EXP0, default party slot1 and favourite. Global backend-owned ID namespace is distinct from local owned ID71; never pass global server ID into native owned-ID lookups.

**Precise phase transition:** v0.4.1 stale GameApi pointer diagnosed → v0.4.2 immediate synchronous-onLeave vector located at factory `libcocos2dcpp.so +0xdce210` → v0.4.3 live native protected getters `readMaster(char+0x18)` at `+0xb2c9d0`, `readLevel(char+0x70)` at `+0xb2d224` actually read correct matching Kirito. Native GameApi character vector `+0xe0/+0xe8`, local ID at character `+0x10`. The read-only `client/registered_owned_roster_policy.mjs` has 8 tests already CI-passed on run 36443307390, and maps server-owned subset by master, rejecting unowned/ambiguous party and favourite.

**NEXT TECHNICAL MILESTONE, before v0.5 native owned-only filter:** trace Town leader/party/editor/equipment selection references and character list ownership *read-only*, including whether other native objects or cache/maps hold pointers to these generated characters. If Town/party caches pointer identity, DO NOT splice or delete 951 native objects just because GameApi char vector is now located; patch ownership-aware visibility at validated reader boundaries with complete authenticated `GET /v1/owned-profile` and last-known-good profile and separate local-ID mapping. Need verify on-device observed native Kirito master11001/localID71 and complete owned profile before any native write. v0.4 Android Java only GETs `/v1/me` and `/v1/player-state`, not `/v1/owned-profile`; that must be upgraded and bounded validation/tested. Future v0.4.4 may collect Town/party reference trace, READ-ONLY on exact existing emulator using signed ARM64-only replacement and preflight gates. No Scout/charged draws, no native save change, no forced roster merge, no data reset or new BlueStacks. **Ask user to confirm Town works on installed v0.4.3** if not yet stated.

## v0.4.3 installed v0.4.2 lineage preflight PASS — 2026-09-29 SGT

User successfully ran the guarded v0.4.3 updater on the existing BlueStacks `127.0.0.1:5595` with `-PreflightOnly`. Exact user-provided results: `v0.4 base + v0.4.2 ARM64 + new v0.4.3 ARM64 signatures and hashes: PASS.`; device already connected; pulled actually installed base **4,000,351 bytes** and ARM64 **48,538,203 bytes**; `Installed 5595 v0.4 base and v0.4.2 ARM64 byte hashes: PASS.`; `PASS: v0.4.3 one-split preflight; no APK pushed, no install session, no app data changed.`. Thus new signed v0.4.3 arm64 SHA256 `483b4da140f3b54894819916a3d67e1d35503e6f9dbc8908fa86ffa3c428d2c1` and installed v0.4.2 are lineage-compatible by guard. At this point v0.4.3 **not yet installed**; user instructed to rerun exact guarded updater without `-PreflightOnly` for ARM64-only inherit-existing update. STOP on install error, do not uninstall/Clear Storage/new instance.

After a successful Android commit, clear ONLY logcat, launch SAOMD, enter Town normally, wait ~130 seconds and capture tags `SAOMD_AUTOSTART:V`, `SAOMD_IDENTITY:V`, `SAOMD_PROFILE:V`; upload `SAOMD-v0.4.3-Kirito-Live-ID.log` and confirm Town works. Check `native-kirito-master-confirmed` / `native-kirito-mapping-incomplete`. Unique live local offline-owned ID and generated level for master11001 are STILL unverified (static candidate suggests ID71, generated level70); server-owned master11001 is level1, rank1. v0.4.3 READ ONLY, Scout off, no native filtering yet; old manual account remains parked.

## v0.4.3 one-ARM64 Windows signed build SUCCESS — 2026-09-29 02:05 SGT

User extracted the source-only v0.4.3 Kirito live-ID overlay over existing `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test` and successfully ran `python -X utf8 -m tools.build_standalone_v043_kirito_probe` with `--v04 C:\SAOMD-Standalone-v0.4-Profile-Delta-r2`, `--v041 C:\SAOMD-v0.4.1-LateRoster-Delta`, `--v042 C:\SAOMD-v0.4.2-Return-Delta`, `--bundle C:\SAOMD-Bridge-Build`, `--output C:\SAOMD-v0.4.3-Kirito-Mapping-Delta`. Windows uapksigner v1.3.0 reported **1 APK processed, 0 errors**, zipalign and Android v1/v2/v3 signature verified. Built only split 01 ARM64, signed checksum `483b4da140f3b54894819916a3d67e1d35503e6f9dbc8908fa86ffa3c428d2c1`; unsigned staged checksum `4e38a863fa71fce6c01773d4c93eb1f9eb77bcbfaee2d8b343f995eaeb79cfde`. Same known signing cert SHA256 `1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`. Pins prior installed base `c61b4267f49bb1a0adad3db3b11a8c91ed2a4e3b0baa088158c89d290dbee38b` and v0.4.2 ARM64 `4be39ed2336e4d6781169eaa04d3f895bb382ba4b0218d9710af090217831cd0`. Original library `71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952`, Gadget `c87c53efc10a9b6f2f4259b7b962d403cac729d6ee6f6a83f679489f92671a3a`, new read-only agent `073666dd628b62979a4d13b3c639c7a526675e8a7bb77334bfc7074a92e1345a`; base unmodified; eight other splits inherited. No private credential, Scout, charged draws or native/backend writes enabled. **Device v0.4.3 not yet installed/verified.**

NEXT USER STEP DELIVERED: same `5595`, keep SAOMD closed, run:
```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
powershell -ExecutionPolicy Bypass -File .\tools\Upgrade-Standalone-v043-On5595.ps1 `
 -Bundle "C:\SAOMD-v0.4.3-Kirito-Mapping-Delta" `
 -V04Bundle "C:\SAOMD-Standalone-v0.4-Profile-Delta-r2" `
 -V042Bundle "C:\SAOMD-v0.4.2-Return-Delta" `
 -Adb "C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe" `
 -PreflightOnly
```
Require complete local signed and **ACTUALLY INSTALLED** v0.4 base+v0.4.2 ARM64 byte hash PASS before separately instructing update without preflight. Stop on any mismatch; DO NOT uninstall/Clear Storage/create new instance/change 5575 or 5585. After successful future installation, v0.4.3's read-only synchronous native getter should reveal actual live local ID+dummy generated level for master11001 (static source predicts offline ID71/level70, **not device-verified**) and confirm Town. Main backend owns master11001 level1 and rank1; old TwinSky234 manual 952 entries parked.

## v0.4.3 live Kirito master-ID source overlay ready (NOT installed) — 2026-09-28 late SGT

Following v0.4.2 successful same-5595 Town and 952 DummyDriver live vector capture (sample17, 3 consecutive valid complete vectors, 2896 factory returns), prepared small **one-ARM64 signed delta SOURCE overlay** `SAOMD-v0.4.3-Kirito-Live-ID-ARM64-Only-Overlay.zip` (19,203 bytes; SHA256 `203edbe658949c572764aebeee1b20d93e886f5dbd21233cc12a6a2bfc4a1cb3`). This stage checks the *actual live-device* static prediction: source file `docs/offline-roster-candidate.json` has master11001 Kirito at generated offline ID71 and offline level70 (NOT proven live yet). Main backend continues to own ONLY Kirito master11001 at SERVER character level1, rank1/EXP0/default party slot1/favourite; backend-owned inventory native_id is unrelated ID namespace.

v0.4.3 `client/standalone_boot_v043.js` uses the proven synchronous GameApi factory onLeave hook and checks complete DummyDriver vector across 3 consecutive returns; within ONE live onLeave callback, runs up to 1024 bounded master-ID getter calls `readMaster(character+0x18)` (known native getter offset 0xb2c9d0 from existing `client/native_player_state.js`), checks all generated masters/IDs unique, reads local ID `character+0x10` and for unique master11001 local **offline** level via native getter `readLevel(character+0x70)` (offset 0xb2d224), and emits `native-kirito-master-confirmed` with actual ID and generated level; or `native-kirito-mapping-incomplete` on ambiguity/error. Logs NEVER claim server ownership or import the 952 objects. No raw pointers, credentials, API calls, server write, native memory write, local save/party/level change or Scout. One-time scan after 3 stable complete returns, 120-second/320-sample caps. New one-split builder `tools/build_standalone_v043_kirito_probe.py` requires EXACT known v0.4 signed base, signed v0.4.1 lineage, **v0.4.2 signed ARM64 SHA `4be39ed2336e4d6781169eaa04d3f895bb382ba4b0218d9710af090217831cd0`** and pinned signer/cert/native/Gadget. `Upgrade-Standalone-v043-On5595.ps1` explicitly pins BOTH actually installed v0.4 base/v0.4.2 ARM64 hashes in `-PreflightOnly` and uses no case-colliding PowerShell variable names.

**Verification local:** 55 Python tests PASSED (v0.2–v0.4.3 mocked/signing), 5 Node native observer tests PASSED (including v0.4.3 live getter mock, duplicate-master and uninitialized fail-closed), Node source syntax, Python compile, six-member ZIP CRC and exact-byte roundtrip all PASSED. Real Windows signed APK build AND Android runtime native getter scan unverified; installed v0.4.2 on 5595 remains unchanged. Full GitHub handoff `docs/STANDALONE_V043_KIRITO_LIVE_ID_HANDOFF.md` commit `3a175b8c18bed8051adc8decb5e7a50df90713cd`.

NEXT USER ACTION: download ZIP from active conversation, extract six files over EXISTING `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test`; BUILD ONLY with:
```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
python -X utf8 -m tools.build_standalone_v043_kirito_probe `
 --v04 "C:\SAOMD-Standalone-v0.4-Profile-Delta-r2" `
 --v041 "C:\SAOMD-v0.4.1-LateRoster-Delta" `
 --v042 "C:\SAOMD-v0.4.2-Return-Delta" `
 --bundle "C:\SAOMD-Bridge-Build" `
 --output "C:\SAOMD-v0.4.3-Kirito-Mapping-Delta"
```
REQUIRE entire Windows build output before any install. Then `Upgrade-Standalone-v043-On5595.ps1 -PreflightOnly` with Bundle new v043, V04Bundle v04 r2, V042Bundle v042, pinned ADB; only if preflight PASS, separate guarded one-split inherited installation on SAME 5595 (v0.4 Java/other 8 splits/app data retained). On successful install, clean only logcat, enter Town normally, wait 130 sec, upload `SAOMD-v0.4.3-Kirito-Live-ID.log`. No fresh BlueStacks, 5575/5585 changes, uninstall, Clear Storage or Scout. **Native owned-only filtering/party is still unimplemented:** v043 is the ID verification gate; use result to create safe future v0.5 server-owned-only Town and party integration without raw deletion/dangling references.

## v0.4.2 native vector found LIVE; Town confirmed, 952 generated vs 1 server-owned — 2026-09-28 ~23:16–23:17 SGT

User confirms Town returns/loads **normally** after successful v0.4.2 ARM64-only in-place update on same BlueStacks `127.0.0.1:5595`. Uploaded `SAOMD-v0.4.2-Return-Test.log` (current-conversation file reference `turn399file0`, 24 lines) PROVES successful actual startup. Native script `v0.4.2` loaded + attached synchronous `onLeave` read-only probe; Java identity/profile remains version `v0.4`; old installation credential reused, enrollment confirmed existing, manifest/health HTTP200, authenticated `/v1/me` succeeded, **server-state-read-only-ok inventoryCount=1** (registered main account, Kirito11001), and backend UUID matched. First synchronous GameApi sample had state `vector-uninitialized` at 23:16:16.692. At sample **17**, 23:16:28.260, vector became `complete-vector characterCount=952`. After 3 consecutive valid same-count observations, 23:16:29.257 emitted `native-live-roster-observed source:DummyDriver-generated-offline-roster,count:952,localBalance:0,verifiedOriginalSave:false,backendInventoryApplied:false`. Probe stopped cleanly at sample19: `returns:2896, states:{vector-uninitialized:16,complete-vector:3},noNativeChanges:true`. THIS FIXES v0.4.1 stale-pointer issue conclusively: the native GameApi pointer/character list must be used synchronously in factory return, and roster is created ~12s after app startup. Do NOT call these 952 server-owned or original historical save. Town visual success confirms current UI stable but still uses offline generated 952.

Further existing source/static research: `client/native_player_state.js` already implements native read-only mapping on build555: at factory-return GameApi char vector `api+0xe0/e8`, for each char pointer local offline owned integer at `char+0x10`, character master via verified native `readMaster(char+0x18)` (function offset `0xb2c9d0`), level via `readLevel(char+0x70)` (function offset `0xb2d224`), native local diamonds at `api+0x620`. **STATIC ONLY** `docs/offline-roster-candidate.json` has exactly 952 objects and finds `master 11001` at offline `native_id=71, level=70` (1 occurrence). New main backend `saomd.inventory` assigns **master11001** to *different server-specific ID* `native_id=68996`, character level1, copies1, player rank1. NEVER assume offline 71 equals backend68996 or carry level70 into the new account; map **by master ID** then apply server's owned level only once native layout and UI reference changes are tested. Candidate mapping `11001: backendOwned68996 ↔ offlineGenerated71` is NOT YET live-device verified.

Implemented **pure no-native-write dry-run** `client/registered_owned_roster_policy.mjs` and `tests/registered_owned_roster_policy.test.mjs` and added Node tests in CI (latest commit `610f18481b303456e3149345aabac187063397ba`). The routine requires exact authenticated receipt UUID and public code, completed server `/v1/owned-profile` version1/build555, full local observed `client-character-identities-and-levels` version1/build555, unique local owned ID/master and unique server master/backend-owned ID, rank 1..255, all party/favourite masters backend owned; matches only by master ID; returns mapped owned subset, missing masters, unowned offline count and desired **server** levels, `nativeMutationAllowed:false,backendMergeAllowed:false,scoutEnabled:false` always. It is preliminary candidate policy, not yet consumed by APK and will NOT change Town or display. Tests include starter Kirito mapping and reject identity/ownership/duplicate cases. GitHub Actions run 36443307390 for commit 610f18481b303456e3149345aabac187063397ba has now COMPLETED SUCCESSFULLY (entire backend workflow, including eight new Node policy test cases). Do not treat static native IDs as verified until later bounded synchronous capture.

**NEXT Native tasks**: use validated synchronous factory callback + existing `native_player_state.js` native readMaster/readLevel API to confirm master 11001 live local generated ID and level (expected by static candidate: 71 / 70) and check whether game caches Town leader, party slots and equipment references separately from `GameApi+0xe0`. Then design server-authoritative visibility/party adapter with safe atomic replacement + last-valid snapshot; do not simply splice/purge 951 native objects (Town could retain pointers) or import them to main account. The backend `GET /v1/owned-profile` is ACTIVE (saomd-api version 15), new player owns only Kirito, initial rank1, favourite and first party Kirito. Existing v0.4 Java still reads older `/v1/player-state`. Keep 5595 installed v0.4.2 unchanged until next gated build. The old TwinSky234 manual 952 inventory and 51 prior draw records are explicitly PARKED and must remain untouched. No new emulator, uninstall, Clear Storage, Scout/paid draws.

## v0.4.2 corrected updater passed actual installed-5595 preflight (2026-09-28 SGT)

After extracting the `SAOMD-v0.4.2-Preflight-CaseCollision-Hotfix.zip` over the existing Bridge-Test helper, user reran `Upgrade-Standalone-v042-On5595.ps1` with `-Bundle "C:\SAOMD-v0.4.2-Return-Delta"`, `-V04Bundle "C:\SAOMD-Standalone-v0.4-Profile-Delta-r2"`, `-V041Bundle "C:\SAOMD-v0.4.1-LateRoster-Delta"`, pinned ADB, **-PreflightOnly**. Full user output: `v0.4 base + v0.4.1 ARM64 + new v0.4.2 ARM64 signatures and hashes: PASS.` connected 127.0.0.1:5595; pulled installed base (4,000,351 bytes) and installed v0.4.1 ARM64 (48,538,203 bytes); `Installed 5595 v0.4 base and v0.4.1 ARM64 byte hashes: PASS.`; `PASS: v0.4.2 one-split preflight; no APK pushed, no install session, no app data changed.` This confirms the previous failure was local PowerShell variable-name collision and the original hash guard remains active. Installed v0.4.1 is intact until next step.

**NEXT ACTION DELIVERED:** user reruns the EXACT same guarded updater command with `-PreflightOnly` OMITTED to attempt one ARM64 inherited install on existing 5595. Require Android package install `Success` before treating v0.4.2 as installed. If any error, STOP; do not uninstall, clear data, change emulator or install alternate APKs. Once successful, clear logcat ONLY, launch game normally, enter Town, remain for ~130 seconds, capture `SAOMD_AUTOSTART:V`, `SAOMD_IDENTITY:V`, `SAOMD_PROFILE:V` tagged events. Expect Java identity/profile still v0.4 and native observer v0.4.2. Inspect immediate synchronous-onLeave categorical/native return states and confirm it no longer retains inaccessible transient GameApi. No Scout/charged draws or native ownership write yet. Main registered backend player continues to own only starter master11001 Kirito; old manual 952-item account parked.

## v0.4.2 PowerShell pinned SHA collision hotfix prepared — 2026-09-28 ~23:06 SGT

USER preflight command stopped at `tools/Upgrade-Standalone-v042-On5595.ps1:84` with `Pinned v0.4/v0.4.1 lineage differs. No update attempted.`. It stopped BEFORE invoking ADB, any installation session, native modifications, or package install. Existing tested v0.4.1 on 5595 and authenticated starter Kirito remain in place. ROOT CAUSE CONFIRMED IN SCRIPT: Windows PowerShell identifiers ignore casing; the hardcoded digest string `$Arm04` is overwritten by FileInfo `$arm04=SplitByNumber ...`, and `$Arm041` is overwritten by FileInfo `$arm041=SplitByNumber ...`. Comparisons of Sha hex strings vs these FileInfo objects at lines 80–81 fail even though earlier CheckHash calls against the signed report had succeeded. This is an updater bug, not a device mismatch.

PATCH: `SAOMD-v0.4.2-Preflight-CaseCollision-Hotfix.zip`, **8,608 bytes** SHA256 `84916bf7bfaf55a24586f4b85ecbccf75210c52a238933f369689de4002eec92` (sandbox downloadable during conversation). Replaces ONLY `tools/Upgrade-Standalone-v042-On5595.ps1` and `tests/test_standalone_v042_return_probe.py` and adds `docs/V042_PREFLIGHT_POWERSHELL_CASE_HOTFIX.md`. Original pinned constants now named `$KnownArm04Sha`, `$KnownArm041Sha`, without modifying any hashes or preflight/protected device update commands. Added case-insensitive variable-collision regression test and updated earlier pin-name test. **21 local targeted Python tests passed**, node JS check and Python compile and ZIP CRC verified. Full documentation GitHub `docs/V042_PREFLIGHT_CASE_COLLISION_HANDOFF.md` commit `a220b0fc06403268efda7d36e2c5b809ea4ba011`. Actual Windows script re-execution NOT YET verified.

NEXT USER ACTION: extract patch OVER existing `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test`, choose Replace files. DO NOT rebuild or re-sign APKs; existing `C:\SAOMD-v0.4.2-Return-Delta` is still valid. RERUN EXACT `Upgrade-Standalone-v042-On5595.ps1` with `-Bundle "C:\SAOMD-v0.4.2-Return-Delta"`, `-V04Bundle "C:\SAOMD-Standalone-v0.4-Profile-Delta-r2"`, `-V041Bundle "C:\SAOMD-v0.4.1-LateRoster-Delta"`, pinned ADB, **-PreflightOnly**. Ask for full local+INSTALLED base/ARM64 hash verification PASS output BEFORE instructing update without preflight. Do not disable checks, uninstall/clear, new emulator or launch Scout.

## v0.4.2 synchronous-onLeave one-ARM64 Windows build verified — 2026-09-28 23:06 SGT

User built using source overlay `tools.build_standalone_v042_return_probe`, previous signed v0.4 baseline `C:\SAOMD-Standalone-v0.4-Profile-Delta-r2`, previous signed and installed v0.4.1 `C:\SAOMD-v0.4.1-LateRoster-Delta`, diagnostic bundle `C:\SAOMD-Bridge-Build`, output **`C:\SAOMD-v0.4.2-Return-Delta`**. Windows uapksigner v1.3.0 reported **one signed APK, zero errors**; v1/v2/v3 zipalign/signature verified. The actual newly signed ARM64 APK `signed\split-01-aligned-debugSigned-aligned-debugSigned.apk` SHA256 is **`4be39ed2336e4d6781169eaa04d3f895bb382ba4b0218d9710af090217831cd0`**. Known installed v0.4 base hash `c61b4267f49bb1a0adad3db3b11a8c91ed2a4e3b0baa088158c89d290dbee38b`; known previous v0.4.1 ARM64 hash `0de25ef973fbbbee2bc7cba4636e2729458ebe4707b148e3218887175d10d544`; signing certificate SHA256 stays `1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`. Game library/Gadget unchanged, new agent SHA256 `8348eef18b159668de3d007609b03575a31bb0f343821048e1e3c96f220730b0`. Java profile remains v0.4 and hosted owned-account inventory should still contain exactly starter Kirito, master11001. This is an observe-only synchronous-onLeave reference sampling patch; the native offline roster has not been overwritten.

**CURRENT STATUS:** Windows build ONLY successful; Android v0.4.2 install/device verification is still pending. User instructed to run `-PreflightOnly` with:

```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
powershell -ExecutionPolicy Bypass -File .\tools\Upgrade-Standalone-v042-On5595.ps1 `
 -Bundle "C:\SAOMD-v0.4.2-Return-Delta" `
 -V04Bundle "C:\SAOMD-Standalone-v0.4-Profile-Delta-r2" `
 -V041Bundle "C:\SAOMD-v0.4.1-LateRoster-Delta" `
 -Adb "C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe" `
 -PreflightOnly
```

Inspect entire output. If exact local signing/hashes and **actually installed 5595 v0.4 base + v0.4.1 ARM64** hashes pass, separately instruct the user to rerun without `-PreflightOnly` for one ARM64 inherit-existing update. No uninstall, no Clear Storage, no fresh emulator, and no Scout. Once update commit Success, clear logcat, launch normally, enter Town, wait up to 120 seconds, collect `SAOMD_AUTOSTART`, `SAOMD_IDENTITY`, `SAOMD_PROFILE`, and identify `native-return`/synchronous roster status. Failures are diagnostic; do not claim native owned-only roster exists until verified.

## v0.4.1 Android late-roster capture: transient API reference diagnosis — 2026-09-28 22:48–22:50 SGT

User confirmed **Town visually loads normally** on existing `127.0.0.1:5595` following in-place single-ARM64 v0.4.1 diagnostic update. Uploaded full 32-line `SAOMD-v0.4.1-LateRoster-Test.log` (conversation file reference `turn393file0`). It proves actual startup: Java loader v0.4, autonomous Frida script version **0.4.1**, Gadget loaded, health and manifest HTTP200, persisted installation credential reused, `enrollment-confirmed-existing`, `authenticated-me-ok`, **`server-state-read-only-ok inventoryCount=1`**, and backend UUID match. Native late-roster observer attached with configured 120 seconds / 12 max candidates. Hook at `libcocos2dcpp.so +0xdce210` counted **22,600 factory returns in 120 seconds**, but deduplicated all to **one** GameApi pointer. Its first delayed attempt at tick2 reported `native-roster-state-change state=api-unavailable`, and it stayed `api-unavailable` across 15/30/45/.../120 second samples. Final `native-roster-incomplete` included `noNativeChanges:true`. This does **NOT** prove local roster empty/deleted, because Town works and the v0.4.1 script captured a pointer transiently in onLeave, then only re-dereferenced it one second later; also, `readable(api,0x628)` was an overbroad contiguous-memory precondition before inspecting vector+0xe0.

**Fix being tested, not yet installed:** SOURCE-only `SAOMD-v0.4.2-Synchronous-Return-ARM64-Only-Overlay.zip` at conversation sandbox. SHA256 `65a695401ff0586608a28194f8f0963e8967b3f5f2cf3c7578e9e53264e4acf4`, ZIP size **17,425 bytes**, six members, CRC/byte roundtrip PASS. New `client/standalone_boot_v042.js` checks up to 320 factory return values **immediately within the native onLeave callback**, never retains any pointer for a timer; independently guards driver/header/vector/wallet fields; requires three matching complete-vector samples before reporting a generated DummyDriver list; caps to 120 seconds. Native read-only ONLY, logs categorical states/aggregate counts, no backend calls, credentials, writes or Scout. New `tools/build_standalone_v042_return_probe.py` signs **only one replacement ARM64 split**, pinned old v0.4 base SHA256 `c61b4267f49bb1a0adad3db3b11a8c91ed2a4e3b0baa088158c89d290dbee38b` and ACTUALLY INSTALLED v0.4.1 ARM64 signed SHA256 `0de25ef973fbbbee2bc7cba4636e2729458ebe4707b148e3218887175d10d544`, cert SHA256 `1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`, and original Game/Gadget payload checks. Guarded `tools/Upgrade-Standalone-v042-On5595.ps1` checks both installed v0.4 base+v0.4.1 ARM64 hashes in `-PreflightOnly` before one-split Android PackageInstaller inheriting 8 remaining splits. Real Windows signing AND emulator update **NOT yet tested**. Tests: **40 Python tests passed** covering previous build stages and 7 new v0.4.2 contract/source/mock signing tests; **2 Node behavior tests passed** (mock native pointers invalid as soon as onLeave returns, synchronous vector read succeeds), JS syntax, Python compile and ZIP CRC pass.

USER NEXT: extract source ZIP into existing `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test`, then BUILD ONLY:

```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
python -X utf8 -m tools.build_standalone_v042_return_probe `
  --v04 "C:\SAOMD-Standalone-v0.4-Profile-Delta-r2" `
  --v041 "C:\SAOMD-v0.4.1-LateRoster-Delta" `
  --bundle "C:\SAOMD-Bridge-Build" `
  --output "C:\SAOMD-v0.4.2-Return-Delta"
```

Stop after signed builder report; request full Windows output. THEN separate guarded no-write preflight:
```powershell
powershell -ExecutionPolicy Bypass -File .\tools\Upgrade-Standalone-v042-On5595.ps1 `
 -Bundle "C:\SAOMD-v0.4.2-Return-Delta" `
 -V04Bundle "C:\SAOMD-Standalone-v0.4-Profile-Delta-r2" `
 -V041Bundle "C:\SAOMD-v0.4.1-LateRoster-Delta" `
 -Adb "C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe" `
 -PreflightOnly
```
If preflight passes, separately instruct guarded install. Do NOT create another emulator, uninstall, clear storage, import DummyDriver roster or enable charged draws. Native owned-only Kirito Town and party are STILL NOT implemented; production new main account owns exactly master11001 and old manual account with 952 rows/51 historical test draws remains parked.

## v0.4.1 one-ARM64 inherited update preflight PASS on 5595 (2026-09-28 SGT)

User ran `tools/Upgrade-Standalone-v041-On5595.ps1 -PreflightOnly` from existing `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test` with `-Bundle "C:\SAOMD-v0.4.1-LateRoster-Delta"`, `-V04Bundle "C:\SAOMD-Standalone-v0.4-Profile-Delta-r2"`, and pinned ADB path. Console output: `v0.4 base + ARM64, v0.4.1 ARM64 hashes and certificates: PASS.`, connected 127.0.0.1:5595; pulled actual installed base (4,000,351 bytes) and ARM64 (48,534,108 bytes); `Installed 5595 v0.4 base + ARM64 byte hashes: PASS.`; `PASS: one-split trace update preflight; no APK pushed, no install session, no app data changed.` This validates actual installed baseline. No install has happened yet.

**NEXT USER STEP ALREADY DELIVERED:** rerun exact guarded updater without `-PreflightOnly` for single ARM64 inherit-existing update in-place on 5595. If Android rejects one-split partial install, STOP; do not uninstall/Clear Storage/new instance. After successful installer commit, clear tag log and launch the game normally, wait through Town for 120 seconds, capture `SAOMD_AUTOSTART`, `SAOMD_IDENTITY`, `SAOMD_PROFILE` into `SAOMD-v0.4.1-LateRoster-Test.log`. Desired Frida events: `native-roster-state-change`, `native-roster-progress`, `native-late-roster-observed`, or `native-roster-incomplete`; Java identity/profile may still label itself v0.4. Confirm Town visually. No Scout, no draw charge, no native save/inventory changes. Use findings to develop safe owned-only Kirito roster/Town/party patch next.

## v0.4.1 one-ARM64 Windows signing verified — 2026-09-28 22:44 SGT

User built SOURCE overlay with `python -X utf8 -m tools.build_standalone_v041_trace --v04 "C:\SAOMD-Standalone-v0.4-Profile-Delta-r2" --bundle "C:\SAOMD-Bridge-Build" --output "C:\SAOMD-v0.4.1-LateRoster-Delta"`. Windows signer v1.3.0 reported **1 APK successfully processed, zero errors**, ZIP alignment and v1/v2/v3 signatures verified. New signed ARM64 APK manifest SHA256 **`0de25ef973fbbbee2bc7cba4636e2729458ebe4707b148e3218887175d10d544`**; original v0.4 installed baseline manifest hashes base `c61b4267f49bb1a0adad3db3b11a8c91ed2a4e3b0baa088158c89d290dbee38b`, ARM64 `7ed7431b6e90df618ef4c1c12e5d420f7513332a0549a0a1fbd25fd40671d351`. Signing certificate matches `1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`; one split 01 changed, **eight other installed splits inherited**, base unmodified; diagnostic only, native game and Gadget original payload hashes retained, Scout disabled, no bearer embedded. New agent SHA256 `31a3d0b0e8d41793c245afd8b671251044f61607e75a7e7dea603437af1741cf`. Windows build success does not establish Android install nor runtime result.

**NEXT** run `Upgrade-Standalone-v041-On5595.ps1 -PreflightOnly`, using `-Bundle "C:\SAOMD-v0.4.1-LateRoster-Delta"`, `-V04Bundle "C:\SAOMD-Standalone-v0.4-Profile-Delta-r2"`, `-Adb "C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe"`. Must compare actually installed v0.4 base + ARM64 hashes to saved baseline before a single-split inherited update on same BlueStacks 127.0.0.1:5595. Stop if mismatch. No uninstall, Clear Storage or new instance. Ask user for full preflight output and do not install until reviewed.

## v0.4.1 ARM64-only bounded roster diagnostic packaged — pending Windows single-split build, 2026-09-28 SGT

Latest on-device v0.4 log from same 5595: `installation-credential-reused`, `enrollment-confirmed-existing`, `authenticated-me-ok`, `server-state-read-only-ok inventoryCount=1`, `installation-to-backend-uuid-verified; native-save-unchanged`. New main player owns starter master11001 Kirito in backend, rank1/EXP0, first party slot Kirito; native DummyDriver still displays old generated roster. User explicitly entered Town normally earlier.

Prepared **SOURCE-ONLY**, low-storage `SAOMD-v0.4.1-LateRoster-ARM64-Only-Overlay.zip` (17,339 bytes, SHA256 `086b30adbe0b0be456ad683398358053e96661a14ff87f7f46e05066b8136307`) with one-ARM64-split builder and guarded 5595 installer. Its Frida script observes up to 12 GameApi factory candidates for 120sec, logs bounded read-only statuses to diagnose v0.4's previous 30sec `no-complete-vector`; NEVER overwrites characters, calls draw routes, handles secrets, or imports DummyDriver roster. New builder copies only previously signed v0.4 ARM64 split (`C:\SAOMD-Standalone-v0.4-Profile-Delta-r2`) and changes its embedded script; v0.4 Java base and seven other app splits remain installed/inherited. Uses existing pinned signer. Local **40 Python tests passed**, JS syntax/Python compile, ZIP CRC pass; actual Windows build/one-split Android PackageInstaller **not yet verified**. Full steps `docs/STANDALONE_V041_LATE_ROSTER_HANDOFF.md` commit `df8ab9688ada9b07b0f8c33f5392c7ec459b4013`.

NEXT USER ACTION: extract overlay over `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test`, run BUILD ONLY:

```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
python -X utf8 -m tools.build_standalone_v041_trace `
  --v04 "C:\SAOMD-Standalone-v0.4-Profile-Delta-r2" `
  --bundle "C:\SAOMD-Bridge-Build" `
  --output "C:\SAOMD-v0.4.1-LateRoster-Delta"
```

Ask for full signed builder output before any installer. Then `Upgrade-Standalone-v041-On5595.ps1` with `-PreflightOnly` validates local and actually INSTALLED v0.4 base+ARM64 hashes and cert; do not install until preflight passes. If Android rejects ARM64-only inherited update, stop and preserve installed v0.4; NEVER uninstall, Clear Storage, move to another BlueStacks instance or replace nine APKs. After safe install, wait 120 seconds after launch/Town and capture `SAOMD_AUTOSTART`, `SAOMD_IDENTITY`, `SAOMD_PROFILE` tags. Use native-status evidence to implement owned-only server roster/party next, then Scout, gifting, quest EXP rank255 as per `docs/OWNED_PROFILE_RESTORATION_PLAN.md`. Old manual backend account untouched.

## Verified v0.4 retrieves exactly 1 starter from new backend (2026-09-28 22:20 SGT)

User ran `am force-stop` and cleared Logcat on existing BlueStacks 5595, relaunched the in-place v0.4 normally. Actual tags: `installation-credential-reused`, `enrollment-confirmed-existing`, `authenticated-me-ok`, **`server-state-read-only-ok inventoryCount=1`**, `installation-to-backend-uuid-verified; native-save-unchanged`. This confirms the already installed v0.4 recognizes ONLY its newly seeded master11001 Kirito on the server, with no APK rebuild. Earlier user separately confirmed v0.4 enters Town normally. Native game still runs its old all-character DummyDriver; the 1-item server GET does not yet drive Town/party, and early native observer failed complete-vector capture after 30 attempts. Keep Scout/charged draws off.

NEXT: acquire later-scene native character-vector lifecycle evidence with bounded/read-only instrumentation on the **same** 5595, preferably replacing ONLY the ARM64 autonomous script split (retaining v0.4 base and seven large original splits) under strict installed-v0.4 hash/cert preflight. Diagnose whether v0.4 failed due factory-first-only candidate, invalid driver/layout, null vector, or readiness after its 30s window. Then implement owned-only inventory/party UI from verified server /v1/owned-profile. Never bluntly erase 952 native character objects or import them to the new registered account; must preserve Kirito Town leader and avoid crashing references.

## User-owned-only game restoration: starter Kirito, rank 1, old backend parked (2026-09-28 SGT)

USER REQUIREMENTS: 5595 v0.4 entered Town normally. New automatically registered `SAO-0A3A7E7FB70EE041F5A9` is the main account. OLD `TwinSky234` manual backend stays separate/unchanged (952 character rows, 51 previous test draws, 200 diamonds); DO NOT migrate it. Replace original DummyDriver all-character offline roster in game's own inventory/Town/party with ONLY genuinely owned characters. Every fresh registered user starts with **master character ID 11001, 1-star [The Swordsman] Kirito**, character level1, party slot1 Kirito, favourite/showcase Kirito. Player rank starts1, EXP0 and must cap rank255 (player rank and character level distinct). Later stages: profile username/favourite/earned ranking titles, owned equipment loadouts/party customization; Scout returns actual persistent owned character usable for Town/party; gift box/items/quest drops; quest EXP/rank progression to255. Documented in `docs/OWNED_PROFILE_RESTORATION_PLAN.md` commit `28eb384bda67dd58b30ddc93221a1f2775ab34c2`.

BACKEND ACTUAL COMPLETION:
- Verified live catalogue master 11001: name Kirito, rarity1, sprite `1_kirito_11001`. Applied additive hosted migration **20260928140807** (`supabase/migrations/20260928140807_registered_starter_and_player_progress.sql`) successfully. Adds `saomd.player_progress` rank1..255 and rank_exp>=0; `saomd.player_profile` favourite composite FK to this player's inventory; `saomd.player_party_slots` max 3 positions and composite owned-character FK. Automatic server-side trigger initializes only registered accounts (non-null public player code) with starter, rank, favourite and slot1, backfills existing registered pilot idempotently. New tables remain RLS-enabled/private.
- Read-only hosted verification AFTER migration: new main account exactly **one** owned row (master11001, level1, copies1), rank1/EXP0, favourite11001, party slot1=11001, 0 diamonds, 0 draws. Legacy manual TwinSky234 remains 952 rows/51 draws/200 diamonds and has no new profile. Global backend `inventory.native_id` assigned Kirito 68996; it is NOT a DummyDriver local ID and must not be injected directly.
- Implemented strict pure registered-owned-profile response contract `supabase/functions/saomd-api/owned_profile_contract.mjs`, 7 new Node regression cases `tests/owned_profile_contract.test.mjs` and GitHub CI step. New authenticated read-only **GET /v1/owned-profile** returns one complete snapshot of ONLY the registered player's own inventory, rank, favourite, party slots, and native asset metadata; rejects missing/unowned leadership or mismatched/incomplete profile. **Important safety gate:** `POST /v1/player-state/merge-local` (old 952 DummyDriver importer) now returns 409 for registered accounts while remaining compatible with old legacy manual account. Aligned `backend/schema.sql` disposable CI to the previously hosted player_code field after CI initially failed due missing field. CI full workflow commit `05b17a544428fd7442432a0e44df394c1fdfb221` finished success including Deno API typecheck, Python backend regression, 7 owned-profile contract tests.
- Deployed `saomd-api` **production v15 ACTIVE** with exact updated GitHub source, unchanged `step_up.mjs`, `historical_rules.mjs`, `deno.json`, and existing custom bearer verification `verify_jwt=false` (same as prior deployed version14). Read-only SQL for route tested against new pilot: exactly one Kirito owned inventory row, matching favourite and active party, rank1, EXP0. No Scout/gacha charge or original game save mutation performed. Updated `docs/PLAYER_STATE.md` commit `f756525fbab9fffa69f3bcb767b3ebd686786670`.

CRITICAL STATUS: THIS COMPLETES BACKEND OWNERSHIP FOUNDATION **NOT** NATIVE OWNED-ONLY GAME INVENTORY. The installed v0.4 (on existing 5595) currently still reads /v1/me and /v1/player-state and observes DummyDriver default roster, and original character list/Town options have NOT been filtered yet. Native observer previously failed to obtain a complete vector in 30 early attempts despite Town working; must trace later-scene factory, offline roster construction, party and current leader references BEFORE any patch to reduce 952 to server-owned 11001, or it may crash. Future authenticated v0.5 must consume new GET /v1/owned-profile and fail closed if incomplete, then rehydrate exactly one owned character and stable party ID mapping. No new BlueStacks instance, uninstall, Clear Storage, or unnecessary full APK repack. First user check WITHOUT INSTALL: force-stop/relaunch current v0.4 normally, capture SAOMD_PROFILE expecting **server-state-read-only-ok inventoryCount=1** (vs earlier 0), and confirm Town works. If still 0, investigate Supabase v15/live account before native writes. Request runtime capture of ownership lifecycle only after stable.

## v0.4 authenticated profile device test — partial pass (2026-09-28 ~21:51 SGT)

User uploaded `SAOMD-v0.4-Profile-Test.log` from same 5595 process (PID 26203). Actual in-place v0.4 launch proven: v0.4 loader/Gadget script/native module observed, native profile probe installed, previous encrypted installation credential reused, existing registration confirmed, read-only health and manifest both HTTP 200. **New read-only authenticated identity/profile handshake succeeded**: `SAOMD_PROFILE v0.4 authenticated-me-ok`, `server-state-read-only-ok inventoryCount=0`, `installation-to-backend-uuid-verified; native-save-unchanged`. This shows the app securely reads the new player-code account and preserves the game's own state; it does NOT yet merge the old/manual backend account or map a verified native saved user ID.

Native factory observer also reported `native-offline-gameapi-observed`, but after 30 one-second bounded checks it concluded `native-runtime-not-ready reason=no-complete-vector observations=30`. This may reflect roster loading timing or layout: no complete local character vector was captured. Do NOT claim a verified 952 local save from this log, invent native user ID, or treat the buffer marker `beginning of crash` as a crash report. Ask user if they reached Town; separate Town confirmation is pending.

Important unresolved two backend accounts from latest read-only inventory query: new auto-registered account with public code `SAO-0A3A7E7FB70EE041F5A9` has 0 diamonds/0 inventory/0 draws; prior manual personal `TwinSky234` has 200 diamonds/952 inventory rows/51 recorded earlier test draws. Original build 555 DummyDriver can generate a 952 roster independently; never automatically claim it was a historical saved inventory. BEFORE Scout: user must select whether old 952 test data and prior draw history should be imported into new automatically registered account, or start new backend account fresh; preservation/reconciliation must be explicit and dry-run first. No data transfer, wallet writes, native state overwrite, paid draw or public content release done. A read-only later-scene-native snapshot is a future probe if needed, not proof already obtained.

Next action: user confirms Town. Discuss source-of-truth policy for new Player Code versus older manual Scout-test account, and design idempotent read-only diff/dry-run mapping. Do not ask them to create another BlueStacks instance, uninstall app, Clear Storage, paste private secret, or download multi-GB packs.

## v0.4 guarded preflight passed on 5595 (2026-09-28 SGT)

User ran the corrected v0.4 `Upgrade-Standalone-v04-On5595.ps1` with `-PreflightOnly`, using `C:\SAOMD-Standalone-v0.4-Profile-Delta-r2` and `C:\SAOMD-Standalone-v0.3-Delta`. Console confirmed `Local hashes and old/new signing certificate: PASS.`, online 127.0.0.1:5595, pulled installed base (4,000,351 bytes) and ARM64 (48,534,108 bytes), `5595 installed v0.3 base and ARM64 byte hashes: PASS.` and `PASS: Windows reports, signatures, and installed 5595 v0.3 APK hashes match.` It explicitly made no update session, pushed no APKs, and changed no data.

NEXT user command already delivered: rerun the EXACT guarded updater command and paths, **omit `-PreflightOnly`**. Do not use a different installer, new emulator, uninstall or Clear Storage. Require two-split install commit Success before calling v0.4 installed. After success, clear logcat, launch normally, confirm Town and capture `SAOMD_AUTOSTART`, `SAOMD_IDENTITY`, `SAOMD_PROFILE`, and native-read-only roster observation. `/v1/me` must match the existing public player code receipt and `/v1/player-state` should be the NEW account's empty server inventory and 0 diamonds; do not overwrite generated DummyDriver local roster or merge the previous manual 952-inventory account. Scout/draws remain disabled.

## v0.4 read-only two-APK Windows r2 build passed (2026-09-28 ~21:44 SGT)

After replacing `SaomdStandaloneProfile.smali` with the nested-catchall hotfix, user ran the v0.4 builder with output `C:\SAOMD-Standalone-v0.4-Profile-Delta-r2`. Apktool and signer completed **2 APKs / 0 errors**; report `standalone-v04-delta.json` confirms version 0.4.0, build 555, target 127.0.0.1:5595, inherit-existing with base+ARM64 changed and seven unchanged splits. Prior v0.3 APK hashes in report: base `1207a30ce8259ba52ac17ca82f70cea935693c63bf2555bd355e17457b5c67fd`, ARM64 `c54d9d13658110c70f2d9ee333e461cd76d1e6c2d0f9f4ef058ea32f09e4438f`. New signed v0.4 hashes: base `c61b4267f49bb1a0adad3db3b11a8c91ed2a4e3b0baa088158c89d290dbee38b`, ARM64 `7ed7431b6e90df618ef4c1c12e5d420f7513332a0549a0a1fbd25fd40671d351`. Signing certificate remains `1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`. No embedded credential, Scout/charged draws both false, device_verified=false. v0.3 stays installed until user intentionally runs updater.

**Next action sent:** close game but keep BlueStacks 5595 running and run ONLY the guarded updater in no-write mode:

```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
powershell -ExecutionPolicy Bypass -File .\tools\Upgrade-Standalone-v04-On5595.ps1 `
 -Bundle "C:\SAOMD-Standalone-v0.4-Profile-Delta-r2" `
 -V03Bundle "C:\SAOMD-Standalone-v0.3-Delta" `
 -Adb "C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe" `
 -PreflightOnly
```

Require exact Windows preflight SUCCESS and installed 5595 base/ARM64 hashes matching saved v0.3 files BEFORE any update. Do NOT uninstall/Clear Storage/new emulator. Once preflight passes, repeat updater without `-PreflightOnly`; then launch and capture `SAOMD_AUTOSTART`, `SAOMD_IDENTITY`, `SAOMD_PROFILE`. No local profile/account inventory merge or charged Scout activity until reconciled.

## v0.4 Apktool getJson overlapping-catchall hotfix prepared (2026-09-28)

User confirmed existing v0.3 account persistence with `enrollment-confirmed-existing`, public manifest/health HTTP 200 on 5595. Their first v0.4 two-APK build failed during Apktool 3.0.3 DEX write in `SaomdStandaloneProfile.getJson()`: nested stream catch-all overlapped outer HTTP catch-all with different handlers. This occurred **before** signing/installing; v0.3 on 5595 unchanged. Generated and tested replacement source ZIP `SAOMD-v0.4-Apktool-GetJson-Catchall-Hotfix.zip` (5,165 bytes; sha256 `cd3e10d7a36dbc82a5132cd7be23ac93fec85f3c1c54819d8e482d8198e9e19c`) containing fixed profile smali, focused regression tests and doc. One catch-all in getJson; response stream now closed via separate closeQuietly method; exact nested catch problem regression covered. Combined static/mock suite **30 passed**, real Apktool compilation awaits Windows rerun. Detailed steps documented `docs/STANDALONE_V04_PROFILE_HANDOFF.md` commit `0aa885faa5b4ffd1cbaee46ffa37081f7cccfbb9`.

**NEXT:** unzip hotfix over existing Bridge-Test folder, replacing only `android/smali/SaomdStandaloneProfile.smali`; no need to download/rebuild v0.3. Retry v0.4 builder with NEW `--output "C:\SAOMD-Standalone-v0.4-Profile-Delta-r2"` because earlier partial output path was created. Require full Windows build report before any updater. After successful build, use `Upgrade-Standalone-v04-On5595.ps1 -PreflightOnly` with Bundle r2, V03Bundle old verified v0.3 and pinned ADB; only then an in-place install if checks pass. Never uninstall or clear 5595; Scout/draws remain disabled.

## v0.4 read-only account handshake overlay ready — pending Windows build (2026-09-28 SGT)

User confirmed existing v0.3 `enrollment-confirmed-existing` on same BlueStacks 5595, and requested connection to original local game profile before Scout. Read-only database inspection found important separate-account state: auto-created public-code account currently has 0 backend diamonds/0 inventory/0 draws; previous manual personal backend `TwinSky234` has 200 diamonds/952 inventory rows/51 historical recorded draws. Do not silently choose an account, overwrite game-local state, merge records, assign offline DummyDriver's 952 generated objects as historical player ownership, or enable charged draws.

Prepared SOURCE overlay `SAOMD-v0.4-ReadOnly-Profile-On5595-Overlay.zip`, **19,219 bytes**, SHA-256 `d86bc1f0a55e323ba56ea41a2d2ef15f65e9220edbbd0db0f4d6c5f46bc5c386` (6 files: new build helper and guarded 5595 updater, authenticated profile smali, native read-only observer agent, tests, instructions). Exact details and Windows commands are in `docs/STANDALONE_V04_PROFILE_HANDOFF.md` commit `e423399d185e8bd357ea872d7c26aa05b4f661ac`.

Implementation: after the existing v0.3 Android identity worker verifies enrollment, call `SaomdStandaloneProfile.readOnlySync(context,secret)` on SAME background worker. It verifies `GET /v1/me` and `GET /v1/player-state` using the on-device private bearer, checks against the public stored account receipt, and logs only safe read-only status/inventory count. No server change is needed: existing `saomd-api` endpoints already authenticate using token SHA256. Autonomous v0.4 native JS observes build-555 GameApi factory `0xdce210`, confirms DummyDriver vtable `0x2203158` and reads bounded generated-runtime roster count/client diamonds. Important: this is a runtime **offline default** observation, not verified native local-save identity; no memory writes, API draw, server merge or wallet replacement.

For storage, v0.4 two-APK builder reuses original hash-verified diagnostic input but signs only base+ARM64 (about 50 MB), and verifies exact installed-v0.3 signed hashes, unchanged debug certificate; seven huge installed splits inherited via guarded PowerShell 5.1 `-PreflightOnly` then Android `pm install-create -r -t -p` on 5595. Keep BlueStacks 5575/5585/5595 existing app data. Offline suite: **27 passed** (mock APK sign/build), JS syntax/Python compile/Smali label check and ZIP integrity passed. Actual v0.4 Apktool smali compilation and on-device runtime are NOT yet verified.

NEXT USER COMMAND after unzipping new v0.4 overlay into existing `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test`:

```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
python -X utf8 -m tools.build_standalone_v04_delta `
 --bundle "C:\SAOMD-Bridge-Build" `
 --v03 "C:\SAOMD-Standalone-v0.3-Delta" `
 --output "C:\SAOMD-Standalone-v0.4-Profile-Delta"
```

Do not tell the user to install until the actual Windows build report passes and the guarded updater's `-PreflightOnly` compares the current 5595 base+ARM64 APK hashes to the exact v0.3 local signed baseline. Then capture all three tags `SAOMD_AUTOSTART`, `SAOMD_IDENTITY`, `SAOMD_PROFILE`, and verify Town. The next Scout phase requires reconciling account ownership and persistent native save identifiers first; user must choose how earlier personal-backend inventory/draw history relates to new auto-generated account.

## v0.3 automatic registration verified — 28 September 2026

On existing BlueStacks 5595, after user configured the private gated enrollment settings, the uploaded `SAOMD-v0.3-Registration-Test.log` confirms `installation-credential-reused`, `enrollment-request`, `manifest-http-200`, `health-http-200`, and `first-launch-enrollment-saved`. The browser-visible public player code was independently checked through a read-only Supabase query: `SAO-0A3A7E7FB70EE041F5A9`, created 2026-09-28 13:10:31.6221+00 with 0 starting diamonds. A separate read-only count verified **2 total players, exactly 1 new auto-registered player and 1 preexisting manual account**. No private bearer or registration-rate pepper was read or exposed. This confirms automatic first-launch signup now works on the same existing installation without a rebuild or Link Start tap.

Next requested test: ordinary force-stop, clear tagged log, launch same app without Clear Storage, capture `SAOMD_IDENTITY` and `SAOMD_AUTOSTART`; look for `installation-credential-reused`, `enrollment-confirmed-existing`, `manifest-http-200`, `health-http-200`, and absence of `installation-credential-created`/new registration. Re-query `count(*) filter (where player_code is not null)` remains **1**. Confirm Town navigation separately. Keep `SAOMD_NEW_PLAYER_CAP=1` for this pilot; existing credential retries bypass new-user creation. No authenticated player-state/native-local-save association or charged Scout drawing has been enabled. No content revision is published.

## v0.3 on-device persistence verified — 2026-09-28 21:02 SGT

Second process start on existing BlueStacks 127.0.0.1:5595 verified via user uploaded targeted log `SAOMD-v0.3-Second-Launch.log` (conversation citation `turn285file0`). It reported `java-loader-enter`, `script-init`, `native-library-observed`, `gadget-load-ok`, `identity-worker-start`, then crucially `installation-credential-reused` rather than generating another credential. Follow-up registration `enrollment-http-503` is currently expected because Supabase registration gate has not been enabled; `manifest-http-200` and `health-http-200` both succeeded. This proves app-process restart preserves the encrypted installation credential. It does not yet prove persistence over a future signed app update, first real public-code issuance, read-only authenticated user hydration, or native Scout. The `beginning of crash` text is a Logcat buffer heading in the selected tag-filtered output and does not itself demonstrate a game crash.

Next stage: gated ONE-player signup pilot. The `saomd-bootstrap` Edge Function already checks runtime `SAOMD_ENABLE_PLAYER_REGISTRATION=true` and requires `SAOMD_REGISTRATION_RATE_PEPPER` with at least 32 characters. Supabase connector does not expose a secret-write operation: have user add secrets privately under Supabase Dashboard > Edge Functions > Secrets (never paste pepper/token into chat). Set per-pilot `SAOMD_NEW_PLAYER_CAP=1`, `SAOMD_GLOBAL_REGISTRATIONS_PER_HOUR=2`, `SAOMD_CLIENT_REGISTRATIONS_PER_HOUR=2`, and optional `SAOMD_NEW_PLAYER_DIAMONDS=0` alongside gate flag and random pepper. Validate rate/identity before wider enrollment and leave the original manually provisioned player unchanged. Once enabled, force-stop/relaunch SAOMD on the SAME 5595 without clearing data; expect `installation-credential-reused`, first public-code account creation `enrollment-saved`/success; inspect server DB for exactly 1 `player_code` record and that manual existing account remains intact. Do not upload credentials or private debug logs. No APK rebuild needed solely to enable server gate.

## v0.3 startup diagnostic passed on 5595

The new application starts its modified Java loader, embedded script, native-library observer and background identity worker automatically. Device log confirms local installation credential creation and successful read-only health and pilot-manifest requests. Registration replied HTTP 503, consistent with the deliberately disabled enrollment gate. No public player code is expected yet. Next verify credential reuse after force-stop and ordinary relaunch, without clearing app data. Town navigation also awaits explicit confirmation.

## v0.3 two-split IN-PLACE Android upgrade SUCCESS on 5595 (2026-09-28 SGT)

User reran the corrected guarded `Upgrade-Standalone-v03-On5595.ps1` without `-PreflightOnly`. Console verified local hashes/cert and actual installed v0.2 base+ARM64 hashes PASS. Pushed **ONLY** new signed v0.3 base `4,000,351 bytes` and ARM64 `48,534,108 bytes` (changed total 52,534,459 bytes). Android PackageInstaller inheritance session `679219969` created and both streams succeeded (`base`, `split_config.arm64_v8a`). **Update commit: Success**; updater reported `SUCCESS: SAOMD v0.3 updated IN PLACE on 5595. Nine installed splits retained.` This means Android accepted two replacements while inheriting seven others. No uninstall, Clear Storage, new instance or charged draw. Do not rebuild/reinstall or suggest additional instance.

**Status distinction:** Installation has PASSED but v0.3 process launch, Town, async identity worker, manifest GET and persistent credential are **not yet device verified**. Registration is still server gated OFF: initial HTTP 503 may be expected, without public player code until pilot enrollment enabled.

Next user test: set `$adb = "C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe"`, `$serial="127.0.0.1:5595"`, run `& $adb -s $serial get-state` and `& $adb -s $serial logcat -c` before launch, click SAOMD icon normally, wait ~20-30 secs, enter Town, then capture `& $adb -s $serial logcat -d -v time -s 'SAOMD_AUTOSTART:V' 'SAOMD_IDENTITY:V' '*:S' | Set-Content -Encoding UTF8 "$env:USERPROFILE\Downloads\SAOMD-Standalone-v0.3-startup.log"`, upload and report Town state. Inspect JS init/Gadget/native observed, public /health 200, pilot /manifest 200, installation-credential-created, and enrollment 503; check for runtime errors with full filtered secondary log if needed. Once stable, cold-stop/force-stop/relaunch WITHOUT clearing data to check installation-credential-reused. Never ask for credential/token or share private log payload. Then enable controlled registration with strong rate-limit pepper and test server-created player code separately before native state linking.

## v0.3 preflight-only result PASS on BlueStacks 5595 (2026-09-28)

User ran the fixed `Upgrade-Standalone-v03-On5595.ps1` with `-PreflightOnly`. Console output confirmed: `Local hashes and old/new signing certificate: PASS.`, `5595 installed v0.2 base and ARM64 byte hashes: PASS.`, and `PASS: Windows reports, signatures, and installed 5595 v0.2 APK hashes match.` Script explicitly reported that no update session was created, no APK pushed, and no app data changed. The two current installed APKs were pulled and compared to locally saved v0.2 originals, so the intended partial-update baseline matches.

**NEXT ACTION ALREADY SENT TO USER:** rerun the same guarded updater with identical Bundle/V02Bundle/Adb arguments but **without** `-PreflightOnly`. It should perform `pm install-create -r -t -p com.bandainamcoent.saomdeu` and replace only the base and ARM64 splits, preserving seven others and app data. Ask user for full installation output. If PackageInstaller fails, stop and diagnose; never suggest uninstall or Clear Storage. Following success: clear logcat, launch v0.3 normally, verify Town and `SAOMD_AUTOSTART`/`SAOMD_IDENTITY` markers; registration remains disabled server-side (HTTP 503 expected), manifest GET 200 expected, and ensure credential reuse after an app-process restart. No charged draws or native Scout yet.

## v0.3 5595 installer PS5.1 preflight-count hotfix (2026-09-28)

User invoked `tools/Upgrade-Standalone-v03-On5595.ps1` but it stopped at line 35 with `Expected ONLY split-00 and split-01.`. This occurred during **local JSON metadata checks BEFORE ADB connection**, so the working installed v0.2 on `5595` was NOT modified and both signed v0.3 delta APKs are still usable; no rebuild needed. The problem is an unsafe `$report.files.PSObject.Properties.Count` count of a PowerShell 5.1 ConvertFrom-Json PSCustomObject. A new corrected updater materializes named properties as a pipeline/array; also validates both report maps, checks all six expected old/new/baseline hashes explicitly, and adds `-PreflightOnly`.

Deliverable: `SAOMD-v0.3-On5595-PowerShell51-Preflight-Hotfix.zip`, 5,734 bytes, SHA-256 `2ec76444f4b55058163ee2f75739f9734b1ca36f93cf9602262d9782e5c6145e`, containing only `tools/Upgrade-Standalone-v03-On5595.ps1` and `tests/test_v03_5595_psfix.py`; offline structural regression tests **5 passed** (not a native Windows runtime test). Unzip over existing Bridge-Test folder; no delta rebuild. GitHub instructions recorded in `docs/STANDALONE_V03_INPLACE_5595.md` commit `4ee14ab4701905439bf6de286fef7c683394eba5`.

**NEXT:** ask user to run original updater command **plus** `-PreflightOnly` for safe local+on-device baseline matching. It pulls/compares only installed v0.2 base/ARM64 and exits before any APK push/package update. If passes, omit switch to perform the previously planned partial two-split inherit-existing in-place upgrade. Stop on mismatch; NEVER uninstall/clear data/create new emulator.

## v0.3 low-storage TWO-APK Windows build PASSED (2026-09-28 ~20:46 SGT)

User ran `python -X utf8 -m tools.build_standalone_v03_delta --bundle "C:\SAOMD-Bridge-Build" --v02 "C:\SAOMD-Standalone-Boot-v0.2-r2" --output "C:\SAOMD-Standalone-v0.3-Delta"` successfully. Apktool 3.0.3 decoded and rebuilt original base smali, preserving raw manifest/resources. Signer processed exactly two APKs with **0 errors** in 1.39 s; both zipalign and v1/v2/v3 signature verification passed, with original v0.2-matching signing cert fingerprint `1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`.

Final v0.3 delta signed files:
- split-00-aligned-debugSigned-aligned-debugSigned.apk SHA256 `1207a30ce8259ba52ac17ca82f70cea935693c63bf2555bd355e17457b5c67fd`
- split-01-aligned-debugSigned-aligned-debugSigned.apk SHA256 `c54d9d13658110c70f2d9ee333e461cd76d1e6c2d0f9f4ef058ea32f09e4438f`

Builder's report `C:\SAOMD-Standalone-v0.3-Delta\standalone-v03-delta.json` states scope `signed-standalone-v03-partial-update-from-v02`, version 0.3.0/build 555, target serial `127.0.0.1:5595`, install mode `inherit-existing`, replaced split numbers 00 and 01, seven inherited splits, no uninstall/clear data and no Scout/draws. Previous v0.2 file fingerprints recorded in report: base `103e9d47076fc435c02a9796640ecf4766dc31a7f8ebe6b15f29f9b276c679e6`, ARM64 `2d929309fe5900e4063f662b9c99a632319e31ebb4c349d842dd952073df1423`. **Windows build passed; Android 5595 upgrade not yet executed or verified.**

Next user instruction: use guarded `tools/Upgrade-Standalone-v03-On5595.ps1` from the delta ZIP, *not* fresh-instance installer, and run:
```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
powershell -ExecutionPolicy Bypass -File .\tools\Upgrade-Standalone-v03-On5595.ps1 `
 -Bundle "C:\SAOMD-Standalone-v0.3-Delta" `
 -V02Bundle "C:\SAOMD-Standalone-Boot-v0.2-r2" `
 -Adb "C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe"
```
Preflight: local v0.2 and delta SHA256, exact certificate, serial ONLINE, installed nine splits, build555, pulls installed base and arm64 APK to compare hashes against original v0.2-r2. If mismatch, script stops BEFORE install. Otherwise pushes ONLY changed ~50MB, uses `pm install-create -r -t -p com.bandainamcoent.saomdeu -S <sum>` to inherit other seven installed splits and app data, writes base and split_config.arm64_v8a, commits. If install rejects, do NOT uninstall, clear data, or create fresh emulator; ask full error. The original baseline is retained on host `C:\SAOMD-Standalone-Boot-v0.2-r2`. Advise comfortable extra free space for Android session staging, perhaps several hundred MB. No v0.3 Android runtime success claimed yet.

## Storage constraint: all standalone upgrades on 5595, two-split v0.3 delta

User cannot create another empty BlueStacks instance due to storage. **Do not suggest another instance or use the fresh-instance-only v0.3 installer.** Update the verified existing v0.2 on `127.0.0.1:5595` in place, preserving app data, via Android PackageInstaller `MODE_INHERIT_EXISTING` (Android Pie `pm install-create -r -t -p com.bandainamcoent.saomdeu`) after strict baseline/signature preflight. Preserve original 5575 bridge and 5585 v0.1 as before.

Created and validated source patch `SAOMD-v0.3-On5595-Space-Saving-Delta-Patch.zip`, **12,251 bytes**, SHA-256 `bcd8ccff8535acfda385aa66d95017b3789147a8c87c4b21a10a96953d16d7ed`, with `tools/build_standalone_v03_delta.py`, `tools/Upgrade-Standalone-v03-On5595.ps1`, `tests/test_standalone_v03_delta.py`, and `docs/STANDALONE_V03_ON_5595.md`. Separate GitHub handoff `docs/STANDALONE_V03_INPLACE_5595.md` commit `51824db5c7ff66f2df6a27b2aed35634a2942257`.

The delta builder imports prior v0.3 source overlay/updated v0.2 builder and hashes original diagnostic source but only **builds and signs the base and ARM64 split**, avoiding new 2.7 GiB set. It checks v0.3 certificate against v0.2 pinned debug fingerprint `1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`; output contains exactly two signed APKs, a report, and deletes staging duplicates. The installer then checks installed 5595 base and ARM64 SHA256 against local v0.2-r2 by pulling only those two installed APKs, confirms nine split package paths/build 555, checks all involved certificates/hashes, and uses partial inherit-mode update to replace only two APKs. It never uninstalls or clears private data. If Android lacks storage or rejects the update, stop without attempting a full nine-split reinstall. The old 5595 v0.2 app is untouched until the user runs this separate updater.

Offline mock/source tests in combined v0.1/v0.2/v0.3 tree: **24 passed**; ZIP round-trip and Python compilation checked. The actual delta Windows build and Android in-place install remain **unverified**. **NEXT USER STEP: extract earlier v0.3 source overlay if needed, then delta ZIP into `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test`, run ONLY builder:**

```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
python -X utf8 -m tools.build_standalone_v03_delta `
  --bundle "C:\SAOMD-Bridge-Build" `
  --v02 "C:\SAOMD-Standalone-Boot-v0.2-r2" `
  --output "C:\SAOMD-Standalone-v0.3-Delta"
```

Ask for complete builder output before sending/running updater. Do not tell user to run the earlier `python -m tools.build_standalone_v03` full-set build or `Install-Standalone-v03.ps1` which forbids occupied 5595.

## v0.3 installable build overlay prepared — pending actual Windows APK assembly

A new **17,143-byte** ZIP `SAOMD-Standalone-v0.3-Autoboot-APK-Build-Overlay.zip` was packaged and ZIP-integrity verified in the originating conversation; SHA-256 `f173174c42d3349e66e6fecf74bca087aa9bac36d48c183f6821706351090013`. GitHub handoff instructions are in `docs/STANDALONE_V03_APK_BUILD.md` (commit `dc90168c4dd402cc240d523e49c1dd1306593452`). This new source-only overlay adds `tools/build_standalone_v03.py`, `tools/Install-Standalone-v03.ps1`, `client/standalone_boot_v03.js`, `android/smali/SaomdStandaloneIdentity.smali`, `android/smali/SaomdStandaloneIdentity$CodeToast.smali`, `tests/test_standalone_v03.py` and a local README. It relies on the user's **already corrected** v0.2 build helpers in `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test` and reuses original input `C:\SAOMD-Bridge-Build`; no new source APK download or modification of the v0.2 working copy is required.

The app-start injection (not the Link Start tap) starts 3 independent functions: read-only health GET, read-only pilot content-manifest GET, and a separate background installation-identity worker. The worker generates an app-private no-backup, AndroidKeyStore AES-GCM-encrypted random 256-bit secret and atomically saves it before an HTTPS POST to the gated registration endpoint; later launches reuse and verify the same account; first successful public code displays briefly via UI-thread Toast. Original native game local profile and game/Gadget native binaries are never rewritten. Backend registration remains gated OFF, so initial `v0.3 enrollment-http-503` is expected. This build does not enable paid draws or the in-game content download cache.

**Local tests:** `python -m pytest -q tests/test_standalone_boot.py tests/test_standalone_v02.py tests/test_standalone_v03.py` = **20 passed**; CLI help, Python compilation, JS syntax and ZIP CRC tests passed. The full 2.7-GiB multi-split APK assembly and **new Android smali syntax/VM verification** need the user's actual Windows run; do not imply an APK is built yet. Use:
```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
python -X utf8 -m tools.build_standalone_v03 `
  --bundle "C:\SAOMD-Bridge-Build" `
  --output "C:\SAOMD-Standalone-Boot-v0.3"
```
Ask user to extract v0.3 overlay into Bridge-Test, run and paste full PowerShell output. Keep BlueStacks 5575/5585/5595 intact. After signed build passes, provision a **new** separate empty Pie64 ADB device; v0.3 installer forbids the 3 known occupied ports and rejects existing SAOMD packages. Then capture both `SAOMD_AUTOSTART` and `SAOMD_IDENTITY` tags; separately verify Town, encrypted local ID creation and reuse across process restart, and manifest HTTP 200, before controlled signup is enabled on Supabase. No real draw test.

## v0.3 first-launch enrollment clarified (2026-09-28 Singapore)

User clarified that their intended SAOMD flow establishes an anonymous LOCAL game profile as the app first launches, BEFORE the title-screen "Link Start" tap; Link Start transitions/loads existing state rather than creating an identity. Updated the standalone design accordingly: start a separate backend installation-credential registration asynchronously during a verified Android application startup hook with a valid Context; do not wire first registration to Link Start. Preserve the game's own native-local save/ID and later associate it after tracing verified data.

Updated `android/java/org/cocos2dx/lib/SaomdStandaloneIdentity.java` at commit `f668c76b2eddb3798fa744f90fce5541ec4726bd` to expose guarded `onAppStart(context)` plus `retryPending(context)`; preserve 32-byte encrypted no-backup credential written before HTTP POST, verify existing public code on future app launches, fail closed on identity mismatch or public record without secret. New static regression checks in `tests/test_standalone_identity_source.py` (commit `a85c505da4cfedae0207f17192d3b0887b1d1b68`). Corrected `docs/STANDALONE_V03.md` and `docs/STANDALONE_IDENTITY_AND_CONTENT_UPDATES.md` to remove old Link Start trigger.

This is source-only: the onAppStart integration in an APK, controlled registration server settings, first anonymous account and native-save association are NOT yet verified. Keep fresh v0.2 baseline BlueStacks 5595 unchanged, and don't ask the user for a Link Start screenshot solely to enable signup. Existing revision-zero public manifest still works.

## v0.3 public content manifest confirmed from Windows

User ran Invoke-RestMethod against saomd-bootstrap/manifest?build=555&channel=pilot and received schema 1, revision 0, required false, min_client_build 555, max_client_build null, total_download_bytes 0 and files []. Public read-only pilot manifest is therefore live and returns the expected empty initial revision. No game download UI test or player registration has yet been performed.

## v0.3 hosted preparation — 2026-09-28

Supabase applied the additive schema migration as version 20260928115651, and deployed separate saomd-bootstrap Edge Function v1 (ACTIVE). A read-only database check showed the original one player was retained, with zero new registrations and zero published files. The new-registration feature stays off until client integration is tested. The content-manifest HTTP request still needs user-device confirmation. The source ZIP was regenerated and integrity-checked: SHA-256 f3ea4bfc30f2be8f1c68c619c5271c886ade81f33c7653aba03f57ff6aef7592. Six local contract tests passed, and the branch workflow includes these tests. The Android identity helper is source-only, not part of an installed APK. Next is identifying the original Link Start callback. Keep the existing test instances untouched.

## v0.3 source milestone A — identity and content-manifest implementation (2026-09-28 SGT)

User confirmed standalone v0.2 (fresh BlueStacks 127.0.0.1:5595) reached Town, in addition to validated Java/Gadget/script native-library and Supabase health-HTTP-200 startup markers. User requested first Link Start automatically assign a persistent visible player code, same identity across retained-app-data updates, reset after uninstall/Clear Storage; new compatible banner assets downloaded using an in-game content manifest rather than repackaged APKs.

Created on codex/personal-backend:
- `supabase/migrations/20260928115651_standalone_bootstrap_v03.sql` (additive player_code, registration quotas, content release/files tables, default-deny RLS).
- `supabase/functions/saomd-bootstrap/index.ts`, `contract.mjs`, `deno.json`: disabled-by-default idempotent anonymous registration using user-install-generated random 256-bit credential / existing token_sha256 uniqueness, public player code separate from bearer; hourly/global quotas with server pepper; immutable pilot/stable content-manifest metadata by client build and SHA256/size/public HTTPS asset URLs. No draw writes.
- `android/java/org/cocos2dx/lib/SaomdStandaloneIdentity.java`: app-private no-backup encrypted installation credential persisted *before* network call, retry and public-code handling. **SOURCE ONLY, NOT COMPILED OR WIRED TO LINK START**; exact native callback still untraced.
- `tests/bootstrap_contract.test.mjs` and `docs/STANDALONE_V03.md`.
- Companion conversation source archive `SAOMD-Standalone-v0.3-Identity-Content-Source.zip`, SHA256 `f3ea4bfc30f2be8f1c68c619c5271c886ade81f33c7653aba03f57ff6aef7592` (7 source/docs/test members). Local `node --test`: 6 passed; standalone TypeScript syntax parser: 0 diagnostics; ZIP integrity checked.
- GitHub doc commit `4be056066e7e5423d66ac8744773ba293fdd9208`.

Update (2026-09-28 19:56 SGT): the additive standalone_bootstrap_v03 migration **was applied** successfully as version 20260928115651; the separate saomd-bootstrap Edge Function **was deployed** ACTIVE v1 with verify_jwt=false (needed for public manifest and first-install self-registration). Registration remains disabled unless the server explicitly enables it and supplies a strong rate-limit pepper. Read-only DB validation: 1 existing player, 0 accounts with new player codes, 0 content releases, 0 content files. The original saomd-api Edge Function is unchanged. Public /manifest HTTP invocation and real Android enrollment remain unverified. `SAOMD_ENABLE_PLAYER_REGISTRATION` defaults disabled in source; do not claim signup works in the app yet. No Storage bucket/released content pilot added; manifest only becomes useful once an operator publishes compatible, hash-verified assets. The user should NOT reinstall or overwrite 5575, 5585 or 5595 for this source-only stage.

Next concrete work: verify native Link Start callback in build-555 title UI, then integrate identity method in copied APK without triggering at plain Activity boot or guessed coordinates; deploy migration/Edge function gated OFF first, then activate a disposable-player enrollment pilot with anti-abuse config. After read-only auth: trace original file manifest/download/progress route, seed one small Scout-image pilot, implement resumable checked staging/atomic activation. Wallet/draw writes still disabled until durable on-device idempotency journal and reconciliation.

## v0.2 Town confirmed; v0.3 Link Start identity + content-update decision (2026-09-28 SGT)

User confirmed the fresh v0.2 app on 127.0.0.1:5595 reaches Town normally and the tagged startup log includes Android Supabase public-health HTTP 200. User's requested next architecture: when first pressing the in-game Link Start button, automatically create and display a persistent per-install player code, reused on normal starts and app updates, but normally replaced following uninstall/Clear Storage; no manual PowerShell token workflow. In parallel, investigate an in-game versioned content manifest and download/progress path to deliver compatible new Scout images/data/assets without rebuilding all nine APK splits. Larger/incompatible Java/native/package changes remain signed APK updates. Newly committed design doc: docs/STANDALONE_IDENTITY_AND_CONTENT_UPDATES.md (commit 9e194162b553ee65135fe9962197a359a2ea2f72). No new registration/manifest endpoints deployed yet; existing API currently requires bearer for all routes except public health. First verify original Link Start callback and content download protocol before claiming that native features are wired.

## v0.2 successful installation on fresh BlueStacks 5595 (user report, 2026-09-28 Singapore)

The user ran `tools/Install-Standalone-v02.ps1` against the fresh Pie64 instance `127.0.0.1:5595` and reported the terminal output `Install commit: Success` and `Standalone v0.2 installed successfully in fresh test instance 127.0.0.1:5595.` This is full split-set install success, **not yet autonomous execution or health success**. The working v3.4.2 bridge on 5575 and prior v0.1 installation on 5585 should remain untouched.

Immediate next user test:
1. On serial `127.0.0.1:5595`, `adb get-state`, then `adb logcat -c` **before launching**.
2. Open the new SAOMD app normally using BlueStacks icon. Attempt Town, wait ~15–20 sec. Do not run `Connect-BridgeProbe.ps1` or manually attach Frida.
3. Capture tagged log as UTF-8 via `adb -s 127.0.0.1:5595 logcat -d -v time -s 'SAOMD_AUTOSTART:V' '*:S' | Set-Content -Encoding UTF8 "$env:USERPROFILE\Downloads\SAOMD-Standalone-v0.2-startup.log"`, upload.
4. Distinguish markers `java-loader-enter`, `gadget-load-ok`/`gadget-load-failed`, `script-init`, `native-library-observed`, `health-http-200` or probe failure. A `pm install-commit` success alone proves none of them.
5. If no tagged marker, capture full unfiltered logcat for diagnostics and confirm whether Town loaded. Avoid credential exposure. If Java shows loaded but JS marker missing, investigate Gadget config/name/path before proceeding.

## v0.2 first actual Windows full build successful (2026-09-28 ~19:20 Singapore)

User pasted complete PowerShell output of corrected v0.2 builder with binary-manifest hotfix. `Apktool 3.0.3` successfully decoded and rebuilt copied `split-00-aligned-debugSigned.apk`; Android binary manifest and resources were copied raw. Signed all nine APK splits with signer's v1/v2/v3 signature verification and zipalign verification, output under `C:\SAOMD-Standalone-Boot-v0.2-r2\signed\`. Signer summary: `Successfully processed 9 APKs and 0 errors in 72.89 seconds`. The JSON build report stated `scope=signed-standalone-v02-split-set`, `version=0.2.0`, `build=555`, `apk_count=9`, `autonomous_gadget_script=true`, `java_log_markers=true`, public health probe URL `https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-api/health`, and `credential_provisioning=false`, `authenticated_backend_enabled=false`, `scout_enabled=false`, `charged_draws_enabled=false`, `on_device_verified=false`, `fresh_profile_required=true`. Full source user paste citation in this conversation `turn193file0`, lines ~160-398. **This is the first complete actual Windows v0.2 APK-build success, not an Android installation or runtime verification.**

Next:
1. Create genuinely new empty BlueStacks Pie64 instance (not clone of SAOMD installed instances), enable ADB and identify actual new serial via `adb devices -l`; must NOT be `127.0.0.1:5575` or `127.0.0.1:5585`.
2. Use supplied `tools/Install-Standalone-v02.ps1` from v0.2 kit with `-Bundle "C:\SAOMD-Standalone-Boot-v0.2-r2"`, `-Serial <actual new serial>`, and pinned ADB at `C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe`. It verifies hashes, checks for existing package, pushes individually and installs all nine in one `pm` session. No need to rebuild.
3. `adb -s <new> logcat -c` before opening the app, launch normally (NO `Connect-BridgeProbe.ps1`), capture `adb -s <new> logcat -d -v time -s SAOMD_AUTOSTART:V '*:S'` to UTF-8 text. Record whether Town opens and Java/Gadget/script/native/health markers separately. Java marker alone not proof of JS execution or authenticated backend.
4. After verified on-device loader/health, continue migration of v3.4.2 backend authorization and durable retry journal. Do not promise Scouts on v0.2.

## v0.2 Windows Apktool --no-res binary-manifest hotfix (2026-09-28 Singapore)

User retried the v0.2 build after the successful CLI hotfix. Apktool 3.0.3 decoded the diagnostic base with `--no-res` and copied the ORIGINAL `AndroidManifest.xml` as binary Android XML (AXML); build failed inside `patch_base_smali` at `(decoded / 'AndroidManifest.xml').read_text(encoding='utf-8')` with `UnicodeDecodeError: invalid continuation byte 0xe8 at position 12`. This is a **builder bug**, not a BlueStacks problem; the build stopped before compiling/signing/installing.

Fix in `tools/build_standalone_v02.py`: read binary manifest using `.read_bytes()`, check the full `android.permission.INTERNET` string in both AXML-compatible UTF-8 and UTF-16LE representations, and only attempt textual detection for a plain XML manifest. No manifest rewrite or reserialization. `replace_base_dex` still splices **only** compiled `classes.dex` and byte-compares the output original binary manifest against the signed diagnostic input. Added two regression tests: binary UTF-8/UTF-16LE permission recognition/missing permission and a binary `0xe8` manifest accepted without text decode. Updated synthetic fixtures to realistic `<manifest>...</manifest>` roots.

**Local tests:** merged Stage1+v0.2 source `python -m pytest -q tests/test_standalone_v02.py tests/test_standalone_boot.py` -> **14 passed**; `py_compile` and `node --check client/standalone_boot_v02.js` passed. Verified tiny ZIP round-trip byte-for-byte and compiled the extracted replacement Python. Actual Windows Apktool assembly/signing has **not** yet passed.

**Conversation hotfix:** `SAOMD-Standalone-v0.2-Binary-Manifest-Hotfix.zip`, SHA-256 `0cc35ab45077c71f4f8d84fcf70c5612160b35a29a4fbce5232ddc9cce7858c6`, 8,832 bytes. Contains only `tools/build_standalone_v02.py` and `tests/test_standalone_v02.py`. Extract over the current `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test`, replace both files. Do **not** revert to the original v0.2 ZIP or overwrite the older CLI hotfix with stale code. Both the CLI mapping and binary manifest fix are in this latest source.

The failing build already created `C:\SAOMD-Standalone-Boot-v0.2` before decoding, so retry to a **new** destination (keep old files rather than deleting):
```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
python -X utf8 -m tools.build_standalone_v02 `
  --bundle "C:\SAOMD-Bridge-Build" `
  --output "C:\SAOMD-Standalone-Boot-v0.2-r2"
```
Expected artifacts after success: `C:\SAOMD-Standalone-Boot-v0.2-r2\standalone-v02-bundle.json` and 9 APKs under `signed`. No APK reinstall yet; fresh emulator instance required for eventual v0.2 test. Original working `5575` and installed v0.1 `5585` unaffected.

## v0.2 CLI hotfix — argument name mismatch (2026-09-28 Singapore)

The user ran the advertised `python -X utf8 -m tools.build_standalone_v02 --bundle ... --output ...` command and received an immediate launcher traceback at `main()`: `TypeError: build() got an unexpected keyword argument 'agent'`. Root cause: argparse defines `--agent` (attribute `args.agent`), while the build function expects parameter `agent_path`; `build(**vars(args))` was not signature-compatible. This error happens before the build function enters; do not delete source or installed v0.1 APKs.

Fix the v0.2 source entry point to explicitly call:
```python
report = build(bundle=args.bundle, output=args.output, agent_path=args.agent,
               apktool=args.apktool, signer=args.signer)
```
A CLI regression test now exercises `--bundle`, `--output`, `--agent`, `--apktool` and `--signer`. Local suite: **12 tests passed** (stage-1 and v0.2 combined), JS syntax checks passed, Python compilation passed and both ZIP roundtrips verified.

Conversation artifacts to give the user:
- Recommended tiny overlay `SAOMD-Standalone-v0.2-CLI-Fix.zip` (contains corrected `tools/build_standalone_v02.py` and regression test), SHA-256 `561f70d0e905dce6492e7dd8b5750865ca3527103abfc3c0f53c1e3f3f4ca85e`.
- Alternatively complete corrected source set `SAOMD-Standalone-v0.2-Android-Health-Build-Kit-Fixed.zip`, SHA-256 `8ed781cb5320218a361b5e228b16fbdaf966cce179690c29de67e060e84c6239`.
- The first kit `SAOMD-Standalone-v0.2-Android-Health-Build-Kit.zip` has the erroneous CLI entry point; do not direct a repeat extraction of that old copy.

User action: extract the tiny ZIP over `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test`, accepting overwrite of `tools/build_standalone_v02.py`. Rerun the exact build:
```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
python -X utf8 -m tools.build_standalone_v02 `
  --bundle "C:\SAOMD-Bridge-Build" `
  --output "C:\SAOMD-Standalone-Boot-v0.2"
```
This CLI failure did not itself create the v0.2 output directory. If one exists from a separate earlier attempt, choose a *new* output directory rather than deleting an existing signed build. It did **not** install an APK. Actual user-Windows compilation, signature verification, installation and startup markers remain pending.

## Standalone v0.2 source kit — Java/Gadget markers + public API health (2026-09-28 Singapore)

The user confirmed that the v0.1 nine-split game reaches Town on new BlueStacks `127.0.0.1:5585` without PC bridge. Read-only `/proc/7079/maps` was denied (`Permission denied`), as expected on an unrooted Android image; never suggest rooting to overcome this. The v0.1 script only logged via `console.log`, and thus autonomous JS execution is still unverified.

A reproducible **v0.2 source/build overlay** was created for the user's existing Windows `C:\SAOMD-Bridge-Build`, WITHOUT the original 2.71-GiB APKs:
- Conversation download: `SAOMD-Standalone-v0.2-Android-Health-Build-Kit.zip`
- SHA-256: `10055b26b1e72fa8fc96966df4eb390eb38e45748c0b8d23ffb04c5bb2ac7a4e`; 21,463 bytes; nine source/doc/test members.
- Main source files: `tools/build_standalone_boot.py` (stage-1 dependency), `tools/build_standalone_v02.py`, `tools/Install-Standalone-v02.ps1`, `client/standalone_boot_v02.js`, `docs/STANDALONE_V02.md`, plus stage-1 script and both test files. The sources are contained in the conversation ZIP, not yet separate repository files.
- Patches only the existing diagnostic DEX `SaomdBridgeProbe` and adds a Java health worker. It compiles the main DEX with pinned Apktool, splices the new `classes.dex` into a *copy* of the original signed diagnostic base, retaining original manifest/resources byte-for-byte, changes ARM64 Gadget to autonomous script mode using `make_autoboot_arm64`, and re-signs the full split set. Verifies input hashes and preservation of original native game binary/Gadget binary. Does not modify already-installed v0.1, old bridge journal, source APKs or database.
- Java marker `SAOMD_AUTOSTART`: `v0.2 java-loader-enter`, `gadget-load-ok`/`gadget-load-failed`. Autonomous Frida JS marker uses native Android `__android_log_write`, not only console: `script-init`, `native-library-observed`. Seeing Java load success alone does **not** establish JS init.
- Background Java worker makes exactly one read-only unauthenticated `GET` to existing public `https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-api/health` via `HttpsURLConnection`, no redirects, 5s timeouts, platform trust/hostname check. Logs `health-http-200` or failure, never response body/token.
- **Authenticated client, player-token provisioning, inventory sync, scheduled Scout/native hooking and charged draws remain DISABLED.** The public health check does not imply any of those operations work.
- Synthetic/test-only verification in container: Stage1+v0.2 **11 Python tests passed**, JS `node --check`, Python syntax compilation and ZIP member byte-for-byte verification passed. The actual 2.71-GiB signed APK set and pinned Apktool/signer are on user's PC, not in the model container; actual APK compile/sign/install/on-device markers NOT yet verified.
- Build command after extracting v0.2 overlay into `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test`:
```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
python -X utf8 -m tools.build_standalone_v02 `
  --bundle "C:\SAOMD-Bridge-Build" `
  --output "C:\SAOMD-Standalone-Boot-v0.2"
```
- The output should be `C:\SAOMD-Standalone-Boot-v0.2\signed\*.apk` plus `standalone-v02-bundle.json`. Install the full set via included `tools/Install-Standalone-v02.ps1` ONLY to a fresh Pie64 instance on its real ADB serial. Do not upgrade/overwrite `5575` or `5585` due potentially different signing certificate and valuable test saves.
- Clear new instance logcat before app icon launch; capture via `adb -s <NEW_SERIAL> logcat -d -v time -s SAOMD_AUTOSTART:V '*:S'`. Also ask whether Town appears. Then decide whether to fix Gadget/script or progress to authenticated Android backend/journal migration.
- Full Windows procedure and log marker interpretation are in `docs/STANDALONE_V02.md` INSIDE THE ZIP.

## Standalone Stage 1 first launch — Town reached; agent marker still unverified (2026-09-28 Singapore)

User supplied screenshot from new BlueStacks Pie 64-bit standalone-test instance (ADB `127.0.0.1:5585`) showing original build-555 Kirito successfully on the Town screen after normal Android icon launch, **without** using Connect-BridgeProbe.ps1. Thus nine-split installation and **game-to-Town independent launch** are visually confirmed.

Uploaded startup log `SAOMD-Standalone-v0.1-startup.log` is UTF-16LE (PowerShell redirection on Windows), not UTF-8. Decode UTF-16LE before grep/search. Log shows `ActivityManager START` for `com.bandainamcoent.saomdeu/org.cocos2dx.cpp.AppActivity` at 18:53:42.451, app PID 7079, and UI activity displayed. It contains **no `SAOMD_AUTOSTART` marker** nor `frida`/`libsaomd_gadget` strings. The Stage 1 agent uses JS `console.log('SAOMD_AUTOSTART ...')`; absence from Android logcat may be a console-routing limitation, so it does NOT prove that autonomous agent script executed or failed. Screenshot alone proves the original game launches, not the agent's init callback.

Also in captured startup log: `FATAL EXCEPTION: growthbeat-thread` at 18:53:43.314 (`com.growthbeat.GrowthbeatException: Failed create HttpURLConnection`, older analytics SDK). The screenshot proves Town is visible despite that captured background error; do not mistake this for a confirmed Frida crash, but retain as a compatibility issue to monitor.

Next targeted diagnosis (no reinstall needed):
- On the **5585** instance, with the game running, obtain package PID using `adb -s 127.0.0.1:5585 shell pidof com.bandainamcoent.saomdeu`.
- Attempt read-only `grep -E 'libsaomd_gadget|libcocos2dcpp' /proc/<PID>/maps` via ADB shell; if permission denied, note limitation, **do not root** or uninstall anything.
- Depending on results, improve future boot probe's explicit Android log marker via Java `android.util.Log` rather than relying on Gadget `console.log`, before claiming autonomous JS execution.
- Continue on-device authenticated backend and SQLite/replay architecture only after the loader proof, preserving disabled charged draws and v3.4.2 host bridge.

## Standalone Stage 1 signed split install — Android Package Manager success (2026-09-28 Singapore, user device report)

On the new BlueStacks Pie 64-bit test instance, ADB serial `127.0.0.1:5585`, the user built `C:\\SAOMD-Standalone-Boot-v0.1\\signed\\` and reported nine APK splits totaling about 2.71 GiB. `adb install-multiple` streaming failed when writing `split-06`; non-streaming failed at `split-08`. Individual `adb push` probes succeeded for `split-08` (524,868,845 bytes) and `split-06` (1,413,603,805 bytes), both exit code 0. Android had reported 101 GiB free.

Workaround succeeded: stage each APK separately under `/data/local/tmp/saomd-stage/`, verify sizes, create one `pm install-create -t -S <total bytes>` session, `pm install-write -S <bytes> <session> <name> <path>` all nine entries and `pm install-commit <session>`. User terminal showed `Success` for every split and final `Committing installation... Success`. This verifies **full nine-split package installation only**; no first-launch/embedded-agent execution, script event, native rendering, backend connection or charged draw has yet been proven. The existing working instance `127.0.0.1:5575` is separate.

Immediate test:
1. `adb -s 127.0.0.1:5585 shell pm path com.bandainamcoent.saomdeu` to confirm installed package paths.
2. Clear logcat on **new test instance only**, launch normally without Connect-BridgeProbe.ps1, attempt to reach Town, capture complete filtered logcat / `SAOMD_AUTOSTART` marker, AndroidRuntime, native crashes and screenshot.
3. If autonomous boot is confirmed, proceed with secure on-device backend-auth/network and durable journal migration. v0.1 remains read-only and draws remain disabled.

## Standalone APK migration — Stage 1 build kit prepared (2026-09-28 Singapore)

User requested a standalone Android APK with no PowerShell/Frida helper at runtime. The current repository tree does **not** contain the complete binary APK split set; the user's PC has the signed diagnostic set at `C:\\SAOMD-Bridge-Build`. Thus an actual signed game APK was **not produced in the model container**.

Created a separate conversation artifact:
- `SAOMD-Standalone-APK-Stage1-Build-Kit.zip`
- SHA-256: `ed96eb57ed7ec34a7fc82af6808101e32e147e3908628fd45a55edc062e042cf`.
- Contains `tools/build_standalone_boot.py`, `client/standalone_boot_agent.js`, `docs/STANDALONE_APK.md`, `tests/test_standalone_boot.py`, empty `tools/__init__.py`.
- This first stage converts the already-signed diagnostic split set to autonomous **read-only Gadget script interaction**, preserving the original native library and manifest, removing the diagnostic listen-mode token/config in the new ARM64 copy and re-signing a complete split set. It never alters source inputs, original install, journal or saved data.
- The boot script logs `SAOMD_AUTOSTART` and observes the ARM64 native library. It deliberately does **not** hook Scout, contact Supabase, provision the player token, persist a draw journal, or allow any charged draw.
- Local synthetic packaging test suite: five Python tests passed, JavaScript syntax check passed, ZIP roundtrip/integrity passed. The complete actual user APK set is absent here; Android extraction/script startup and signing/install remain **untested**.
- Frida Gadget officially supports autonomous `interaction.type='script'` with script path relative to the Gadget binary (frida.re/docs/gadget); on-device resolution of our Android `libsaomd_boot.js.so` file must still be verified.
- Build instructions after extracting the kit over v3.4.2 helper:
```powershell
cd "C:\\Users\\chio1\\Downloads\\SAOMD-BlueStacks-Bridge-Test"
python -m tools.build_standalone_boot `
  --bundle "C:\\SAOMD-Bridge-Build" `
  --output "C:\\SAOMD-Standalone-Boot-v0.1"
```
- Output is a complete separately signed **split APK set** in `C:\\SAOMD-Standalone-Boot-v0.1\\signed`; install together in an **empty** test profile, because app signature might change and should not replace existing test/live saves. Not a single universal APK and not an operational standalone Scout yet.

Critical next work for the requested full standalone version:
1. Get Stage 1 signed-build report and new-profile device log showing autonomous Gadget boot.
2. Move Python `LiveScoutBackend` init/draw/ack validation and HTTPS access into an Android-side service, with secure **user-entered** player token (never embed token in distributable APK).
3. Implement durable phone-local draw intent/request_key/response/prepared/ack journal with the same server idempotency and existing retry semantics. No charged draws until device verified.
4. Port/resolve Dream Stage + original banner image paths without host asset pushes; integrate and validate original native list/results, schedule and expiry, inventory merge, Step-Up/draw/duplicate behavior. Then package/sign full split install for ARM64 phones.
5. Solo ranking remains after Scout/backend stability.

This stage-1 kit is a **conversation download**, not yet committed as source files to this GitHub branch. Keep the old v3.4.2 code and journal intact.

## On-device schedule verification — 20057 first live window (2026-09-28 Singapore)

Capture supplied: `scout-live-db-schedule-20260928-041844.jsonl` (56 valid JSONL events), using the v3.4.2 bridge.

Confirmed in **two** separate Scout entries:
- `scout-live-connected` reported `helperVersion: 3.4.2`, `historicalPlayableCount: 1`, 952 synced/server character rows, and wallet balance 200.
- Backend-supplied live capability: source `20057`, backend ID `personal-standard-20057-normal-v1`, client ID `600025`, normal mode, 276-character personal fallback pool and recovered art `20057_scout_top_s.png`. This is **not** a claim of historical rate accuracy.
- `scout-live-rotation.visibleCount: 1`; native Scout list was delivered twice with `count: 2` (Dream Stage `555001` plus scheduled `600025`).
- `scout-preview-banner-file.available: true` and `scout-preview-banner-image-routed` logged for **both** 555001 and 600025, twice.
- No recorded `script-error`, artwork route failure, device detachment or draw transaction in this capture. `native-scout-result-test` at startup is a codec/adapter self-test, **not** a charged draw.
- Native data/image routing is **device-log confirmed**, but without an attached screenshot do not claim a human-verified on-screen image. New charged draw, journal replay and post-expiry disappearance also remain to be tested.

Read-only Supabase verification at `2026-09-28 08:42:37 UTC`:
- Row `historical_source_id=20057`, provenance `personal_standard_fallback`: `starts_at=2026-09-27 20:17:44+00` and `ends_at=2026-09-29 02:00:00+00`. In Singapore time: **28 Sep 04:17:44 to 29 Sep 10:00**, start-inclusive and end-exclusive.
- SQL evaluated the row as `currently_released=true`; across 539 historical/fallback rows, exactly **one** was in its release window, while **538** still had a missing timestamp.
- This agrees with the observed one historical capability plus permanent Dream Stage, and establishes the first positive database-driven on-device schedule/list/art-routing check. No date values were modified by the assistant.

Immediate continuation:
1. The user's scheduled 20057 is due to expire on **29 Sep 2026 at 10:00 Singapore time**. Reopen Scout after that time and confirm `historicalPlayableCount: 0`, `visibleCount: 0`, Dream Stage image routed and native list count 1. This is still an unverified future test.
2. Test one single draw on an active banner and preserve the journal; verify wallet, draw history, result and replay semantics. Avoid silently conflating startup self-test with a real transaction.
3. Begin standalone Android APK architecture work: identify which host Python responsibilities (authenticated API requests, capability/image routing, persistent journal, player/inventory sync, callback translation) need to move on-device. The current code tree contains build scripts but not the user's original complete local split-APK set. Keep the original install/save untouched, never bake personal backend tokens into a distributable APK, and do not declare arbitrary Android-phone support until a signed test build has passed actual device tests.

## Current continuation — v3.4.2 Supabase-authoritative Scout schedule (2026-09-28 Singapore)

This supersedes the v3.4.0/v3.4.1 **runtime scheduling** instructions. The v3.4.1 UTF-8 fix remains included.

Implemented:
- Supabase is now the runtime authority for historical/fallback Scout release windows using the existing `saomd.banners.starts_at` and `ends_at` columns.
- `historical_verified` and `personal_standard_fallback` rows require **both** timestamps and must satisfy database time `starts_at <= now() < ends_at`. Null/incomplete windows are hidden.
- `personal-client555` remains permanent with null dates, client ID 555001, the existing 896-character compatible pool and 25/275 prices, using the Dream Stage artwork.
- The Windows helper no longer reads `catalog/scout_release_schedule.json` for LiveScout eligibility and no longer uses the PC clock to decide releases.
- Live mode embeds recovered source/art identities only for matching. The private API returns only currently scheduled/backend-enabled capabilities plus their authoritative release window; the client injects only those capabilities into the native Scout list.
- Native `opened_at` / `closed_at` gates are kept wide for already-approved capabilities so Android clock drift cannot override the database decision. Reopening Scout refreshes the database snapshot.
- The server rechecks the database window before every **new** historical/fallback draw. Existing committed request keys retain idempotent replay behavior.
- `/v1/banners/:id/rates`, Step-Up quotes and draw transactions now enforce the same availability rule. Personal-provenance backend helpers remain allowed without release dates.
- The synthetic local Step-Up pilot is no longer automatically promoted by the host; live historical/Step-Up entries must come through the backend capability feed.
- The v3.4.2 package removes the local schedule JSON/module from runtime dependencies. The old JSON remains in the repository only as planning/history.
- Automatic Scout population preserves existing `starts_at` / `ends_at` values, so database release windows survive later pool/mode refreshes.

Validation/deployment:
- Implementation commit: `967d637bdd5188e2ce1f810866ac908c69dd9cae`.
- Follow-up test-only fix: `88221c7ab69a8aa228232838c10dec47eec1ffbd`.
- GitHub Actions run `36346291713` passed every gate: full Python suite, automatic historical/fallback generation, package build, client/native Node tests, asset decode, master database export, Edge Function typecheck and PostgreSQL integration.
- CI artifact: `SAOMD-Live-Scout-v3.4.2-Database-Schedule`, artifact ID `10940960819`, digest `sha256:ed0daf4e3a8aff483ef048c02e606edaf9f7df3d6a57d0c394fde4663b8c4c66`.
- Deployed private Supabase function `saomd-api` version **12** from the tested commit.
- Live database check after deployment: 539 historical/fallback rotation rows, 0 currently live, all 539 missing at least one window timestamp. No dates were invented or written. Therefore the intended current UI is Dream Stage only.
- Native on-device Dream Stage rendering/list delivery is still **not verified** after v3.4.2. Do not claim device verification until a fresh LiveScout capture succeeds.

Next:
1. Overlay `SAOMD-Live-Scout-v3.4.2-Database-Schedule` and rerun LiveScout with no `-ArtPage`; verify Dream Stage image/list delivery and save the JSONL.
2. Put chosen release dates directly in Supabase `saomd.banners.starts_at` / `ends_at`, then reopen Scout and verify one scheduled banner appears/disappears from database time alone.
3. After this bridge behavior is verified, move to the requested APK/backend integration so normal Android phones can use the personal backend without the PowerShell/Frida helper.
4. Ranking remains after Scout/backend stability.

Full database scheduling details: `docs/SCOUT_RELEASE_SCHEDULE.md`.

## Current continuation — v3.4.1 Windows UTF-8 startup fix (2026-09-28 Singapore)

Supersedes v3.4.0 download instructions; scheduled rotation and permanent Dream Stage behavior are unchanged.

Device report:
- Dream Stage JPEG pushed successfully (232,227 bytes).
- Startup failed before Scout list injection at `tools/scout_art_pages.py:_all_selected`, reading Japanese research JSON with Windows CP1252: `UnicodeDecodeError`, byte 0x81.
- This is a host Python decoding failure, not evidence of a new native Scout crash. Native Dream Stage display remains unverified.

Fix:
- Explicit UTF-8 reads for research/catalogue JSON, client JavaScript, roster JSON and Gadget token in packaged live-helper paths.
- PowerShell launches Python with `-X utf8` so locale defaults cannot reintroduce this startup failure.
- Helper version 3.4.1; CI overlay `SAOMD-Live-Scout-v3.4.1-Dream-Stage-UTF8`.
- 32 focused Python tests passed, including two regressions that simulate CP1252 defaults with Japanese UTF-8 data and verify exact artwork identity/path preservation.
- Immediate workaround for an already extracted v3.4.0: set `$env:PYTHONUTF8 = "1"` in the same PowerShell window and rerun the existing command.
- Preserve journal files; this fix does not alter pools, dates, prices, backend data, or installed APK/assets.

Next: overlay v3.4.1, rerun LiveScout and verify Dream Stage image and native list delivery.

## Current continuation — v3.4.0 scheduled rotation and permanent Dream Stage (2026-09-28 Singapore)

This section supersedes the earlier paging/crash-isolation prerequisite. The user
reports overload from processing too many banners and explicitly requested no
paging; proceed with a scheduled rotation instead of waiting for page-by-page tests.
The exact native termination cause remains unverified.

Implemented:
- `catalog/scout_release_schedule.json` has one entry for each of 539 recovered Scout IDs.
- Each entry requires `starts_at` and `ends_at`, ISO 8601 with explicit offset. Start is inclusive; end exclusive. These are personal rotation dates, separate from historical provenance and pool/mode contracts.
- All dates initially null: no dates invented. Missing dates, future or expired windows are hidden; initial list is Dream Stage only.
- Live paging removed. All currently scheduled, backend-enabled Scouts appear together; `-ArtPage` is ignored in live mode (artwork preview still supports pages).
- Unconfigured identities are omitted from injected client data. The host filters release windows before fetching Step-Up quotes. No scheduled identities means no historical capability request.
- Dream Stage Collaboration is always first, including when event banners are active. Client ID 555001 and backend `personal-client555` are preserved, with the existing 896-character pool and 25/275 prices. This is a presentation change, not an invented collaboration-only pool.
- User-supplied original JPEG is committed as `assets/dream_stage_default.jpg`. The PowerShell launcher pushes it to the selected emulator's `files/personal-scout/` directory; the verified Scout image hook maps 555001 to it.
- Helper version 3.4.0; package `downloads/SAOMD-Live-Scout-v3.4.0-Dream-Stage.zip`, built/uploaded by CI. No APK or large asset reinstall.
- Schedule refreshed on host initialization and before historical draws; new draws after expiry blocked. Reopen Scout for list refresh, restart helper after editing configured identities. PC clock controls helper-side scheduling; backend active flags/API are unchanged.
- Journal files are preserved. If a banner expires with a pending result, restore its window and retry the same count to finish that existing journal request; no journal deletion.

Validation:
- 30 focused Python tests passed: schedule boundaries/timezones, missing dates, complete schedule coverage, host capability/draw checks and existing Step-Up retry behavior.
- 24 client Node tests passed: no paging, expired draw blocking, permanent default list behavior, image hook and native/Step-Up regressions.
- Full GitHub CI run `36344015133` passed on implementation commit `609c07dee3706051dda1f329d4add6b27910c49b` (Python, client, master export, hosted API typecheck and PostgreSQL integration).
- Download artifact `SAOMD-Live-Scout-v3.4.0-Dream-Stage`, ID `10939693880`, from that run. Local package sources were verified byte-for-byte against the committed tree.
- Native on-device JPEG rendering and final list delivery still need a fresh capture. Do not claim these are device-verified.

Next:
1. Install the v3.4.0 overlay, preserve journal files, run LiveScout without ArtPage and verify Dream Stage-only UI and image.
2. Configure the user's chosen start/end windows in `catalog/scout_release_schedule.json`; do not populate historical dates by guessing.
3. Continue event-specific pool accuracy and special reveal `dummy i` restoration; ranking remains after Scout stability.

Full usage: `docs/SCOUT_RELEASE_SCHEDULE.md`.

## Current continuation — v3.3.1 live catalogue / Step-Up population / crash isolation (2026-09-28 Singapore)

This section supersedes all older "Immediate next steps" and live-catalogue assumptions below. Keep the older sections as historical evidence.

### Current user priority

1. Keep the original build-555 Scout UI and recovered `scout_top` artwork.
2. Only activate Scouts whose draft entry is explicitly `complete: true`, plus exact `historical_verified` contracts.
3. Make artwork-confirmed Step-Up Scouts actually use the Step-Up backend path.
4. Correct featured/rate-up character IDs against the recovered artwork before expanding further.
5. Stabilize the live Scout list without losing the ability to eventually show all enabled Scouts together.
6. Add per-banner release dates next. Banners without a configured release date must not enter the released historical rotation. If no scheduled/released historical Scout is available, show only the default/Personal Scout, using the user-supplied **SAOMD × IDOLM@STER Dream Stage Collaboration** image instead of an image-less default presentation.
7. Solo ranking remains after Scout restoration is stable.

### Completed draft activation / catalogue work

- `catalog/scout_artwork_master_list.csv` is the 539-Scout recovered artwork master.
- `catalog/scout_pool_overrides_1to4_draft.json` contains all 539 identities and uses `complete: true` as the activation gate.
- At the current checkpoint, 84 draft entries are marked complete. Because 20033 is already `historical_verified`, the automatic fallback generator produces 83 personal fallback contracts from those completed rows.
- The shared `base_pools.all_1_to_4` contains 276 characters: 22 x 2★, 32 x 3★ and 222 x 4★. Completed entries add featured/rate-up weights through `extra_pool`.
- `extra_pool` is additive. Example: for 164010 with base weight 1801, a 4x featured rate adds 5403 so the final weight is 7204.
- Invalid draft character ID `146088` was corrected to build-555 ID `146008`.
- 56 completed Scout pool entries were corrected from recovered artwork so their featured IDs match the characters shown on the banner. Important Tropical Dream corrections:
  - 20291: 24044 Alice, 64028 Yuuki, 84031 Asuna, 34008 Kirito, 14016 Eugeo.
  - 20294: 24044 Alice + 14016 Eugeo.
  - 20296: 64028 Yuuki + 84031 Asuna + 34008 Kirito.
- Other corrected families include Refreshing Wind rate-up variants, Harvest/abundance, God Flame, New Year, Deep Sea, Accelerating Reality, LOVE Cheers, Kunoichi, Enduring Love, Constellation, Wedding, Worker's Paradise, Yukata Night, Beaming Summer Gals and Jolly Roger.
- Do not treat every completed fallback as historically exact. The shared all-1-to-4 base still means event-specific "all ★4 from this series only" banners need dedicated restricted event pools later.

Relevant commits:
- `dc88f093589a3da3484b9ba967997802f9aeecaf` — add complete Scout artwork master list.
- `a81df4c8edb23878456a12c7dc3246b602514dfd` — add compact 1–4★ pool draft for all Scout IDs.
- `8998b6dcff93b4b9ca5b7d18166f5075a17c7323` — use completed Scout draft pools as activation gate.
- `e7c2a13b41e4bcbaf12c04943cc8880fc9ce07a4` — fix 146088 -> 146008.
- `281900a6a591c32f8e27e5dc4df2f903969ad5ce` — correct Scout featured character IDs from recovered artwork.

### Artwork-confirmed Step-Up classification

Current explicit Step-Up mode overrides include:
- 20281 — Raindrops Concerto.
- 20291 / 20294 / 20296 — Tropical Dream.
- 20311, 20371, 20401, 20421, 20431.
- 20551 — White Christmas — Footsteps in the Snow.
- 20561.
- 20591 — Starry Night Fairy Santa.
- 21001, 21041.
- 21181 — device-tested Promised Sword pilot.

Important provenance boundary:
- Only 21181 was device-tested as the generic Step-Up mechanics pilot.
- For other mode overrides, "Step-Up" can be artwork/manual classification without historically verified per-step rates/costs.
- Older reason strings for some overrides incorrectly mention the 21181 device-tested pilot. Do not repeat those reason strings as evidence that the other banners were device-tested.

Relevant commits:
- `c839bb7d666807d3b6e15205cf7a2f9beb9f0f73` — mark White Christmas 20551 as Step-Up.
- `fe48975574358bf580ea205c6a312693ca883d99` — mark additional artwork-confirmed Step-Up Scouts.

### Automatic backend population / draw-history safety

Hosted workflow:
- `.github/workflows/scout-auto-populate.yml`
- runs on completed-draft / mode-override changes, schedule, and manual dispatch.
- uses repository secret `SUPABASE_DB_URL`; never ask the user to paste it.

Draw-history safety:
- old automatic fallback banners referenced by `draws.banner_id` must not be deleted.
- obsolete/incomplete automatic rows are now deactivated with `active=false`.
- classification changes preserve the existing banner primary key where possible.

Relevant commits:
- `ec06f5fe03053d72d84fb17730961e3882a149c2` — deactivate incomplete Scouts without deleting draw history.
- latest automatic population run after Step-Up pool rebinding: GitHub Actions run `36336600868` — SUCCESS.

Current live database checkpoint:
- 86 active Scout identities across `historical_verified` + `personal_standard_fallback`.
- Those are the 83 generated completed fallbacks plus the 3 exact historical verified banners.
- Active automatic Step-Up rows now have zero step-weight IDs missing from their own `banner_pool`.

### Step-Up pool rebinding fix

Root cause found in the generic fallback generator:
- the generic Step-Up template copied the 21181 pilot's full embedded `step_rules.steps[*].weights` map.
- a different banner could therefore have a `banner_pool` that did not contain every ID referenced by its Step-Up weight map.
- the hosted Step-Up validator correctly rejects such a contract.

Fix:
- every generated Step-Up now rebinds each step's `weights` to that banner's completed pool.
- a copied pilot guarantee is retained only if every guarantee ID exists in that banner's own pool; otherwise that fallback guarantee is cleared rather than inventing a historical guarantee.
- this keeps the generic personal fallback usable without claiming historical per-step rate/guarantee accuracy.

Relevant commits:
- `1b57911da2df606fc4b843604508536b7320986a` — rebind Step-Up rules to each completed Scout pool.
- `85f08615931639fe712f85beecb869246651016d` — test per-banner Step-Up pool rebinding.

### Live catalogue filtering and the 2026-09-28 crash

Previous full-catalogue behavior:
- commit `19cb017fbfae44c7dcba03a0580ccc39fc6d2242` raised the native adapter ceiling from 16 to 1024.
- a previous helper could display the full ~539/540 recovered artwork catalogue at once.
- therefore the latest crash must NOT be documented as proven to be caused merely by "75 banners is too many".
- the older ~540 catalogue was mostly simple/view-only artwork entries; the newer enabled catalogue decorates entries with live prices and Step-Up state, so malformed/decorated live data remains a plausible crash source.

Enabled-only filtering:
- commit `89859988f91b7708da510e6010c17d3e3a065667` changed live mode so only backend-enabled historical/fallback capabilities are displayed rather than all ~539 artwork entries.

Device/helper log:
- `scout-live-20260928-010830.jsonl`.
- startup reached `scout-live-connected` with balance 2850, 952 synced/server inventory rows and `historicalPlayableCount: 75`.
- the process then detached with `reason: connection-terminated` before a successful native Scout-list delivery event was observed.
- the Frida cleanup path also previously raised `AttributeError: module 'frida' has no attribute 'Error'`; that cleanup bug is fixed in `a1ba634575d6ef18b64a75f7436ec2c3529b0af4`.
- The 75-capability count was captured before the Step-Up pool-rebinding repopulation. Do not assume the next device run will still report 75; current Supabase has 86 active identities.

Temporary diagnostic/safety paging:
- current helper filters enabled capabilities first, then exposes 12 enabled historical banners per page plus the Personal Scout.
- `-ArtPage 1`, `-ArtPage 2`, etc. select the enabled page in live mode.
- native adapter ceiling is temporarily restored to 16 as a diagnostic guard.
- this paging is NOT the desired final catalogue UX. The user is fine using it temporarily, but the intended end state is all enabled Scouts together if the actual bad live entry/configuration can be isolated.
- commits:
  - `0026269b76b2fb2a933b76668ff4e91457a9898b` — page enabled Scout banners.
  - `36b9129b67c232db7f16518c990636585c939716` — restore safe native Scout list ceiling.
  - `ef034fc160cd8377b02262d10560ad8760c51f3d` — page live Scout after enabled filtering.
  - `944b770ea072c8e7e4fe88b4835fdf6373ba85c0` — test safe paging of enabled live Scout banners.

Latest helper CI:
- GitHub Actions run: `36336634361` — SUCCESS.
- Artifact: `SAOMD-Live-Scout-v3.3.1-StepUp-Fixes`.
- Artifact ID: `10937258073`.
- The helper includes the cleanup fix, enabled-banner filtering, temporary safe paging and Step-Up pool-rebinding code path.

Current helper folder / emulator:
- helper: `C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test`
- ADB serial: `127.0.0.1:5575`
- preserve `scout-live-journal.sqlite`, `scout-live-journal.sqlite-wal`, and `scout-live-journal.sqlite-shm` if present.

Current diagnostic run command:
```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"

powershell -ExecutionPolicy Bypass -File .\tools\Connect-BridgeProbe.ps1 `
  -Serial "127.0.0.1:5575" `
  -Adb "C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe" `
  -TokenFile "C:\SAOMD-Bridge-Build\bridge\gadget-token.txt" `
  -Output "scout-live-$(Get-Date -Format 'yyyyMMdd-HHmmss').jsonl" `
  -Seconds 1800 `
  -LiveScout `
  -ArtPage 1
```

### Release-date/default-banner requirement — NOT YET IMPLEMENTED

User-approved next feature:
- add a per-banner release date/schedule.
- a historical/fallback banner with no configured release date must not be part of the released rotation.
- if no configured historical/fallback banner is currently released, show only the default/Personal Scout.
- replace the image-less default Scout presentation with the user's supplied **SAOMD × IDOLM@STER Dream Stage Collaboration** artwork.
- the uploaded image is conversation material only at this checkpoint; it has NOT yet been committed into the repository.
- keep scheduling separate from pool and mode data. Preferred new catalogue file: `catalog/scout_release_schedule.json`.
- exact historical release dates must be sourced/verified; do not invent dates merely to fill the schedule.
- schedule behavior should be implemented only after the current live-list crash path is stable enough to test reliably.

### Immediate next steps

1. Device-test the latest helper on `-ArtPage 1` and confirm whether Scout opens without terminating the app.
2. If page 1 works, test subsequent enabled pages to isolate any bad decorated banner/configuration.
3. Once the bad entry/configuration is identified, remove the temporary 12-banner limitation and retest all enabled Scouts together.
4. Keep correcting event-specific pools where the artwork says only the event series is eligible; do not leave the global 222-character 4★ base on those banners long-term.
5. Recover exact per-banner Step-Up rules where source evidence exists. Until then, generic Step-Up fallbacks remain `personal_standard_fallback`, not historical claims.
6. Implement `scout_release_schedule.json` and the Dream Stage default banner behavior described above.
7. After Scout restoration is stable, continue original-client solo ranking integration.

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
- `944b770ea072c8e7e4fe88b4835fdf6373ba85c0` — test safe paging of enabled live Scout banners
- `85f08615931639fe712f85beecb869246651016d` — test per-banner Step-Up pool rebinding
- `1b57911da2df606fc4b843604508536b7320986a` — rebind Step-Up rules to each completed Scout pool
- `ef034fc160cd8377b02262d10560ad8760c51f3d` — page live Scout after enabled-banner filtering
- `36b9129b67c232db7f16518c990636585c939716` — restore safe native Scout list ceiling
- `0026269b76b2fb2a933b76668ff4e91457a9898b` — page enabled Scout banners to avoid native list crash
- `a1ba634575d6ef18b64a75f7436ec2c3529b0af4` — handle Frida transport disconnect on capture cleanup
- `fe48975574358bf580ea205c6a312693ca883d99` — mark additional artwork-confirmed Step-Up Scouts
- `281900a6a591c32f8e27e5dc4df2f903969ad5ce` — correct Scout featured character IDs from recovered artwork
- `c839bb7d666807d3b6e15205cf7a2f9beb9f0f73` — mark White Christmas 20551 as Step-Up
- `ec06f5fe03053d72d84fb17730961e3882a149c2` — deactivate incomplete Scouts without deleting draw history
- `89859988f91b7708da510e6010c17d3e3a065667` — show only backend-enabled Scout banners in live catalogue
- `e7c2a13b41e4bcbaf12c04943cc8880fc9ce07a4` — fix invalid Scout character ID 146088 to 146008
- `8998b6dcff93b4b9ca5b7d18166f5075a17c7323` — use completed Scout draft pools as activation gate
- `19cb017fbfae44c7dcba03a0580ccc39fc6d2242` — allow full recovered Scout catalogue in native adapter (important evidence that raw count alone is not a proven crash cause)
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
- latest safe-paging/helper run `36336634361`: SUCCESS; helper artifact `SAOMD-Live-Scout-v3.3.1-StepUp-Fixes`, artifact ID `10937258073`.
- automatic Scout backend population run `36336600868`: SUCCESS after per-banner Step-Up pool rebinding.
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
- `saomd-api` is currently active at version 10. It serves historical-verified and `personal_standard_fallback` catalogue capabilities, normal quoted contracts, generic Step-Up quotes/draws, side draws, wallet/inventory state, and atomic duplicate-item rewards; existing private token authentication is preserved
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

Current live mode is capability-filtered: only backend-enabled `historical_verified` or activated `personal_standard_fallback` identities are shown. The full 539-art master remains available as research/source inventory and was previously displayable as a view-only catalogue.

Client behavior:
- base gallery entries are generated with price 0
- hosted capabilities decorate only exact source/art identities
- normal capabilities receive quoted 1x/11x options; Step-Up capabilities receive the current quoted step/cost plus allowed side options
- non-enabled historical identities are omitted from current live mode rather than presented as active draws
- host verifies capability pools against the full local runtime roster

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


## 2026-09-30 M8 installed; Scout still locked on Android

User installer output verifies signed M8 BASE 4eac352ff5922128a8ba80c9c1a4b5550903a894da5fb7615f0da7e54bf98987 and ARM64 50dbbdbe04e181727bcdcb255bc2650b75458116ae5b560d421e015ffa2cc618 on pinned 5595 with nine split names preserved. Installation is complete; DO NOT rerun the delivered -Apply.

Actual Town screenshot shows Scout footer still locked. Early boot capture SAOMD-M8-Early-Boot-20260930-184123.log shows K1 filter, authenticated-me-ok, server inventoryCount 1, owned-profile-verified, and exact K1 loop. No Scout installer/owned loader startup events appear. Their previous console-only logging is not reliable Android logcat evidence. A growthbeat-thread FATAL EXCEPTION header lacks its stack; causality is unproven. Native factory candidate arming is not proof that the Scout menu hooks installed.

Source now logs fixed startup stage events through __android_log_write with console fallback and forwards verifier bridge events. Combined mock tests verify a missing gateway produces Android diagnostic events while retaining K1. These are diagnostic source changes, not an Android lock fix. The installed APK and delivered ZIP are unchanged. Root cause, native Scout menu unlock, authenticated catalogue and gameplay remain UNVERIFIED. Paid draw gate remains false. No account/wallet/ownership writes occurred.


## M8 R1 startup-order correction candidate

Comparison against working helper Scout source 609c07dee3706051dda1f329d4add6b27910c49b confirms footer hook block is identical. Standalone M8 previously deferred ALL native menu hooks inside Java.perform; a delayed application-loader callback can miss initial Town footer creation. R1 attaches native Scout synchronously before that Java callback. Gateway readiness is tracked separately; transport authentication, original owned verifier/readback and disabled paid gate remain unchanged. This removes a demonstrated scheduling dependency, but actual cause on 5595 and successful unlock remain pending Android confirmation.

Deferred-callback tests prove native hooks arm before Java, only once, retain lifecycle disposal, and fail closed on native failure. Gateway absence keeps entry hooks while status.armed=false; no network or draw request occurs at arm time. Relevant loader/native/transport/controller tests pass. Signed correction ARM64 SHA bbf67447648352b7328a904b2983efc91727f6d1f1778699f6a9c02ae484bb2b, certificate unchanged. Only boot script payload differs; game ELF, Gadget/config and manifest preserved. M8 BASE remains 4eac352ff5922128a8ba80c9c1a4b5550903a894da5fb7615f0da7e54bf98987. R1 installer is a NEW one-attempt ARM64-only update pinned to currently installed M8 ARM64 50dbbdbe04e181727bcdcb255bc2650b75458116ae5b560d421e015ffa2cc618; never reuse original M8 installer. No install occurred here. Paid gate remains false.


## 2026-10-01 P4.3 battle-return crash proves backend ID is unsafe as native local ID

Device evidence now narrows the remaining dynamic-owned Party failure:
- corrected P4.3 original-boot construction successfully admits exactly two authenticated owners through the complete 954-row original DummyDriver path
- Kirito remains master 11001 / native local 1
- Alice master 524019 was still constructed with native local 68997 because P4.3 deliberately preserved the P4.2 legacy mapping
- Alice survives Town, Member Selection, Party slot 1, fresh-process restart, battle load and actual attack
- after battle completion / return transition, Android crashes on the GL thread with SIGSEGV fault 0x80
- the 09:38:12 tombstone again contains r13=0x10D85, decimal 68997
- the earlier 07:45:51 Alice Party crash had the same fault 0x80 and the same r13=0x10D85
- therefore original constructor/bookkeeping was necessary but not sufficient: backend-owned ID 68997 itself is not a safe UserCharacter native local-owned ID

Do NOT:
- retry the Alice battle on the legacy 68997 mapping
- open/test paid Scout during this migration
- delete Alice ownership, Scout journal, app data or emulator data
- raw-patch Party save bytes

P4.4 compact native ID rule is now implemented across boot, cached restore, Scout reconciliation, native delivery and Android ACK validation:
- Kirito native local ID = 1
- non-starter owners sorted by immutable backend acquisition ID receive compact native locals 2..N
- current Alice backend-owned ID 68997 therefore maps to native local ID 2
- later append-only acquisitions map to 3, 4, 5, ... without copying backend IDs into UserCharacter+0x10
- backend-owned IDs remain backend identity metadata only
- existing owners must retain the same compact mapping across a draw or the draw reconciliation fails closed

Exact compact-ID source head:
- e378f115c1b22bb47d7611b6766d25685056b53d
- R5 M7 isolated loader run 36803359479: PASS
- Scout-first registered ownership core run 36803359416: PASS
- Backend/converter run 36803359412: PASS

Built but NOT YET INSTALLABLE pending local Party migration:
- raw P4.4 ARM64 agent SHA256: b844f699477c37fe72717cd5857b51cd1f7952d96eecd647b26fc171aa9d38ea
- compact-ID gateway classes2.dex SHA256: f9d5798f9fa47a51ef18eed9cfa2116eb8bac5259bd02daec80067a44005a6c9

Required device migration before P4.4 installation:
1. under the CURRENT P4.3 build, change Party slot 1 from Alice back to original Kirito exactly once using the normal game UI
2. remain in Town and prove no native crash
3. fully close/relaunch and visually prove Kirito remains slot 1
4. only after those two proofs may P4.4 BASE+ARM64 be prepared/installed
5. first P4.4 proof must show Alice native local ID 2 before Party testing
6. then retest Alice Party -> restart -> battle load -> attack -> battle COMPLETE -> return Town, with capture continuing through the return transition
7. charged Scout remains globally OFF until the full battle-return sequence passes
