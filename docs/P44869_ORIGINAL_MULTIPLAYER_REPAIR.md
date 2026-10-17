# Original multiplayer repair from the working P4.48.69 baseline

17 October 2026, Singapore time. Local branch: `restore/p44869-original-multiplayer`.

The selected route is the existing offline build, preserving original SAOMD screens and connecting restored networking to a compatible private multiplayer service. The 2.4.0 APK is a reference for original behavior, not a replacement for the currently working database-connected build.

## New concrete evidence

The actual P4.48.69 artifacts were found locally under the user's Downloads folder after the first repository-only analysis. Its prepared manifest and the P4.48.69R restoration record agree on:

- Signed ARM64 split: `f20db7fc336b0b5610533c5c1b9531ade374aad183937200a762a81606251b7f`.
- Native library: `76c67502ba8fac19d931c11bbfeaa3bbbbf83ead826c5ba6670b2ffe2ec72b44`.
- Working boot script: `ec0e6f74ca185ee5c0032e73c05c5fead2e289bfd4ef56a222d8f78937b81966`.

All three actual byte hashes were verified. Originals were only read. This supersedes the earlier limitation that exact P4.48.69 artifacts were unavailable from the inspected GitHub branch.

The networking wrapper at `0xc8a300` is still implemented. Its relevant instructions are:

```text
0xc8a330 BL   0xba3f5c       ; offline predicate
0xc8a334 AND  w8,w0,#1
0xc8a338 TBNZ w8,#0,0xc8a650 ; return without reaching Photon connect
0xc8a33c BL   0xdce210       ; existing GameApi factory
...
0xc8a46c BL   Client::connect ; first configuration branch
0xc8a54c BL   Client::connect ; second configuration branch
```

The predicate at `0xba3f5c` is exactly `MOV w0,#1; RET`. Therefore, whenever the unmodified wrapper is called and this predicate result is not changed by another hook, it takes the early-return path before connecting. This is a proven static blocker, not merely an inference from a disconnected-state trace. It does not establish that it is the only multiplayer blocker.

Other preserved paths map directly to the 2.4.0 reference:

| Path | 2.4.0 ARMv7 | Offline build555 ARM64 |
|---|---|---|
| Local player access before connect | `0x68b160` | `0xc8a378` |
| Two connect callsites | `0x68b21e`, `0x68b2b8` | `0xc8a46c`, `0xc8a54c` |
| Create-room callsites | `0x68b780`, `0x695dd0` | `0xc8ad70`, `0xc99408` |
| Join-room callsite | `0x696180` | `0xc999b4` |
| Service tail-call | `0x68b8c4` | `0xc8af18` |

The build555 update path at `0xc9d498` calls `0xc8aed4`, which eventually services the embedded Client at owner + 8. Static existence does not prove that its scheduler is active for the exact co-op object at runtime. No scheduling was fabricated.

Existing local P4.48.69 logs show Client constructors with return address `0xc8a148`, including one through the co-op UI construction path. Those logs were not a dedicated two-client co-op run and cannot establish complete connect/room history.

## Implemented repair candidate

`tools/p44869_multiplayer_gate.py` prepares an isolated unsigned split from the exact pinned working split. It changes only one native instruction:

```text
RVA 0xc8a338: c8 18 00 37 -> 1f 20 03 d5
             TBNZ ...        NOP
```

It removes the connect wrapper's early-return branch, while preserving the global offline predicate, GameApi driver selection, working boot script, every other native byte, and all other non-signature APK payloads. It deliberately does not turn the entire game into online mode. Existing APK signatures are removed because the split's payload changed; the candidate is unsigned and was not installed.

Actual candidate preparation completed, including full source hash checks, executable-segment/address checks, exact guard-context validation, branch target/register/bit decoding, ZIP CRC checks, and byte comparison of every unrelated payload.

- Candidate native SHA-256: `ac8ab7907575ee6d522c99e43d134beb50ae96dd23afba9d9a2b243406e66e45`.
- Unsigned research split SHA-256: `7b120adf5ae9a22c10cedced220e416315d536edd33d87c3bbf396149a34aeba`.
- Five targeted Python tests pass: branch semantics, non-branch rejection, source-pin rejection, executable segment bounds/mapping, and signature exclusion boundaries.

This is **not a playable multiplayer release**. Removing a client-side branch does not implement a server. It would still use the old host/application/authentication configuration unless separately adapted. No installer or automatic installation is provided. Do not substitute this research split into the working installation.

## Existing database and remembered two-player trial

Read-only checks confirmed the SAOMD Supabase project is healthy and `saomd-api` is active at version 29. No account records, wallet, inventory, progression, or tokens were retrieved or changed.

The repository contains a P4.37 two-player Town presence prototype: an eight-second lease, an owned-character check, and room occupancy limited to two players. Its routes are HTTP `PUT/GET/DELETE /v1/town/presence`. This is useful source material for player identity and simple presence, but it is not a Photon-compatible co-op service or the original quest event protocol.

The deployed API source contains none of those Town presence routes, Photon room handlers, or `/v1/rooms`. A metadata-only table-name query found no `saomd.town_presence` or multiplayer-room table in the checked `public` and `saomd` schemas. The user clarified that the remembered working trial runs locally on this PC, rather than through the deployed API. Its absence from Supabase is therefore expected and says nothing about whether that local trial works. Its source folder or launch command is still needed to identify and inspect the actual local server. Searches of the known SAOMD build folders found the source Town presence prototype but did not identify the remembered running trial.

Supabase can retain account/persistent game state. A compatible real-time room transport is still required for the original native Photon client. A REST URL or ordinary WebSocket endpoint cannot be substituted for Photon without protocol/callback translation. Supabase's own WebSocket documentation also describes worker lifetime limits; it should not be assumed to provide an indefinitely running native Photon server.

Documentation checked: https://supabase.com/docs/guides/functions/websockets and https://supabase.com/docs/guides/troubleshooting/edge-functions-worker-timeouts-and-websocket-drops. The changelog markdown fetch was attempted but the browsing tool rejected its content type; no Supabase feature or production API was changed.

## Remaining implementation boundary

The local two-player trial has now been located at the path supplied by the user, tested, and reused for a server-side account-bound adapter. See `PRIVATE_TOWN_NATIVE_BRIDGE_STATUS.md` for the implementation and its limits. Native Photon/API compatibility and original in-game synchronization remain incomplete.

Only after a compatible endpoint and native configuration mapping are validated should the scoped gate repair be combined with the transport adapter. Then test original MULTI → Form Co-op Party → quest selection → create/join with two isolated clients, followed by event synchronization, disconnect/rejoin and quest completion. Wallet/Scout/ownership/progression regression tests remain separate acceptance checks.

No original server credentials were reused, no original endpoint was contacted, no live database write occurred, no device was attached, and P4.48.69 remains unchanged.
