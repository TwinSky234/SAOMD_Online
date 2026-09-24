# Connecting the original SAOMD client

The base APK, ARMv7 split, language splits and density split are now present on GitHub. The ARM64 split was supplied separately and inspected locally. It contains a stripped AArch64 `libcocos2dcpp.so` (38,381,824 bytes), with surviving C++ type-name and string evidence for scout and ranking implementations. Image files were not supplied with the native split; all three complete asset packs have since been delivered through Drive and integrity-verified. See asset-pack-verification.json.

See [reproducible native evidence](native-arm64-evidence.json). Generate it with `python -m tools.inspect_native_apk split_config.arm64_v8a.apk --output evidence.json`. The APK SHA-256 is `3bca0af7d4ef762ca7059a4acabd41add75501cf466a3e7ce3c1d8a68ec633e8`.

The downloaded base APK contains `classes.dex`, package identifier string `com.bandainamcoent.saomdeu`, ARM64/ARMv7 native-library path strings and `setOfflineMode` references. These are DEX string observations, not a manifest/version compatibility check. Its Git blob SHA-1 is `7fd4c8ee0111c051e8ad6230c8b093f0e3364d2f`.

See [build 555 code trace](CLIENT_TRACE.md) for verified driver dispatch, draw fields, manifest matching, and the analytics offline-method correction.

## Verified static findings

| File offset in ARM64 library | Literal | Implication / limit |
|---|---|---|
| `0x1b8f198` | `lottery/active-list` | Candidate original scout-list route; method and body unverified |
| `0x1b8f23b` | `lottery/draw` | Candidate original draw route; response structure unverified |
| `0x1b8f1e0` | `master_lottery_id` | Field name present; ownership and type need code tracing |
| `0x1b8f2bb` | `event/{0}/high-score-ranking` | Candidate event ranking route template |
| `0x1b4c3ce` | `setOfflineMode` | Adjust analytics SDK method; not the game offline switch |
| `0x1c286f9` | `lottery_list` | Candidate serialized field near `function_lock` |

Surviving type strings identify `LotteryLayer`, `LotteryScene`, `DrawLotteryPopupLayer`, `CharacterLotteryAnimationWidget`, and `EventQuestRankingDetailWindow`. This supports investigating retained implementations; strings alone do not prove these paths execute in this build.

Referenced asset families include `ui/lottery/`, `ui/lottery_s/`, `images/lottery/`, `images/lottery_character/`, `images/lottery_equipment/`, `ss/others/character_lottery_s/`, and `ss/others/equipment_lottery_s/`. These are references, not recovered images or a complete required-file list. Do not request individual image uploads until runtime/code tracing narrows dependencies.

No APK has been patched, signed, installed or verified on-device. Preserve the original app and save data before modifying a copy. The next technical step is cross-reference/disassembly of route construction, response parsing and offline/menu checks, followed by a controlled client run against a local capture/compatibility adapter. Do not redirect payment or moderation endpoints to the personal backend.

## Integration work still needed

1. Identify the client version, entry points, offline/online feature checks, request URLs and serialization.
2. Record locally what it attempts to send at launch and when opening scout/ranking, if those paths execute. Avoid treating guessed routes as original routes.
3. Map login/bootstrap, user state, master-data versioning, scout listings and results, inventory, quest completion and ranking to verified request/response structures. Check status codes, field types, encryption/signatures and asset URL requirements.
4. Implement a versioned compatibility adapter around the custom service. The current API must not be wired directly to an unknown protocol.
5. Point a personal test build at your own HTTPS service and update the relevant feature/UI logic based on the actual code.
6. Verify launches, a saved scout, reconnect/restart, inventory, a quest run and best-score history on-device. Test duplicate/retried responses to prevent currency or inventory duplication.

## What is deliberately not claimed

- Unlocking the existing APK's gacha button.
- Recovering official scout odds, pools, step-up/pity rules or original duplicate conversion.
- Recreating the original ranking score formula, rewards, event schedule or server-side battle validation.
- Making missing sprites, audio, stages or other content appear: master data contains asset names/paths, not the corresponding content.
- Implementing all former online features (multiplayer, guilds, purchases, mail, daily missions, event progression).

## Custom API contract

All `/v1` routes require `Authorization: Bearer <player token>`. Health is public. The optional Python service additionally exposes API documentation and `/openapi.json`; those documentation routes are not part of the hosted Edge API.

| Purpose | Route |
|---|---|
| Player and balance | `GET /v1/me` |
| Characters/equipment/quests | `GET /v1/catalog/characters`, `/equipment`, `/quests` |
| All imported collections | `GET /v1/catalog/sources`, `GET /v1/catalog/{source}/records` |
| Personal banners and explicit weights | `GET /v1/banners`, `GET /v1/banners/{id}/rates` |
| Draw 1, 10 or 11 characters | `POST /v1/gacha/draw` |
| Inventory | `GET /v1/inventory` |
| Complete wallet/character snapshot | `GET /v1/player-state` |
| Saved draws/details | `GET /v1/gacha/history`, `GET /v1/gacha/history/{id}` |
| Currency audit | `GET /v1/wallet/ledger` |
| Solo events | `GET /v1/ranking/events` |
| Submit/view runs | `POST /v1/ranking/runs`, `GET /v1/ranking/runs`, `GET /v1/ranking/runs/{id}` |
| Own best run | `GET /v1/ranking/{event_id}/leaderboard` |
| Quest clear counts/best time | `GET /v1/progress` |

Ranking submission example:

```json
{"event_id":"personal-freeplay","request_key":"run-example-0001","score":12345,"duration_ms":62000,"quest_id":1001001}
```

A score is currently client-reported, appropriate only for the requested solo record-keeping. The leaderboard sorts score descending, then duration ascending, then first achieved time and ID. Different players cannot see each other's results. These are personal rules, not a verified restoration of an original event.
