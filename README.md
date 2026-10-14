# SAOMD_Online

Project trail for bringing **Sword Art Online: Memory Defrag** back online while preserving as much of the original client behavior as possible.

## Current status

**Current milestone: P4.48.60**

The original Town **MULTI** button is now unlocked and opens the game's original multiplayer **Quest Board**. The original **Form Co-op Party** flow also reaches event selection and quest/difficulty selection.

The current blocker occurs after selecting a multiplayer quest: the client remains on **Now Connecting** before confirmed room creation. Current investigation is focused on the original Photon client/session lifecycle and how to bridge that path to the project's private multiplayer backend.

See [docs/CURRENT_STATUS.md](docs/CURRENT_STATUS.md) for the detailed milestone history, confirmed native callsites, and current blocker.

## Current multiplayer path

```text
Town
  -> MULTI
  -> original scene tag 20
  -> original multiplayer Quest Board
  -> Form Co-op Party
  -> event selection
  -> quest / difficulty selection
  -> Now Connecting
  -> [current Photon/session blocker]
```

## Project direction

- Prefer restoring or bridging the game's original flows instead of rebuilding UI from scratch.
- Keep Scout, quest/save state, wallet, ownership, and unrelated systems isolated from multiplayer experiments.
- Preserve exact build hashes and milestone notes so successful states can be reproduced.
