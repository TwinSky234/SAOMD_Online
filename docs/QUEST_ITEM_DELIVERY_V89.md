# V89: earned-item loading and native completion evidence

23 October 2026. V89b is installed on both authorized clients, **5555 and 5595**.
This is an integration checkpoint, **not completed quest reward restoration**.
New quest grants, drop rolls, key charges and progression writes remain disabled.

## What changed

`saomd-quest-runs` v2 adds authenticated `GET /inventory`. One SQL statement
returns the registered account's complete earned-item balances, mapped numeric
identity and item-master hash. An over-limit snapshot is rejected rather than
silently paginated. Account/pagination query parameters are rejected. Health is
still read-only, unknown mutation routes are still 404, and no schema or live
inventory/formation write was submitted.

The new Java worker uses the existing registered credential privately, verifies
the public account receipt, and writes an atomic, process-bound, short-lived
item snapshot. It performs no JNI, Scout draw, reward claim or profile write.
Existing Shop and co-op workers remain in classes4.dex; only the co-op worker's
start method adds the reward worker. Original DEX files 1/2/3 remain byte-exact.

The appended native bridge loads earned balances through the original
`GameApi::fetchUserItems` callback. Disassembly established:

- fetch method **0xdd9d3c**, driver vtable offset **0xa8**;
- offline item generator **0x12bdb48**, which constructs original 48-byte
  UserItem objects, initializes their protected quantities and sets each to 1000;
- original callback **0xe38e7c**, which installs its vector at GameApi+0xc8;
- original protected-int getter **0xb2d224**, setter **0xb383d8**, quantity at
  UserItem+8 and master item ID at UserItem+0.

The bridge changes quantities only in already constructed original UserItem
objects. It never allocates, deletes or splices item objects. All required IDs
must exist before any update. A failed setter readback restores the original
quantities. Earned server item balances override their offline values; absent
Access Keys 50001–50005 project as zero. Other offline material balances remain
untouched pending inventory-baseline restoration. This is not yet an entirely
server-owned material inventory.

On Town initialization, a fresh authenticated snapshot requests the original item
fetch via its original refresh byte. After the original callback returns, the
installed item vector is read back and a local receipt records exact balances.
No native delivery has yet been observed: **Town/item readback remains pending**.
Do not infer successful game delivery from the Java snapshot log.

## Formation preservation

The original V87 boot is retained as an exact prefix. Its V86 selection module,
co-op lifecycle and compiled game library are unchanged. The new module does not
write profile, character, selected-party, formation or membership fields.
5595's selection file still reads `{"version":1,"wire":"100000001","id":2}`.
5555 had no account-scoped selection file; no file or forced choice was created
for it. No replacement formation or members were supplied.

The game ELF remains SHA-256
`16a644657ea2f563145cc84427fdef892720b61f034413e02d61ed23e03de3c6`.
Static checks cover 11 native sites, and runtime guards avoid rechecking code
already relocated by the existing story/lifecycle interceptors.

## Completion evidence needed before grant activation

The bridge records co-op Depart identity, the original stage/save/clear sequence,
and a matching original QuestResult callback. Saves are serialized only through
bounded established cocos ValueMap layouts; string values and credential-like
keys are excluded. Invalid layouts, excessive nesting and stale/cross-quest
proofs are rejected. Raw result scalars retain their offsets and are not guessed
to be rewards. Files live in the app's external `quest-rewards/` directory.

The next required observations are:

1. Town remains stable and `earned-items-native-readback-verified` is emitted.
2. A normal free co-op quest produces `save-evidence.json` and
   `completion-evidence.json`, with the expected stage and account.
3. Use those payloads to finish the server/native result contract, typed reward
   delivery and progression projection. The V88 run ledger remains unrouted;
   its pending-native journal is not an in-game grant.

Do not claim key quests, random drops, equipment, EXP, event milestone claims,
quest progression, completion rewards or native ACK integration are finished.
No guessed roll/payer policy was activated.

## Validation and installed artifacts

17 JS/PostgreSQL-WASM checks pass: seven new earned-inventory/native-contract
checks plus ten retained V88 checks. They cover authentication, complete-snapshot
bounds, replay/stale-account rejection, amount rollback, clear-proof gating,
transaction retry protection and formation preservation. Deno 2.9.6 type-checks
the function with its explicit config. Java/D8 compile, four APK signatures and
alignment checks pass with the existing signing certificate.

Both Java workers authenticated and reported saved-item snapshots with count 1.
5595 PID 7033 installed the native module and passed early rendering. 5555 PID
26356 also authenticated its item snapshot. Automatic title-screen input still
opens the movie flow; Town entry was requested from the user. No quest was
started or completion manufactured by the agent.

Signed APK SHA-256:

| Client | Base | ARM64 |
| --- | --- | --- |
| 5555 | 3afa61ab735b5dbc7393e9ec4bd517b772b1f118d5c20d528318a7bd1b5b7efd | d02cd17ca25435ec8f9043074b0af62f925f987a72449020f8b2b1a0d7dc1767 |
| 5595 | 28f8c1852032216b3a480fbeb3ae142aa9fdd5e321e7442af1c81a2dcb1d0cb6 | c64467e552d387fbd87530ad58a46dbfc0ff24de7b9fdae6ffcc4a86aade4009 |

Workspace artifacts: `work/quest-rewards-v89b/build.json`, its `signed/` directory,
and preserved V87 rollback APKs in the existing per-client catalog folders.
Function v2 deployment hash:
`38d70ff5bf327f3da0e7d6e0533b3a3653ad44e2503717f2213d1c6a6c65ae70`.
