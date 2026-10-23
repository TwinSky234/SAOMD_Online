# V95–V97: completed co-op evidence and reduced native interception

23 October 2026. Both clients currently have V95 Java-worker bases and V97 ARM
splits. Data, selection files, compiled game ELF and the V86 formation-selection
module are retained. No live database mutation or reward-service deployment was
made in this checkpoint.

## What the completed test proves

The user completed the free 4202021 co-op in V96 after retries. Host 5595 PID
10025 and guest 5555 PID 20504 independently recorded the same original result:
master difficulty 2, duration 8.947697639465332 seconds and raw rank 1. Both
returned through Town, item reconstruction/readback succeeded again and 5595's
selection file still specified formation 2. Selection recovery logs show the
result path restored the captured selection and synchronized the profile back
to 2. No replacement team members were supplied by the reward code.

Saved-item readback is now proven separately for both mapped accounts:
5595/100000001 has item 2003 ×25; 5555/100000000 has ×4. Each has all five Access
Key objects at quantity zero. This is native delivery of existing balances,
not a new drop or grant. V97 also reconstructed these entries in Town.

The result request map was empty. Sampled result reward scalars were zero on
both clients. The offline result is not an original server reward receipt.

## Correcting the diagnostics

The earlier V89 diagnostic treated 0xd6dd50/0xd636ec as stage/clear setter hooks.
They are instructions inside serialization functions. That interpretation was
incorrect. V96 removed them; no data from them may authorize a clear or grant.
V96 observed the actual full result-driver/callback entries without requiring
the missing save response, which produced the result evidence above.

V97 then removes *all added Interceptor registrations from the reward module*.
It uses observer calls added to the existing V87 lifecycle's Depart and Town
callbacks, plus its existing Town SDK callback. Original formation logic is
unchanged. The cache reader uses the original GameApi+0x48 ordered tree: root
+8, node children +0/+8, uint32 key +0x20, Result* +0x28. Original e3c9e4 and
e3c86c establish this layout and key 0. The reader validates bounds/cycles/type
and labels observations `clear_verified:false`. Live cached-result readback on
V97 after another quest is not yet certified. Current V97 item readback passed.

## Verified reward field layout

Executing the pinned game's actual ARM64 JSON decoder block, with only map
lookup/scalar conversion stubbed, establishes:

| JSON name | Result offset | Store RVA |
| --- | --- | --- |
| clear_user_exp | 0x80 | 0x136a7b4 |
| clear_character_exp | 0x84 | 0x136a7fc |
| total_gold | 0x88 | 0x136a840 |

Zero and 60/228/1908 cases pass; surrounding object bytes stay unchanged. The
original 2.4.0 native binary also contains these exact keys (SHA-256
`dbbda2fdaf401fdf722347f2b6293ccfc7fd68604197b458c7c62bc3778c2b96`). Key presence
is not proof of identical struct offsets between 32-bit 2.4.0 and build555.
See `analysis/saomd240/quest-result-fields-build555.json` and
`tools/verify_native_reward_fields_v98.py` (analysis tool, not installed V98).

4202021 master difficulty 2 lists base rank EXP 60, character EXP 228, gold 1908.
The observed native fields are all zero. This establishes a missing handoff, not
permission to infer boosts, EXP distribution, wallet totals, first-clear or RNG
semantics. Do not replace reward displays with balances that were never persisted.

## Crashes: two distinct findings, no blanket stability claim

5555 showed an uncaught `com.growthbeat.GrowthbeatException` on exactly
`growthbeat-thread`, message `Failed create HttpURLConnection`, with the
BaseHttpClient/Growthbeat$1 stack. V95 installs an idempotent exception handler
that contains only that exact obsolete analytics failure. Every other exception
is delegated to the previous handler. Nine Java scope/delegation checks pass.
Original DEX 1/2/3 remain byte-exact; only the private classes4.dex is rebuilt.
Android can still emit its pre-handler FATAL log; PID 22153 remained in Town and
continued verified readback after its 22:47:27 analytics exception.

A separate SIGSEGV/null+8 in GLThread/libhoudini occurred in V96 and again on
5555 PID 21579 with V97 at 22:47:13. Removing added hooks is not a demonstrated
fix for this remaining crash. Do not attribute it to laptop resources without
evidence. Both later V97 processes were observed alive in Town, but a complete
crash fix and repeated two-client quest-cycle stability remain unverified.

## User constraint and remaining integration

The user explicitly selected **only verified original rules**. Independent
/10000 drop rolls and host-pays-at-Depart were proposed but NOT accepted or
enabled. Key payer/timing, dynamic key amounts, original roll grouping, reward
multipliers, EXP distribution, equipment delivery and event/mission claim
contracts remain unresolved. The run ledger SQL is still a local candidate;
start/complete/grant HTTP routes remain absent. Main-story prerequisite code is
retained; event clears are not fabricated as story unlocks.

The missing native item object is fixed. Full drops, earned keys, rewards and
progression are not activated. Further work must bind a genuine clear and
verified server reward components to idempotent persistence, native delivery
and acknowledgement without changing selected formations or members.

## Installed artifacts and validation

V95 base SHA-256:

- 5595: `65fff035038a0aa3b0032e6b3452be5e7a1d56a7f63a88a32f53c7858933c5f9`
- 5555: `a1cc366f98fb7ea7d390c327e21cfee599a5a4ac9ed2d794170509008ae45b78`

V97 ARM SHA-256:

- 5595: `cfebbafb9a0bfcf4260f97dd11f7845b7041ae2c5a0a9c532d0c42828e480ed`
- 5555: `f5882c9ba327f169cfb90b05a60b699bb88ba5b7d409eac3e70c72effe515cb3`

Base and ARM packagers pin input hashes and enforce their changed-entry lists.
V95 only changes classes4.dex; V97 only changes the boot script, including three
existing lifecycle/SDK observer calls. Game ELF remains
`16a644657ea2f563145cc84427fdef892720b61f034413e02d61ed23e03de3c6`.
Signatures and alignment pass. Thirty targeted JS/PG tests, nine Java checks,
eight actual ARM64 vector cases and two actual ARM64 reward-store cases pass,
with the synthetic/live limits stated above.
