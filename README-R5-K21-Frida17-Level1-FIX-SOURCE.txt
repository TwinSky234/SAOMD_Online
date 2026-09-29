SAOMD R5 K2.1 — Frida17 Java + original protected Level1 corrective SOURCE
September 29, 2026 (Singapore)

ACTUAL LAST RESULT: user installed K2, screenshot says one genuine original
Kirito (local ID1) Level70; K1 singleton was fully preserved. Uploaded Android
log records original-v05a-bridge-unavailable and k2-native-hook-unavailable.
The prior ZIP's successful MOCK tests were not proof of genuine native Level1.

TWO FIXES:
1. K1's validated original roster getter 0xDDA7F0 is ALREADY instrumented
   before K2 attaches. Do not compare the trampoline's live entry against
   ORIGINAL raw opcodes again; keep original protected level-setter guards.
2. As of Frida17, standalone Gadget script does not receive global Java
   automatically. This ZIP contains a preCOMPILED standalone agent bundling
   frida-java-bridge@7.0.13 using frida-compile@16.4.1; validated against exact
   pinned original successful K1 source. Java verification will NEVER be
   silently guessed/replaced by native LV1 when absent.

IMPORTANT: This ZIP has NO signed APK, ELF, secret, backend writes or ADB.
Do NOT reinstall prior K2/K1 to "fix" the displayed level. This K2.1 code
is a further untested real-device pilot until installed with new approval.

STEP A: place the downloaded ZIP into Windows Downloads and run in PowerShell:

  & {
    $ErrorActionPreference = "Stop"
    $project = "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
    $zip = "$env:USERPROFILE\Downloads\SAOMD-R5-K21-Frida17-ProtectedLevel1-FIX-SOURCE.zip"
    if (!(Test-Path -LiteralPath $zip)) { throw "K2.1 ZIP not found" }
    Expand-Archive -LiteralPath $zip -DestinationPath $project -Force
    Set-Location -LiteralPath $project
    # Frida's compiled standalone script uses the 📦 VFS format;
    # this is deliberately NOT valid as a plain node --check file.
    $bundle = [IO.File]::ReadAllBytes(".\\client\\r5_k21_compiled_agent.js")
    if ($bundle.Length -lt 100000) { throw "Compiled Frida17 agent incomplete" }
    node --test .\tests\test_r5_k2_verified_starter_gate.test.mjs .\tests\test_r5_k2_native_level_mock.test.cjs
    if ($LASTEXITCODE -ne 0) { throw "K2.1 source tests failed" }

    $base = "C:\SAOMD-v0.5a-OwnedProfile-Base-Delta-r3\signed\split-00-aligned-debugSigned-aligned-debugSigned.apk"
    $k1 = "C:\SAOMD-R5K1-KiritoOnly-ARM64-Test-R2\signed\split-01-aligned-debugSigned-aligned-debugSigned.apk"

    # Uses the previous K1 as byte-proven SOURCE baseline for K2.1.
    # User's DEVICE currently has K2, which is expected: do NOT install here.
    python -X utf8 -m tools.build_r5_k21_level1_pilot `
      --v05a-base $base `
      --installed-k1-arm64 $k1 `
      --bundle "C:\SAOMD-Bridge-Build" `
      --review-only
    if ($LASTEXITCODE -ne 0) { throw "K2.1 source/signer review failed" }

    # One NEW SIGNED ARM64 CANDIDATE BUILD-ONLY. No device, ADB or backend.
    python -X utf8 -m tools.build_r5_k21_level1_pilot `
      --v05a-base $base `
      --installed-k1-arm64 $k1 `
      --bundle "C:\SAOMD-Bridge-Build" `
      --output "C:\SAOMD-R5K21-Frida17-VerifiedLevel1-ARM64-Test" `
      --build-only
    if ($LASTEXITCODE -ne 0) { throw "K2.1 signing failed" }

    Get-Content "C:\SAOMD-R5K21-Frida17-VerifiedLevel1-ARM64-Test\r5-k21-frida17-bridge-level1-build-report.json"
  }

After this, STOP and send the new K2.1 build report.
Never use older K2's e6a654... candidate as K2.1. It is the known LV70
failure and remains the installed DEVICE predecessor until explicit approval
for K2.1 is received. No uninstall, pm clear, save manipulation, auto retry.

Next gated stage after new candidate signed: a fresh READ-ONLY ADB verification
that current 5595 has v0.5a BASE SHA 9bdc... and installed old K2 ARM64
SHA e6a6544e42d040b5c675efcef4b3bb96aff57387cb4dff65395f790e24f5403e,
exact nine splits and versionCode555; then obtain NEW explicit authorisation
for ONE K2.1 inherited ARM64 update.

Real game acceptance: K1 `Characters 1`, K2.1 original Java bridge
armed/verified AND native protected-level hook armed, genuine native readback1
and character detail/Party LV1 (plus quest). If verifier isn't ready/doesn't
run, the K2.1 guard intentionally keeps authentic K1 LV70 and logs the reason.
Detailed analysis docs/R5_R21_K2_LV70_REAL_DEVICE_FAILURE_K21_PLAN.md.
