# R5 first signed N-owned Android runtime — K1 PASS / genuine Level 1 FAIL

Date: 2026-09-30 SGT. Target user's own BlueStacks `127.0.0.1:5595`; private APK/log and screenshots remain conversation-only, not committed to the public GitHub repository.

## Exact installation outcome

User confirmed installer `-ReviewOnly` validated exactly nine installed splits, signed BASE SHA256 `9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b` and M6 predecessor ARM64 SHA256 `29de567dca024090f6abf9c424f60ba5a6b541a7ec5cc8f6ea67bbdcb17a6db3`. User explicitly entered one exact authorization and install `-Apply` succeeded with new signed R5 ARM64 SHA256 `e7145e9efb828477f6e88f9e08d3ce2ba7b54c9725a5baff922b9d1ea25a68ab`; original BASE and other split names preserved, signing certificate verified. **DO NOT ask user to re-run installer, uninstall, clear data, or retry.**

## Actual gameplay: mixed result

User supplied Character Info screenshot visibly showing original one-star Kirito **LV70**, Attack 3514, HP5331, MP118, Defence1033, Critical3353. User reports Town works, no crashes, and **none of the unwanted 952 offline characters reappeared**. Thus actual genuine Level1 acceptance **FAIL**; K1 constructor-level single-original-character property still works.

Original filtered `SAOMD-R5-Actual-Android-20260930-034838.log` consists of only 20 lines, all same game PID4280. An unrelated legacy Growthbeat `growthbeat-thread` HTTP exception at 03:47:15 does NOT prove main-game crash; original K1 native loop finished later at 03:47:28.124 with `run1, attempts954, starter1, skipped953, forcedNull951, alreadyMissing2, exactOriginalSourceShape:true`. Original vector readbacks from 03:47:37-39 at calls `0xe91590`, `0x11b4c40`, `0x11aa35c`, `0x11ac684` all `globalNativeCount:1 firstLocalId:1`. No `SAOMD_R5_OWNED` addon marker or `SAOMD_R5_OWNED_LOADER` in this FILTERED CAPTURE. However the previous collector `Collect-SAOMD-R5-Logs.ps1` selects only the LAST 20,000 generic log lines, had lost even original earlier `pilot-init`/`filter-attached` tags and omitted original `SAOMD_PROFILE` verifier tags. Therefore **cannot conclude which stage failed**, or that the original backend did not authenticate. Do not guess and do not force protected native Level from JSON alone.

Static independent original ELF opcode comparison against the exact **SIGNED TEST APK** extracted native R5 PIN table found ALL **20/20** original words match actual original ARM64 ELF SHA256 `71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952`. The three original direct getter BL sites `e91590`, `11b4c40`, `11ac684` all target getter `dda7f0`. That rules out a simple wrong-offset pin *in the packaged APK*; it does not establish that the addon actually attached or verified.

## OFF-DEVICE SMOKE GAP

Our previous Linux Gadget17.18.0 CI smoke `tools/smoke_r5_m7_gadget.py` only expected the raw parent to enter x86_64 `k1-unavailable` arch guard; it then separately evaluated the Java-IIFE in an isolated script. This did **NOT** execute the combined R5 optional addon under ARM64, nor arm its v0.5a Java verifier. Its prior `actual_java_bundle_evaluated:true` meant *isolated Java bundle*, not combined Android init. Be explicit in subsequent reports. Native source direct mock 41/41 passing cannot substitute actual combined-loader Android acceptance.

## NEXT SAFEST DIAGNOSTIC: no APK install

Give user new read-only `Collect-SAOMD-R5-Early-Boot.ps1`. They CLOSE only SAOMD (keep BlueStacks), start filtered capture FIRST, then freshly OPEN the ALREADY-INSTALLED R5 game and inspect Character Detail; resulting report includes the early loader `Frida`/Gadget logs, original `SAOMD_PROFILE` original v0.5a verified/blocked result, K1 and `SAOMD_R5_OWNED` stages. It uses `adb logcat -T 1` streaming and deletes temporary unfiltered local buffer without logcat -c, uninstall, restart, replay, backend write or player token export. Review exactly whether optional script evaluated, native factory pins armed, original v0.5a verifier hooks armed, validated owned snapshot published, and original protected native writer invoked. Only then decide whether next APK correction is necessary. Do NOT ask for paid Scout.

**Actual Android status**: `K1_native_one_Kirito:true`; `game_town_responsive:user_reported_true`; `offline_952_absent:user_reported_true`; `Kirito_genuine_native_level1:false`; `R5_N_owned_original_verifier_runtime_status:UNKNOWN_due_to_truncated_and_filtered_capture`; `ready_for_final_complete_ZIP:false`.
