# Isolated Photon cloud probe

Uses a locally extracted vendor .NET SDK without editing its files. No NuGet
package or server SDK is needed. Requires .NET 9 SDK and the user's own Realtime
App ID. SDK source and binaries retain their vendor license and are not included.

```
dotnet build tools/photon_cloud_probe/Probe.csproj -p:PhotonSdkDir=C:/path/to/photon-dotnet-sdk_v5-1-20
dotnet tools/photon_cloud_probe/bin/Debug/net9.0/Probe.dll YOUR-REALTIME-APP-ID
```

Creates two temporary clients in a random hidden two-player room in Asia,
exchanges reliable event 190 in both directions, then disconnects. The room has
zero empty-room and player TTL. The probe app version isolates it from game rooms.
It does not read APKs, persistent account credentials or database state. Timeout
is 45 seconds plus two seconds for disconnect cleanup. Nonzero exit means failure.

## Observed result: 2026-10-17

User-supplied App ID 9b037705-051b-4962-bb0a-0b18097520db successfully completed
NameServer authentication, MasterServer matchmaking, GameServer room joins for
both clients, and bidirectional reliable event exchange. Exit code 0. Both clients
disconnected. No dashboard settings were changed.

This proves the supplied application accepts the current .NET client and room
transport works. It does not prove SAOMD's embedded older C++ SDK is compatible,
nor validate its game-specific payloads, database authentication, combat or rewards.
Anonymous development access currently works; account-bound custom authentication
must be configured and tested before trusting player identity for restoration.
