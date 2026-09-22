# Connecting the original SAOMD client

The repository snapshot contains `fb/`, data `.bin` files and an asset-pack AndroidManifest. There is no base APK, DEX, native client library, network implementation, or original request/response capture to inspect. Imported master data describes content; it does not reconstruct the retired server's protocol or re-enable compiled-out menus.

Required next input: the matching base APK (and other splits if relevant), or extracted/decompiled code for launch/login, endpoint selection, scout menu, draw requests, quest completion and ranking screens. Preserve the original app and your save data before modifying a copy.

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

All `/v1` routes require `Authorization: Bearer <player token>`. The only unauthenticated endpoints are health and the API documentation. OpenAPI is available at `/openapi.json`.

| Purpose | Route |
|---|---|
| Player and balance | `GET /v1/me` |
| Characters/equipment/quests | `GET /v1/catalog/characters`, `/equipment`, `/quests` |
| All imported collections | `GET /v1/catalog/sources`, `GET /v1/catalog/{source}/records` |
| Personal banners and explicit weights | `GET /v1/banners`, `GET /v1/banners/{id}/rates` |
| Draw 1 or 10 characters | `POST /v1/gacha/draw` |
| Inventory | `GET /v1/inventory` |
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
