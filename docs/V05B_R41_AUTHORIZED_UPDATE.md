# Authorized R4.1 update on 5595

## USER AUTHORIZED ONE R4.1 ARM64 UPDATE ON 5595 — 2026-09-29 07:27 SGT

User replied **yes** to the explicit question approving replacement of ONLY ARM64 split on emulator5595 while preserving the other eight APKs and app data. This authorization applies to the exact signed R4.1 candidate SHA ab8015398187066750a881a10efcc376d6c142c7144c43dbd8d22c40ca7d8e60.

Prepared self-contained PowerShell block at docs/V05B_R41_AUTHORIZED_UPDATE.md. It rechecks local candidate, copies it into a unique local temporary directory and rechecks that copy, verifies fresh actual5595/build555/nine unique split names and exact current installed v05a BASE + R4 ARM64 bytes, then executes ONE inherited ARM64 update. Postcheck re-queries paths, compares nine split names, verifies unchanged BASE and exact new R4.1 ARM64 hashes. Exact byte equality covers pinned signing identity. No automatic retry/rollback/uninstall/data clear; temporary local APK copies removed afterward. No separate extra confirmation required: user already explicitly approved. PowerShell block reviewed against prior successful commands; not executed in this environment.

NEXT: user runs provided block once and sends complete output. Installation success is NOT yet established. If failure/uncertainty, STOP and inspect outcome before further action. Only after verified postcheck should actual scene capture start. Backend/Scout/native roster projection unchanged.


Run once in Windows PowerShell. User approved this specific update at 07:27 SGT. This block performs an installation, not a read-only review.

```powershell
& {
  $ErrorActionPreference = 'Stop'
  $adb = 'C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe'
  $serial = '127.0.0.1:5595'
  $package = 'com.bandainamcoent.saomdeu'
  $baseHash = '9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b'
  $oldHash = 'ac06c532f70a1e8964dc1e0a86d41983b69ccebd4498a9dc53896d56abfe8487'
  $newHash = 'ab8015398187066750a881a10efcc376d6c142c7144c43dbd8d22c40ca7d8e60'
  $newApk = 'C:\SAOMD-v0.5b-R41-Continuous-Observer-ARM64-Delta\signed\split-01-aligned-debugSigned-aligned-debugSigned.apk'

  function Read-Adb {
    param([string[]]$Command)
    $result = & $adb -s $serial @Command
    if ($LASTEXITCODE -ne 0) { throw "ADB failed: $Command. STOP; do not retry installation." }
    return $result
  }
  function Check-Hash {
    param([string]$Path, [string]$Expected)
    if ((Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -ne $Expected) {
      throw "SHA256 mismatch: $Path. STOP."
    }
  }
  function Get-Installed {
    if ((Read-Adb @('get-state') | Out-String).Trim() -ne 'device') { throw '5595 is not online' }
    $lines = @(Read-Adb @('shell','pm','path',$package))
    if ($lines.Count -ne 9 -or @($lines | Sort-Object -Unique).Count -ne 9) {
      throw 'Expected nine distinct installed APK paths'
    }
    $paths = @($lines | ForEach-Object {
      if ($_ -notmatch '^package:(/data/app/[A-Za-z0-9_./=+~-]+\.apk)$') { throw 'Unexpected APK path' }
      $Matches[1]
    })
    $base = @($paths | Where-Object { $_ -match '/base\.apk$' })
    $arm = @($paths | Where-Object { $_ -match '/split_config\.arm64_v8a\.apk$' })
    if ($base.Count -ne 1 -or $arm.Count -ne 1) { throw 'BASE or ARM64 split missing' }
    $info = Read-Adb @('shell','dumpsys','package',$package) | Out-String
    if ($info -notmatch '\bversionCode=555\b') { throw 'Expected build555' }
    $names = @($paths | ForEach-Object { ($_ -split '/')[-1] } | Sort-Object)
    if (@($names | Sort-Object -Unique).Count -ne 9) { throw 'Duplicate split names' }
    return [pscustomobject]@{ Base=$base[0]; Arm=$arm[0]; Names=($names -join '|') }
  }

  Check-Hash $newApk $newHash
  $tmp = Join-Path $env:TEMP ('SAOMD-R41-Update-' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $tmp | Out-Null
  try {
    $candidate = Join-Path $tmp 'r41-arm64.apk'
    Copy-Item -LiteralPath $newApk -Destination $candidate
    Check-Hash $candidate $newHash

    $before = Get-Installed
    Read-Adb @('pull',$before.Base,(Join-Path $tmp 'before-base.apk')) | Out-Host
    Read-Adb @('pull',$before.Arm,(Join-Path $tmp 'before-arm.apk')) | Out-Host
    Check-Hash (Join-Path $tmp 'before-base.apk') $baseHash
    Check-Hash (Join-Path $tmp 'before-arm.apk') $oldHash
    Write-Host 'PASS: fresh 5595 preflight. Installing ONE R4.1 ARM64 split.'

    $installResult = & $adb -s $serial install-multiple -r -p $package $candidate 2>&1
    $installExit = $LASTEXITCODE
    $installResult | Out-Host
    if ($installExit -ne 0 -or (($installResult | Out-String) -notmatch '(?m)^\s*Success\s*$')) {
      throw 'Installation outcome failed or uncertain. STOP; send output. Do not retry or uninstall.'
    }

    $after = Get-Installed
    if ($after.Names -ne $before.Names) { throw 'Installed split names changed. STOP; send output.' }
    Read-Adb @('pull',$after.Base,(Join-Path $tmp 'after-base.apk')) | Out-Host
    Read-Adb @('pull',$after.Arm,(Join-Path $tmp 'after-arm.apk')) | Out-Host
    Check-Hash (Join-Path $tmp 'after-base.apk') $baseHash
    Check-Hash (Join-Path $tmp 'after-arm.apk') $newHash
    Write-Host 'PASS: R4.1 ARM64 installed on 5595; BASE unchanged; build555 and nine split names retained.'
    Write-Host 'STOP: do not rerun. Send complete output before the scene capture.'
  }
  finally { Remove-Item -LiteralPath $tmp -Recurse -Force }
}
```
