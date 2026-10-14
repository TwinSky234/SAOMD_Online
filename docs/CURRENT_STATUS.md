# SAOMD Online — Current Project Status

**Current milestone:** P4.48.60  
**Repository:** `TwinSky234/SAOMD_Online`  
**Status updated:** 2026-10-14

## Multiplayer revival status

The original SAOMD multiplayer front-end is now reachable in-game.

Confirmed milestones:

- The Town **MULTI** button beside **SCOUT** was identified using the same native footer gating pattern already proven for Scout.
- MULTI's padlock was hidden and its original button was enabled without replacing the game's original tap callback.
- The original MULTI request uses **scene tag 20**.
- The original scene gate rejected tag 20 until the P4.48.55 test override allowed only that MULTI gate.
- After that override, the game successfully opened the original **Quest Board multiplayer screen** at **scene 27 / page 0**.
- The original Quest Board UI is intact, including:
  - Form Co-op Party
  - Find Party
  - Find Friends
  - Search Number
- **Form Co-op Party** successfully enters the original event-selection screen.
- Selecting an event successfully enters the original quest/difficulty-selection screen.
- Selecting a multiplayer quest then reaches **Now Connecting**, where the current blocker begins.

## Current blocker

The client reaches the multiplayer networking path but does not progress to room creation.

Observed runtime behavior:

1. The client reaches Photon `getLocalPlayer()`.
2. It then enters `ExitGames::LoadBalancing::Client::opSetPropertiesOfPlayer(...)`.
3. The observed player number is `-1`.
4. A later Photon-state trace reported:
   - client state: `0`
   - disconnected cause: `0`
   - observed service activity: `0`
   - observed outgoing-send activity: `0`
   - observed incoming-dispatch activity: `0`
5. No confirmed `opCreateRoom`, `opJoinRoom`, or `opJoinOrCreateRoom` follows before the client remains on **Now Connecting**.

This indicates the next problem is earlier than actual room creation: the Photon client/session lifecycle must be understood or restored before the original co-op room flow can continue.

## Current technical direction

The current investigation is tracing the Photon client lifecycle to determine whether the exact client object used by MULTI:

- was constructed correctly;
- ever entered `Client::connect()`;
- successfully returned from the connection path;
- was later replaced/reset;
- or is being used by SAOMD while still unconnected.

The longer-term goal remains to connect the original SAOMD multiplayer flow to the project's private server/backend while preserving as much of the original game UI and behavior as possible.

## Important implementation findings

### Scout-style MULTI footer gate

The working Scout footer pattern uses:

- component getter: `libcocos2dcpp + 0xfb0a40`
- Scout padlock getter return: `0x11746a4`
- Scout padlock setter return: `0x11746d4`
- Scout padlock virtual slot: `0x160`
- Scout button getter return: `0x11746fc`
- Scout button setter return: `0x117474c`
- Scout button virtual slot: `0x560`

The neighboring MULTI candidate uses the same structure:

- MULTI padlock getter return: `0x1174534`
- MULTI padlock setter return: `0x1174560`
- MULTI button getter return: `0x1174614`
- MULTI button setter return: `0x1174660`

This candidate was confirmed in-game because enabling it made the actual MULTI button tappable.

### MULTI scene gate

The original MULTI tap produces scene tag `20`.

Allowing only tag 20 through the existing scene gate at `0xe80e30` caused the original multiplayer Quest Board to open successfully.

## Milestone notes

- **P4.48.53** — Scout-style MULTI footer unlock candidate worked; button became tappable.
- **P4.48.54** — tap/scene trace identified original MULTI scene tag 20 and its denied scene gate.
- **P4.48.55** — tag-20 gate override worked; original multiplayer Quest Board opened.
- **P4.48.56** — Form Co-op Party trace; original event and quest-selection flow confirmed.
- **P4.48.57** — pre-room API trace; no confirmed room-create request before the stall.
- **P4.48.58** — Photon state trace; state 0 with no observed service/send/dispatch activity at the blocker.
- **P4.48.59** — Photon client-lifecycle tracing prepared to correlate constructor/connect history with the client used by MULTI.
- **P4.48.60** — current working milestone label. The exact P4.48.60 implementation delta still needs to be archived into this repository before it should be described as a reproducible build.

## Repository hygiene

Do not treat milestone labels alone as proof that a build is reproducible. For each future build, archive:

- source/patch scripts;
- exact source hashes;
- exact candidate hashes;
- review output;
- install/test notes;
- relevant runtime logs;
- and the final milestone summary.

The project should avoid replacing original multiplayer UI when the original native flow can be restored or bridged.
