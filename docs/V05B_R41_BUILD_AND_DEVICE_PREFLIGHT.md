# R4.1 signed build and actual device preflight

## R4.1 USER WINDOWS SIGNED BUILD PASSED — 2026-09-29 07:24 SGT

User supplied successful signer summary (1 APK, zero errors, 1.00 seconds) and full R4.1 build report. New ARM64 SHA256 **ab8015398187066750a881a10efcc376d6c142c7144c43dbd8d22c40ca7d8e60**, signer **1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953**, embedded source **3bd6fabd72c96e533c0ef669b1cdb4e74b266a6e971333f713e8cf3f32ba751f**. Version0.5b-r41/build555/target5595/replace01/inherit8; original native/Gadget hashes preserved. All no-write flags false; device_verified=false. Actual APK bytes are on user's PC; report is user-supplied evidence, not an independent remote device check.

NO R4.1 installation yet. NEXT: read-only actual5595 preflight command in docs/V05B_R41_BUILD_AND_DEVICE_PREFLIGHT.md checks new local APK hash and pulls only currently installed BASE/ARM64 to unique Windows temporary folder, checks exact existing v05a/R4 hashes, build555 and nine distinct package APK paths. Exact installed byte hashes imply the previously verified signing certificate. No connect, push, installation or game/backend data access. New PowerShell command statically reviewed but not yet executed on user's Windows. Obtain complete output. Dedicated guarded installation and explicit new authorization remain later steps; do not reuse old R4 installer.


Run this read-only block in PowerShell and return complete output. It creates temporary local copies of two installed APKs and removes those copies afterward. It does not install anything.

```powershell
& {
  $ErrorActionPreference = 'Stop'
  $adb = 'C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe'
  $serial = '127.0.0.1:5595'
  $package = 'com.bandainamcoent.saomdeu'
  function Read-Adb {
    param([string[]]$Command)
    $result = & $adb -s $serial @Command
    if ($LASTEXITCODE -ne 0) { throw "ADB failed: $Command" }
    return $result
  }
  function Check-Hash {
    param([string]$Path, [string]$Expected)
    if ((Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -ne $Expected) {
      throw "SHA256 mismatch: $Path"
    }
  }
  $newApk = 'C:\SAOMD-v0.5b-R41-Continuous-Observer-ARM64-Delta\signed\split-01-aligned-debugSigned-aligned-debugSigned.apk'
  Check-Hash $newApk 'ab8015398187066750a881a10efcc376d6c142c7144c43dbd8d22c40ca7d8e60'
  if ((Read-Adb @('get-state') | Out-String).Trim() -ne 'device') { throw '5595 is not online' }
  $lines = @(Read-Adb @('shell','pm','path',$package))
  if ($lines.Count -ne 9 -or @($lines | Sort-Object -Unique).Count -ne 9) { throw 'Expected nine distinct APK paths' }
  $paths = @($lines | ForEach-Object {
    if ($_ -notmatch '^package:(/data/app/[A-Za-z0-9_./=+~-]+\.apk)$') { throw 'Unexpected APK path' }
    $Matches[1]
  })
  $base = @($paths | Where-Object { $_ -match '/base\.apk$' })
  $arm = @($paths | Where-Object { $_ -match '/split_config\.arm64_v8a\.apk$' })
  if ($base.Count -ne 1 -or $arm.Count -ne 1) { throw 'BASE or ARM64 split missing' }
  $info = Read-Adb @('shell','dumpsys','package',$package) | Out-String
  if ($info -notmatch '\bversionCode=555\b') { throw 'Expected build555' }
  $tmp = Join-Path $env:TEMP ('SAOMD-R41-Preflight-' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $tmp | Out-Null
  try {
    Read-Adb @('pull',$base[0],(Join-Path $tmp 'base.apk')) | Out-Host
    Read-Adb @('pull',$arm[0],(Join-Path $tmp 'arm.apk')) | Out-Host
    Check-Hash (Join-Path $tmp 'base.apk') '9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b'
    Check-Hash (Join-Path $tmp 'arm.apk') 'ac06c532f70a1e8964dc1e0a86d41983b69ccebd4498a9dc53896d56abfe8487'
    Write-Host 'PASS: actual 5595 build555, nine APK paths, installed v0.5a BASE and R4 ARM64 hashes match.'
    Write-Host 'PASS: local new R4.1 APK hash matches. READ-ONLY preflight complete; nothing installed.'
  }
  finally { Remove-Item -LiteralPath $tmp -Recurse -Force }
}
```
