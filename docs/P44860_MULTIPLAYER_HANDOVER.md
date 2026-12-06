# P4.48.60 Multiplayer Handover

Updated: 2026-10-14 SGT  
Branch: `codex/personal-backend`

## Scope

This document records the verified device/runtime progress reached after the repository's last reproducible client checkpoint.

Important distinction:

- the current user/device milestone label is **P4.48.60**;
- the branch tip before this documentation update is **P4.39** (`23fcada6058ba0c80b95281eda1e36645a0e4eaf`);
- the P4.48.53–P4.48.60 hook/build artifacts were tested outside this branch and are **not yet reproducible from repository source**;
- this handover records verified observations and the next backend/client integration target only.

Do not treat this document alone as proof that the later APKs can be rebuilt from this branch.

## Verified multiplayer path

The original SAOMD multiplayer front-end is now reachable in the restored build555 client.

Verified path:

```text
Town
  -> MULTI
  -> original scene request tag 20
  -> original Quest Board multiplayer scene (scene 27 / page 0)
  -> Form Co-op Party
  -> Select an event
  -> quest / difficulty selection
  -> Now Connecting
  -> current Photon/session blocker
```

Original Quest Board controls visible on device:

- Form Co-op Party
- Find Party
- Find Friends
- Search Number

The game is therefore no longer blocked at the Town MULTI UI or the Quest Board front-end.

## Native MULTI unlock evidence

The existing Scout footer hook pattern was used as the structural reference.

Shared footer component getter:

- `libcocos2dcpp + 0xfb0a40`

Proven Scout pair:

- Scout padlock getter return: `0x11746a4`
- Scout padlock setter return: `0x11746d4`
- Scout padlock virtual setter slot: `0x160`
- Scout button getter return: `0x11746fc`
- Scout button setter return: `0x117474c`
- Scout button virtual setter slot: `0x560`

Neighboring MULTI pair confirmed on device:

- MULTI padlock getter return: `0x1174534`
- MULTI padlock setter return: `0x1174560`
- MULTI button getter return: `0x1174614`
- MULTI button setter return: `0x1174660`

For the MULTI pair:

- padlock was forced hidden using the existing `0x160` setter pattern;
- button enabled state was forced true using the existing `0x560` setter pattern;
- the original MULTI click callback was preserved;
- Scout's captured button pointer was kept separate so MULTI could not overwrite Scout state.

Result: the actual original Town MULTI button became tappable.

## Original MULTI scene gate

A read-only tap/scene trace proved:

- original MULTI touch callback fires;
- the original scene request tag is `20`;
- original gate function at `0xe80e30` returns denied for tag 20;
- no transition occurs while that result remains denied.

A scoped test then forced only the MULTI tag-20 gate result to allowed during the MULTI touch window.

Result:

- original transition succeeded;
- destination: **scene 27, page 0**;
- the original multiplayer Quest Board opened.

Scout tag 23 and unrelated scene tags were not intentionally overridden by this MULTI gate test.

## Form Co-op Party flow

From the original Quest Board:

1. tapping **Form Co-op Party** opens the original event-selection page;
2. selecting an event opens the original quest/difficulty page;
3. selecting a multiplayer quest enters **Now Connecting**.

No custom replacement UI was required for these screens.

This confirms that the original co-op front-end and quest-selection routing are still present in build555.

## Current blocker: Photon pre-room/session lifecycle

Runtime tracing around **Now Connecting** reached the original Photon SDK path.

Observed sequence includes:

- `ExitGames::LoadBalancing::Client::getLocalPlayer()`;
- then `ExitGames::LoadBalancing::Client::opSetPropertiesOfPlayer(...)`.

Observed player number at the stalled call:

- `-1`

The later Photon state trace reported, at/around this blocker:

- client state: `0`
- disconnected cause: `0`
- observed service activity: `0`
- observed `sendOutgoingCommands` activity: `0`
- observed `dispatchIncomingCommands` activity: `0`

No confirmed subsequent call to:

