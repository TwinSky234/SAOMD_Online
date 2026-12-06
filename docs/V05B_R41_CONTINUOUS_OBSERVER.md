# R4.1 continuous accessor observer — source checkpoint

## Evidence and scope

Based on branch `codex/personal-backend` commit `2f63fdf45c5c856ab6433cb861aa863d9f35c12c`, including `V05B_R4_FIRST_REAL_SCENE_LOG_RESULT.md` and the latest project-state focused repeat. Authoritative R4 input archive SHA256: `5a5e4fc50687336861c833b0ffa6e93c387333f435d86dd04b61dd1bd45eca02`.

Installed R4 completed normally. The first capture saw two calls; the focused repeat saw zero across 50 sampled windows despite two marked Member Selection transitions. The 750 ms windows separated by 2200 ms gaps leave the focused result inconclusive. Neither result establishes scene ownership or permits roster mutation.

R4.1 attaches once to the original GameApi accessor RVA `0xDDA7F0`, immediately after verifying ARM64, module size, both accessor instructions and all 21 direct BL callsite targets. It retains the hook across 1000 ms aggregate bins. No deliberate off-period occurs between bins. Counts contain known static callsite RVAs or three bounded unknown-return categories, never runtime pointers, object data, IDs, inventory, arguments or return values.

Stops at the first of 150 seconds from module validation, 120000 callbacks (including suppressed classifications), or explicit disposal. At most 2400 callbacks per bin are classified; excess callbacks are counted as suppressed. Final partial counts are flushed before the terminal summary. The hook and timers detach on finish, and initialization cannot restart observation. A callback also checks the elapsed deadline if timer servicing is delayed. Timers and Date.now depend on the runtime and wall clock; this is not a hard real-time watchdog. Continuous hooks still incur overhead until detached, so device responsiveness must be evaluated separately. A cap termination is truncated evidence.

There are no native memory writes, native roster replacements, backend calls, Scout activation, credentials, or device operations in this source package. The existing 952 local dummy objects and backend starter remain untouched. Cached UI access can bypass this accessor entirely; zero continuous counts during confirmed in-range transitions should lead to a separately reviewed investigation of builders `0x13B8930` / `0x13BA120`, not a speculative roster patch.

## Build lineage

The new builder requires the exact current signed R4 ARM64 SHA256 `ac06c532f70a1e8964dc1e0a86d41983b69ccebd4498a9dc53896d56abfe8487` and v0.5a BASE SHA256 `9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b`. It validates existing reports, certificate, original game/Gadget payloads and pinned signer. Staging replaces only the embedded observer JavaScript, removes old signature entries for resigning, and verifies all other payload bytes after signing. Review mode creates no APK; build mode produces one ARM64 split and a report marked device_verified=false. No installation command is provided.

Existing Bridge-Test build helper modules are required for signed-baseline review/build. Source tests run independently. Static source guards are sanity checks, not a general security verifier; human review and exact APK payload validation remain necessary.

## Verification and next step

Linux: Node syntax check, 13 mocked-runtime observer tests, and six Python archive/source tests pass. These validate no-gap attachment, classification and total caps, final partial bins, idempotent cleanup, delayed timer handling, opcode/target guards, attach failure, immutable archive payloads and no-overwrite behavior. They do not establish Android/Frida performance, successful Windows signing or real scene attribution.

Next run only the three source-check commands in README-v05b-R41.txt on Windows and return output. Then review actual local signed-baseline paths and report. Future device capture needs fresh 5595 preflight and explicit installation permission. Mark actual before-tap and after-render times within the continuous interval; old R4 launch/stop assumptions must not be reused. No APK built, installed, or backend deployed at this checkpoint.
