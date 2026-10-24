# Scout wallet repair and Mission parser evidence, 24 October 2026

Scout's displayed 1,000 diamonds was an offline placeholder. The authenticated cache/database and native GameApi balance were zero. No pending regular-Scout journal or backup was present; the account had its saved tutorial claim and no regular draw records. A first normal Scout tap opened the original 25-diamond confirmation, which was cancelled without confirming a draw.

The isolated MuMu account lacked the existing per-account Scout rollout record. Exactly that authenticated account was enabled with the same single/11x capability as the existing working accounts. This did not credit diamonds, submit a draw, reset an account, change the four-player quota, or change any formation. There was no schema, RLS, or Edge Function deployment. Future account provisioning still needs its own reviewed capability policy; this scoped correction is not a global rollout.

The bridge now uses the original wallet setter at `0xde0810`, including its wallet event. Its exact caller allowlist reads the verified wallet independently of permission to draw. Verification is established before the setter dispatches its event and survives consuming a draw quote; disposal disables the override. Draw permission, charging, delivery acknowledgement and pending-journal guards are retained.

V142 was installed only on MuMu Android user 10. The user confirmed the counter now displays **0**. V143 additionally retains wallet verification after an asynchronous draw response clears the consumed quote; it is installed on the same user with the V118 base and V125 native bridge unchanged. It passed startup through 300 render frames with no fatal marker in the bounded collected log. This is not a paid-draw or general stability certification. No draw, top-up or reward claim was performed. The default banner artwork failure remains separate unfinished work. BlueStacks clients and MuMu user 0 were not operated on.

Signed ARM SHA-256:

- V142: `b41d28c81dc7491dcf3b134ceebbf37d1c9d4b16238bd470ae64849bbab1d453`
- V143: `487d5a417242bcf90bbfda635614bd111119741bd0d8ac5da6e849c6ba1ff7fd`

Nineteen Scout tests and five startup-builder checks pass, including zero balance, disabled draws, event-time wallet gating, exact caller scope, disposal, and preserving unrelated embedded modules. Existing mock draw/delivery tests cover both synchronous and asynchronous paths; these do not substitute for a live paid draw.

## Original Mission response boundary

Relocation-aware RTTI resolves two distinct original list consumers. `0xe39864` is specifically the **TownData** callback; `0xe2308c` is the separate **fetchMission** callback. Both replace the normal/daily vectors through the original cleanup/copy helpers. This clarifies the earlier V140 consumer description.

The original RealDriver Mission decoder is `0x132f26c`, and the TownData decoder is `0x1357660`. Original normal/daily Mission records allocate **0x48 bytes**, initialize their string and other defaults, set the daily discriminator at `+0x30`, and call decoder `0xc629bc`. Its ID setter `0xc62c98` selects the normal or daily master lookup and loads the master-backed description and reward/category values. The existing offline driver still leaves its request/claim methods as empty stubs.

An isolated CPU fixture executes the actual pinned decoder instructions. It verifies JSON keys and destinations: `id` +0, `status` +4, `progress` +8, `expire_date` +0x3c, `target_value` +0x38, `current_value` +0x34, and `is_guild` +0x40. Four cases cover normal/daily records with supplied fields and absent-field defaults. Field reader helpers and the master ID setter are fixture boundaries; the fixture does not execute real master lookup or establish live ownership.

Reproduce with `tools/verify_mission_native_boundary.py` and `tools/verify_mission_record_parser.py` against the pinned engine. Sanitized evidence is in `analysis/saomd240/mission-native-boundary-v142.json` and `mission-record-parser-v142.json`.

**Still unfinished:** populating authenticated normal/daily lists, verified condition evaluation and daily resets, persistent idempotent claims, original Receive/Gift Box responses, and quest reward/key/drop delivery. No guessed statuses, mission objects, completion grants or reward currencies were injected. Next integration should use the verified 72-byte construction and original Mission callback, preserving master-owned strings and clear ownership of transferred records.
