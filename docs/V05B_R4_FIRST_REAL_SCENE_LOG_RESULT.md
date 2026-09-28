# R4: actual first event-marked 5595 native scene log, 2026-09-29

User uploaded SAOMD-R4-Scene-20260929-065455.log (UTF-16LE/BOM, 22,816 bytes; raw SHA256 03c75a071e1365db0fc0149b5abe6bb7c02cc379d73a3faa6ec29f102ca23ad4). This is actual Android runtime evidence after user-approved R4 ARM64 install, not static/mock validation.

## Verified runtime initialization

- PID 9800: script-init at **06:55:23.679 SGT**, build555, arm64, pointer size8, readOnly:true, source reports no native save/roster/backend writes or Scout.
- trace-started at **06:55:23.684 SGT**, original loaded module size **40,330,480**, **21 verified direct BL callers**, accessor RVA **0xDDA7F0**, accessor + 21 caller instruction checks; windows **750ms**, gaps **2200ms**, cap50 windows/2400 calls per window/150sec total. No trace-unavailable in uploaded capture.
- Captured windows **1..28**, last result **06:56:45.248 SGT**. 27 windows reported zero accessor calls; exactly ONE window (index14) counted TWO calls, with suppressed:0, capped:false. Thus **2 observed in sampled windows**, NOT 2 total game calls: ~750ms per ~2950ms sampling duty cycle and unobserved 2200ms intervals. Capture ended after ~81.6 sec rather than complete <=150sec run: no trace-finished event in uploaded file; could be the user's log-stream Ctrl+C, not proof observer stopped or crashed. Logcat header "--------- beginning of crash" is only a buffer label; NO crash stacktrace is supplied.

## Exact user-action markers and observed sites

| Logcat device clock, SGT | Event |
|---|---|
| 06:55:47.218 | user marked Town fully displayed |
| 06:55:57.119 | user marked Party fully displayed |
| **06:56:03.120–03.872** | observer index14 read-only window, **two original vector direct-call sites**: **0x11AA35C once**, **0x11AC684 once** |
| 06:56:06.691 | user marked MemberSelection fully displayed |
| 06:56:16.096 | user marked TownReturn fully displayed |

Index14 falls ~6 seconds after Party COMPLETION marker, ~2.8–3.6 seconds BEFORE MemberSelection COMPLETION marker. This is the Party→Member Selection time interval, plausible transitional construction but NOT yet proven unique to Member Selection, nor evidence of owned roster filtering. Both are in the 0x11A... family seen in actual R2 static source. R2 site 0x11AC684 calls shallow pointer-vector helper 0xCB060C then additional processing and virtual callback; 0x11AA35C takes begin/end of original character vector and uses UI/data operations. Their joint occurrence deserves targeted repeat with BEFORE-TAP and AFTER-DISPLAY markers and/or more continuous focused coverage, NOT immediate native patch. Zero observed calls in other 27 short windows does not exclude screen work during gaps/indirect/cached references. Original game maintains 952 DummyDriver-generated character objects; authenticated backend has one genuinely owned starter master11001 level1. R4 is read-only; source-only R3.1 pure owned-ui JS projection is NOT yet hooked to installed native UI.

## Safest next action: recover buffered continuation WITHOUT REINSTALL

Uploaded logfile has no trace-finished, only 28/50 windows. First, if device remains available, use existing ADB read-only logcat -d (DO NOT use logcat -c) to retrieve buffered R4 tail, including possible later windows 29..50 and final auto-detach:

```powershell
$adb = "C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe"
$out = Join-Path $env:USERPROFILE "Downloads\SAOMD-R4-Buffered-Full-20260929.log"
& $adb -s "127.0.0.1:5595" logcat -d -v threadtime -s 'SAOMD_R4:I' 'SAOMD_SCENE:I' '*:S' |
  Set-Content -LiteralPath $out -Encoding UTF8
Write-Host "Saved $out"
```
This reads Android's existing ring buffer only; if data rolled off, say so, do not invent. Retain PID9800 identity in timeline to avoid blending multiple game launches. Subsequent confirmation can use EXISTING installed R4, without a new APK: in a NEW game process capture logcat and manually record BEFORE TAP marker to SAOMD_SCENE via adb shell log -t, then existing Mark-SAOMD-v05b-Scene.ps1 -Scene MemberSelection after page appears. Repeat 2–3 Party→MemberSelection transitions to improve 750ms sample coincidence. Never assume unique scene ownership from one coincident window.

Preserve installed v0.5a BASE SHA 9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b, installed R4 ARM64 SHA ac06c532f70a1e8964dc1e0a86d41983b69ccebd4498a9dc53896d56abfe8487, nine splits/build555, package com.bandainamcoent.saomdeu, serial5595, receipt/Keystore/backend Edge v16 and Scout OFF. Do NOT rerun installer or delete the 951 unowned local objects.
