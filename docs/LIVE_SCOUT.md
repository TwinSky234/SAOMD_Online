# Live Scout v1 — build 555

This opt-in bridge connects the patched Android client's Scout buttons to the hosted personal backend. The compatible banner `personal-client555` contains 896 equally weighted characters already present in the verified client roster. These are personal-server rates, not reconstructed official rates. A single costs 25 diamonds; eleven cost 275. No draw happens merely by launching the bridge.

## First test on BlueStacks

Extract `downloads/SAOMD-Live-Scout-v1.zip` over the existing `SAOMD-BlueStacks-Bridge-Test` helper folder. No APK reinstall is needed. Keep using the test instance, serial `127.0.0.1:5575`.

From that folder in PowerShell:

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\Connect-BridgeProbe.ps1 `
  -Serial "127.0.0.1:5575" `
  -Adb "C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe" `
  -TokenFile "C:\SAOMD-Bridge-Build\bridge\gadget-token.txt" `
  -Output "scout-live-$(Get-Date -Format 'yyyyMMdd-HHmmss').jsonl" `
  -Seconds 180 `
  -LiveScout
```

Follow the launch prompt. Enter the private backend player token at the hidden Python prompt. It is the bearer-token value in `SAOMD_Private_Access.txt`, without the word Bearer; it is separate from the Gadget token file. Do not commit or share either token. The backend token stays in host memory and is not sent into the client script.

Open Scout, wait for `scout-live-connected`, and note the backend balance. Test **one single Scout**. Expect the balance to fall by 25, a random result, and `scout-live-result-delivered` in the capture. Send the JSONL and a result screenshot for verification. Test eleven only after the single is verified. The wrapper stops the test app when the capture ends; finish the test within the capture window.

## Persistence and retry

Backend transactions save wallet, ownership/copies, draw history and the response together. The PC writes an idempotency key to `scout-live-journal.sqlite` before POST and saves the response and prepared result before delivering it to the client. Keep that journal and any SQLite companion files in the same helper folder. Do not delete it to resolve an interrupted draw.

After a network interruption, rerun the bridge with the same journal, account, device serial and Scout count. An unresolved request reuses its original key; a prepared result can be displayed again without a new charge. A different count while one is pending is blocked. A changed server balance while replaying a prepared result also blocks for reconciliation. A successfully acknowledged draw followed by another button press is a new charged draw. This is not a guarantee of exactly-once animation display.

## Current limits

The backend owns the new draw history and copies. The bridge maps results to the 952 existing offline character objects and preserves their IDs and levels; it does not import new character objects or overwrite skills/equipment. Characters absent from that client are excluded. Ranking remains unconnected.

Network calls currently wait on the client callback, so loading can pause during the request; each HTTP request has a 20-second timeout. All results use the previously tested animation-rarity profile (4), independently of the drawn character's actual master-data rarity. The art hook chooses an existing variant-4 image only at verified Scout callers, and substitutes seven existing story images for missing animation tiles. Every character's visual assets have not been device-tested.

Host tests cover request recovery, identity validation and wallet handling. Mock native tests cover delivery and narrow wallet hooks. The charged end-to-end path and error dialog still require the first BlueStacks test; passing those tests does not establish complete online-game restoration.

## v2 entry correction

The first live capture reached the character-shop event repeatedly, but never reached the scene transition or backend initialization. v2 gives the preview module sole ownership of the offline-check hook, including the live wallet predicate. It also observes the earlier character-shop restriction without overriding it. First test entry only: tap the Town Scout footer once, then send the capture. Do not draw until scene entry and wallet initialization are confirmed. The hook change is locally tested, not yet verified on BlueStacks.


## Inventory baseline sync

Live Scout initialization now sends the same complete read-only build-555 character
capture to the authenticated personal backend before enabling draw buttons. The
server performs a merge, not a replacement: local character masters absent from
the server are added with one ownership record, existing draw copy counts are
preserved, and a stored level can only increase to the captured local level.
Server-only rows are not deleted. The original Android save is never written by
this operation.

After the merge, the bridge fetches a fresh complete `/v1/player-state` snapshot
and refuses to enable live Scout unless every captured local master is present at
at least its captured level. Owned-ID translation still uses the existing
master-character reconciliation map, so server `native_id` values do not need to
equal the app's local owned IDs. Re-running initialization is idempotent.
