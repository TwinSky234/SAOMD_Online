# P4.48.61 — Menu + Town Shop read-only mapping probe

This milestone pauses the Photon/multiplayer connection work and maps the original disabled Town/Menu controls before any activation patch is attempted.

## Why read-only first

Earlier P4.30 runtime Town restoration stacked invasive hooks and produced a crash loop. Later P4.31-P4.33 proved that narrow/static restoration is safer. P4.48.61 therefore observes first and changes no UI state.

The probe records:

- every original release-gate call in the MenuPopupUI setup range, including feature ID, return RVA and result;
- the already-known Exchange Shop gate: featureId 15 at return RVA `0x12397e0`;
- the already-known Mission gates for correlation;
- original menu node lookups and returned node pointers when observable;
- visibility and touch-state writes for captured menu nodes;
- the exact original Town nodes including `diamond_shop_base` when resolved.

The exact current installed P4.48.60 ARM64 split is pulled from **127.0.0.1:5595** during preparation. Its ARM64 and boot hashes are recorded locally in `prepared/p44861/P4.48.60-INSTALLED-BASELINE.json`. The candidate preserves that exact boot as a byte-for-byte prefix and appends only the P4.48.61 probe.

The native `libcocos2dcpp.so` must remain the exact P4.33 lineage SHA256 `2c4a79131dc1846353c67a4cfa568e1870a11e373499f5c97c52bb9df3b17958`.

No BASE, libcocos, backend, wallet, ownership, quest/story, Scout, MULTI or room state change is made.

## Device test

After guarded install:

1. launch SAOMD normally;
2. reach Town;
3. open MENU once;
4. leave MENU open for 5-10 seconds;
5. close MENU;
6. open MENU once more;
7. do **not** tap grey/disabled controls yet;
8. run the P4.48.61 collector and return the log.

Only emulator `127.0.0.1:5595` is supported. Backup emulator `5555` is never touched.

## Expected next step

Use the trace to map each grey Menu control to its original gate/node/callback, then build a separate narrow restoration milestone. Do not combine activation with this probe.
