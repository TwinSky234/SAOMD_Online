# v0.5b R4 gate — event-labelled native UI-reader attribution (design, not installed)

Date: 2026-09-29 SGT. User's Windows Node v24.15.0 run of the self-contained v0.5b R3.1 owned-UI projection reported **13 tests / 13 PASS / 0 FAIL**. The original build555 Android v0.5a installation remains verified: owned-profile GET inventoryCount=1 partyCount=1 and Town/Party/MemberSelection displayed normally. R3.1 JS projection is NOT wired into installed native UI.

## Why R4 is necessary

User's actual v0.5b R1 static run enumerated exactly **21** executable direct calls of the original vector accessor RVA **0xDDA7F0**, with instruction sequence `add x0,x0,#0xe0; ret`. R2 expanded 13 candidate readers and two helpers. Helper RVA **0xCB060C** makes a SHALLOW temporary copy of character pointers, not a server-ownership filter; global GameApi+e0 remains 952 generated DummyDriver objects. R2 candidate **0x13B8930**, **0x13BA120** constructs UI-like objects, but exact scene ownership is not demonstrated. Predicate **0x13B75E0** is a metadata comparison, not authenticated ownership. Kirito gate at **0xE9157C** is unrelated to general Party eligibility.

Previous native v0.4.5 eight 650ms bursts were scheduled under EXPECTED screen labels, not actual user-action timestamps. Party-B observed 71 protected integer reads at RVA 0xE915B0 because a gate found generated Kirito after 70 earlier entries; cannot count that as Party-owned inventory. Zero getter reads in Member Selection do not exclude cached/indirect native reads. Need event-labelled evidence.

## Proposed next instrumentation — still READ ONLY

Before any R4 signed ARM64 update, source tests must validate all of:
1. Retain the working v0.5a BASE and account/Keystore; prepare (in an independent BUILD ONLY step) **ONE ARM64 split** from exact already signed v0.4.5 ARM64. Never downgrade base, recreate an emulator, uninstall, clear storage or change database.
2. The new Frida Gadget script attaches only to the **verified** RVA 0xDDA7F0 original accessor (same ELF SHA and module size), counts **return RVAs** of caller sites aggregated in short bounded windows (known 21 direct-call sites plus capped unknown-call category). Do not hook, replace or mutate a character/roster getter; do not read or log native pointers, character IDs, tokens or account data.
3. Match direct-call return RVAs against the pinned 21 instructions; indirect/virtual/cached accesses remain explicitly unobserved. Refuse unexpected accessor opcodes/module hash/arch; no guessed site assignment.
4. User logs MANUAL, actual game-screen transition markers immediately after Town opens, Party opens, Member Selector opens and Town returns. Marker timestamps share Android Logcat clock with aggregate site-count logs; never rely on fixed '+12 seconds = Town' assumption. Count only changes; no per-call Logcat flood. Stop and detach automatically at an overall time/count cap; report dropped/capped counts explicitly.
5. Build/sign one ARM64 SPLIT only with pinned signature. Require a separate **read-only preflight** comparing ACTUALLY installed v0.5a BASE SHA256 `9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b` and inherited v0.4.5 ARM64 SHA256 `b6ff062c7727453b482a2767ab3c49e0ebb8188667ad522c9c569be2495908d2`, package build555, nine paths and certificate SHA256 `1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`. Never run an install implicitly or from an initial preview/test.
6. **Installation is not approved here**. Require explicit user's consent to any later one-split inherited update, followed by signed installed bytes and retained BASE/other split verification. If any mismatch, STOP; no automatic retries/rollbacks.
7. Only after at least one uniquely scene-associated, lifecycle-safe UI-specific reader has been observed, consider a separate TEMPORARY read-only UI projection test consuming R3.1's authenticated dynamic N-character model. Keep global GameApi+e0 pointers and 951 unowned DummyDriver character objects in memory unchanged; new UI projection must fail closed if any genuinely owned master has no native mapping.

Status: architecture and guardrails documented; no R4 binary/script/build/test delivered in this checkpoint, and no new user command required immediately. Preserve Scout/charged draws OFF; no old manual TwinSky234 inventory migration or backend write.
