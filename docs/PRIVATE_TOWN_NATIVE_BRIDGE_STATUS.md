# Local prototype reused for account-bound Town transport

17 October 2026, Singapore time. Branch `restore/p44869-original-multiplayer`.

## Source found and tested

The user identified:

`C:\Users\chio1\Downloads\SAOMD-P4.48.23-Private-Town-Prototype\SAOMD-P4.48.23-Private-Town-Prototype`

The actual server is `town_server.py`, SHA-256 `d09f962be31c30a35ea93fd5efeee494a395053019d848c05db36d31cc7497bf`. The supplied README accurately describes a standalone browser demonstration. It has no Photon protocol, SAOMD APK hooks, database connection, quests, combat events, or persistent account identity. It supports up to eight temporary players in a room, 30-second inactivity expiry, random room credentials and JSON long-poll updates.

A separate workspace copy passed all five supplied HTTP tests, including two clients observing movement and departure. The tests used a temporary loopback port and did not touch the running demo on port 8765. The user's original directory was only read.

## Implemented server-side adapter

`backend/private_town/prototype.py` preserves the supplied server source. `backend/private_town/bridge.py` adds a separate loopback-only JSON adapter on port 8766 by default. It serves no replacement game UI and is not automatically started.

Account joins use the existing `GET /v1/player-state` API through a fixed HTTPS backend URL and a caller-supplied account bearer in the Authorization header. The adapter checks the complete versioned snapshot, persistent account UUID, verified display name and selected character ownership/level. A client cannot supply another display name or join with an unowned character. This uses the existing account credential model; it does not create or migrate an account, merge an offline roster, debit a wallet, grant characters or write anything to the database.

The backend request is a bounded, timed GET with redirects and proxy discovery disabled. Credentials are neither embedded in source nor placed in query strings. Each successful join receives a new independent local room credential, while the persistent backend credential is not retained by the bridge. Peers see the local session ID, verified display name, selected character ID/level and prototype positions; they do not receive the persistent backend account UUID or either credential. Account authorization has a five-minute absolute lease, followed by required reauthentication. The same account cannot occupy two simultaneous sessions. This is separate from the prototype's 30-second inactivity timeout.

The adapter exposes these JSON routes:

| Route | Behavior |
|---|---|
| `POST /bridge/v1/join` | Account-authenticated join using `{room, characterId}` |
| `POST /bridge/v1/poll` | Poll state using the local room credential |
| `POST /bridge/v1/move` | Prototype movement using the local room credential |
| `POST /bridge/v1/heartbeat` | Maintain the local session |
| `POST /bridge/v1/leave` | Leave the local room |
| `GET /health` | Explicitly reports `photonCompatible:false`, native integration not implemented |

The demo's unauthenticated `/api/join` route is unavailable on this adapter. There are no quest, reward, Scout, wallet or inventory mutation endpoints. No browser UI was added.

For developer testing, the standalone module is `python -m backend.private_town.bridge`. It must remain a local development service. Its API is not yet implemented by the game client, and starting it does not connect SAOMD automatically.

## Validation

- Original supplied server: **5 HTTP tests passed**, including its two-client long-poll scenario.
- New account-bound bridge: **10 tests passed**, including actual loopback HTTP join/move/poll/leave with two synthetic accounts; peer credential/UUID exclusion; unowned character and forged-name rejection; expired authorization; duplicate account rejection; incomplete/ambiguous snapshots; authenticated GET construction; sanitized upstream authentication failures; and refusal of the old guest-join/reward routes.
- Previously prepared scoped native gate repair: **5 tests passed** again alongside the new bridge tests.

All bridge account-service responses were synthetic. No real account bearer was loaded and no live identity lookup was performed. Thus the adapter's account contract is implemented and tested against the inspected existing API shape, but live account authentication is **not** integration-validated.

## Native integration remains incomplete

This is a server-side foundation, not a working original-client multiplayer update. Two browser/HTTP clients communicating successfully do not establish that two SAOMD game clients can communicate.

The original native SDK expects Photon connection/authentication transitions, numeric actors, typed properties, room-create/join callbacks and game-specific events. The supplied demo expects unrelated JSON operations and uses a 1200×700 demo map. Neither its session IDs nor its coordinates can be injected into original game structures without verified identity, coordinate and event mappings. Co-op quest selection, party readiness, battle start, combat synchronization, disconnect/rejoin, results and rewards are absent.

The earlier one-instruction P4.48.69 connect-gate candidate only removes a proven early-return branch. Combining it with this JSON server does not make them protocol-compatible. The research split remains unsigned and uninstalled; its original host/auth configuration is still unsuitable for this bridge.

To complete the user's requested original in-game experience, the remaining client/server work is either a compatible Photon transport using the retained SDK, or a native API/callback adapter mapping verified original events onto a private transport. Neither has been implemented or validated here. No Photon callbacks, player numbers or SDK states were fabricated to make a screen appear connected.

P4.48.69, the existing local prototype, all live account state and the deployed database API remain unchanged. The new code and evidence are isolated on the restoration branch and have not been pushed or deployed.
