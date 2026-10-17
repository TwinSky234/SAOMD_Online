# Photon bridge implementation status

Update 2026-10-17: the supplied Photon Cloud App ID and SAOMD's actual embedded
native SDK have now passed a two-client room/event compatibility test. See
P44869-PRIVATE-PHOTON.md for the in-game development integration and remaining work.
The custom-auth provider below is still local-only and not connected to an APK.

This branch contains a real HTTP custom-auth provider for Photon, not a replacement
for Photon room transport. It is not connected to an APK and multiplayer is not
restored yet. Working P4.48.69 and live account state remain untouched.

## Implemented

`backend/private_town/photon_auth.py` verifies the existing read-only player-state
API and selected owned character, then returns a random 45-second authentication
ticket. Only its digest is stored. Permanent account credentials are not retained
or forwarded to Photon. A keyed pseudonym becomes the Photon UserId. The callback
returns the verified nickname and a character/level AuthCookie. It rejects wrong
server keys, malformed parameters, expired tickets and forged ownership.

The provider listens only on 127.0.0.1:8767. `/v1/photon/tickets` accepts POST JSON
`{"characterId":11001}` and an existing account Bearer credential. It must sit
behind TLS for a device to use it. Do not expose this Python development server
directly to the internet. `/photon/auth` is the GET callback for NameServer.
Request logs are disabled; configure proxy and Photon logs to redact query values.

Provision two independent token_urlsafe(32) values as environment variables:
`SAOMD_PHOTON_IDENTITY_KEY` (keep stable across restarts) and
`SAOMD_PHOTON_CALLBACK_KEY` (server-only shared callback key). Never put either
key in an APK. Start from the repository root with:

```
python -m backend.private_town.photon_auth
```

`python -m backend.private_town.photon_config --output CustomAuth.private.xml`
creates a configuration fragment using the callback key from the environment.
It refuses to overwrite a file or edit an installed SDK. This fragment must be
merged into the actual vendor NameServer configuration after inspecting that SDK.
For Photon Cloud, the callback requires a reachable HTTPS URL; loopback only works
with a local Photon server on the same computer.

## Required to complete native multiplayer

1. Obtain a compatible Photon server SDK or an existing private Photon application.
   The user supplied a Photon Cloud Realtime app, resolving the transport
   dependency without purchasing a server SDK or license.
2. Validate server application ID, NameServer, MasterServer/GameServer addresses,
   transport, custom authentication and room/event exchange using the actual SDK.
   Client-visible server addresses must be reachable from both Android devices.
3. Build the Android ticket requester using its existing identity inside Java;
   never export the permanent account credential into Frida scripts or logs.
4. Scope endpoint/app-ID/auth changes to the native PartyNetwork instance.
   Evidence identifies PartyNetwork constructor 0xc9896c and vtable 0x2278718;
   TownNetwork is a different type. Do not redirect all clients indiscriminately.
   The existing four-byte research gate patch is not a release build.
5. Validate two real game clients creating/joining the same room, player properties,
   battle start, movement, attacks, damage, disconnect/rejoin and clean teardown.
6. Implement and validate any missing game API contracts independently, especially
   quest start/save and authoritative rewards. Photon authentication does not
   implement Scout, content availability or battle reward/account logic.

## Validation

Eight new tests cover ticket privacy, expiry/reissue, forged parameters, ownership,
stable keyed identities, a real loopback HTTP issue/callback exchange, duplicate
query rejection, and configuration rejection settings. Only synthetic identities
are used. Separate native transport integration testing has since passed; see
P44869-PRIVATE-PHOTON.md. Database custom-auth integration is still untested.

## Primary reference

The endpoint and XML follow the vendor's [Photon Server 5 custom authentication
contract](https://doc.photonengine.com/server/v5/applications/nameserver/custom-authentication).
The vendor documents the provider callback, type 0, server-selected UserId,
AuthCookie and NameServer configuration. SAOMD's older native SDK has since
completed a real Photon Cloud handshake and two-client room/event test.