- `opCreateRoom`
- `opJoinRoom`
- `opJoinOrCreateRoom`

was observed before the client remained on **Now Connecting**.

The previous hypothesis that `quest/multi/start` or another HTTP GameApi request was the immediate blocker was not proven: the dedicated pre-room URL/GameApi trace did not observe such a request before the stall.

## P4.48.58 backtrace focus

The stalled `opSetPropertiesOfPlayer` trace identified an SAOMD/native path including:

- `0xca1764`
- `0xdbe8c8`
- `0xdbe388`

The exact instruction immediately before the observed return address was selected for later lifecycle tracing at:

- `0xca1760`

A prior PartyNetwork retry string-reference candidate retained for observation is:

- `0xc9fae4`

These are evidence/probe locations, not yet semantically proven replacement targets.

## Milestone summary

### P4.48.53

- Scout-style neighboring footer pair used for MULTI.
- MULTI padlock hidden and button enabled.
- Actual original MULTI control became tappable.
- Tap did not yet transition.

### P4.48.54

- Added observation of MULTI touch, scene request, scene gate, and transition.
- Proved original MULTI scene request tag `20`.
- Proved original scene gate denied it.

### P4.48.55

- Scoped tag-20 gate override.
- Original Quest Board opened successfully at scene 27/page 0.

### P4.48.56

- Traced Form Co-op Party.
- Original event selection and quest/difficulty flow confirmed.

### P4.48.57

- Added pre-room API/network metadata tracing.
- No immediate `quest/multi/start` / room-create call was proven.
- Photon property update remained the last meaningful observed step.

### P4.48.58

- Added Photon state-machine observation.
- At the stall, state snapshot showed state 0, disconnected cause 0, with no observed service/send/dispatch activity.

### P4.48.59

- Prepared Photon client lifecycle correlation:
  - Client constructors
  - `Client::connect()` enter/return
  - disconnect
  - same-client pointer history
  - exact SAOMD pre-`opSetPropertiesOfPlayer` callsite
- Purpose: determine whether the exact Photon client used by MULTI was ever connected, or was reset/replaced.

### P4.48.60

- Current user/device milestone label.
- Exact P4.48.60 source delta is not yet committed to this repository.
- Do not invent or infer the P4.48.60 implementation until its exact artifact/log/source is archived.

## Backend implications

Existing production backend state from the earlier repository work remains relevant:

- Supabase SAOMD project is live.
- `saomd-api` version 28 is the last documented production API version in `docs/PROJECT_STATE.md`.
- authenticated player state, Scout, ownership, wallet, story progression, and related persistence are separate from the unresolved Photon room/session lifecycle.

The current co-op blocker is not solved by simply adding another REST endpoint unless runtime evidence proves the original client is waiting on one.

The next backend/client integration work should therefore be driven by Photon lifecycle evidence first.

## Next required investigation

Before implementing room creation on the private backend, establish all of the following for the exact Photon `Client*` pointer used by MULTI:

1. Was that exact object constructed during app startup or later?
2. Did that exact object enter `Client::connect()`?
3. Did `Client::connect()` return successfully?
4. Was the object disconnected before Form Co-op Party?
5. Was the connected client replaced/reset with a fresh unconnected object?
6. Does SAOMD normally call `service()` continuously for that object?
7. Which original SAOMD component owns the object used at `0xca1760 -> opSetPropertiesOfPlayer`?

Only after those are answered should the project choose between:

- restoring the original Photon connection lifecycle against a compatible/private service; or
- implementing a narrowly scoped compatibility bridge that reproduces the callbacks/state the original SAOMD client expects.

Do not bypass arbitrary Photon state checks globally.

## Repository follow-up

To make P4.48.53–P4.48.60 reproducible from GitHub, later commits should archive the exact:

- hook source;
- builder scripts;
- review/install scripts;
- candidate boot hashes;
- source split hashes;
- runtime collector scripts;
- test logs/screenshots or machine-readable summaries.

Until then, treat this document as the handover of verified runtime findings, while P4.39 remains the last fully archived later client implementation on this branch.
