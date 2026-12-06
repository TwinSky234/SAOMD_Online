<#
M8 Scout read-only preview candidate. Pinned EU555 / BlueStacks 5595 only.
ReviewOnly never installs. Apply repeats preflight then one inherited BASE+ARM64
session after exact typed approval. No uninstall, data clearing, backend draw,
automatic retry or rollback. A permanent local attempt marker prevents repeats.
#>
[CmdletBinding()]
param(
  [switch]$ReviewOnly,
  [switch]$Apply,
  [string]$Adb='C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe'
)
$ErrorActionPreference='Stop'
$Serial='127.0.0.1:5595'
$PackageName='com.bandainamcoent.saomdeu'
$BaseSha='9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b'
$OriginalR5Sha='e7145e9efb828477f6e88f9e08d3ce2ba7b54c9725a5baff922b9d1ea25a68ab'
$BaseCandidateSha='4eac352ff5922128a8ba80c9c1a4b5550903a894da5fb7615f0da7e54bf98987'
$BaseCandidate=Join-Path $PSScriptRoot 'm8-base.apk'
$AttemptMarker=Join-Path $PSScriptRoot 'M8-INSTALL-ATTEMPTED.txt'
$CandidateSha='50dbbdbe04e181727bcdcb255bc2650b75458116ae5b560d421e015ffa2cc618'
$CertSha='1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953'
$Candidate=Join-Path $PSScriptRoot 'm8-arm64.apk'
$Attempted=$false
function Guard([bool]$condition,[string]$message) {
  if(-not $condition){throw ('STOP: '+$message)}
}
function Sha([string]$filename) {
  Guard (Test-Path -LiteralPath $filename -PathType Leaf) ('Missing file '+$filename)
  return (Get-FileHash -LiteralPath $filename -Algorithm SHA256).Hash.ToLowerInvariant()
}
function Signer([string]$filename) {
  $output=(& keytool -printcert -jarfile $filename 2>&1 | Out-String)
  Guard ($LASTEXITCODE -eq 0) ('Could not examine APK signing certificate: '+$filename)
  $matchesFound=[regex]::Matches($output,'(?m)^\s*SHA256:\s*([0-9a-fA-F:]{64,95})\s*$')
  Guard ($matchesFound.Count -eq 1) 'APK signing certificate must be unambiguous'
  $value=$matchesFound[0].Groups[1].Value.Replace(':','').ToLowerInvariant()
  Guard ($value -cmatch '^[0-9a-f]{64}$') 'Invalid APK signing fingerprint'
  return $value
}
function Device() {
  $state=(& $Adb -s $Serial get-state 2>&1 | Out-String).Trim()
  Guard ($LASTEXITCODE -eq 0 -and $state -ceq 'device') 'BlueStacks 5595 not already connected (no automatic adb connect)'
  $reported=(& $Adb -s $Serial get-serialno 2>&1 | Out-String).Trim()
  Guard ($LASTEXITCODE -eq 0 -and $reported -ceq $Serial) 'Unexpected ADB serial'
  $sdk=(& $Adb -s $Serial shell getprop ro.build.version.sdk 2>&1 | Out-String).Trim()
  Guard ($LASTEXITCODE -eq 0 -and $sdk -match '^\d+$' -and [int]$sdk -ge 28) 'M8 requires Android API28 or newer'
  $description=(& $Adb -s $Serial shell dumpsys package $PackageName 2>&1 | Out-String)
  Guard ($LASTEXITCODE -eq 0 -and $description.Contains('Package ['+$PackageName+']') -and $description -match '\bversionCode=555\b') 'Wrong installed game or versionCode (requires EU build555)'
}
function Paths() {
  $raw=@(& $Adb -s $Serial shell pm path $PackageName 2>&1)
  Guard ($LASTEXITCODE -eq 0) 'ADB pm path failed'
  $found=@()
  foreach($line in $raw) {
    $value=([string]$line).Trim()
    Guard ($value -cmatch '^package:(/.+\.apk)$') ('Unexpected pm path line: '+$value)
    $found+=$matches[1]
  }
  Guard ($found.Count -eq 9 -and @($found | Select-Object -Unique).Count -eq 9) 'Expected EXACTLY nine installed package APK paths'
  Guard (@($found | Where-Object {$_ -cmatch '/base\.apk$'}).Count -eq 1) 'Installed BASE not unique'
  Guard (@($found | Where-Object {$_ -cmatch '/split_config\.arm64_v8a\.apk$'}).Count -eq 1) 'Installed ARM64 split not unique'
  return $found
}
function Pull([string]$remote,[string]$local,[string]$scratch,[string]$label) {
  Guard ($remote -cmatch '^/data/app/[A-Za-z0-9_./+=~-]+\.apk$') ('Unexpected installed '+$label+' path')
  Guard (-not $local.Contains('"')) ('Unsafe local output '+$label)
  $stdout=Join-Path $scratch ('pull-'+$label+'-stdout.txt')
  $stderr=Join-Path $scratch ('pull-'+$label+'-stderr.txt')
  $arguments='-s "'+$Serial+'" pull "'+$remote+'" "'+$local+'"'
  $process=Start-Process -FilePath $Adb -ArgumentList $arguments -NoNewWindow -Wait -PassThru -RedirectStandardOutput $stdout -RedirectStandardError $stderr
  Guard ($null -ne $process -and $process.ExitCode -eq 0 -and (Test-Path -LiteralPath $local -PathType Leaf)) ('Read-only pull failed: '+$label)
}
function Preflight([bool]$afterInstall) {
  Device
  $installed=@(Paths)
  $base=@($installed | Where-Object {$_ -cmatch '/base\.apk$'})[0]
  $arm=@($installed | Where-Object {$_ -cmatch '/split_config\.arm64_v8a\.apk$'})[0]
  $folder=Join-Path ([IO.Path]::GetTempPath()) ('saomd-r5-hash-review-'+[guid]::NewGuid().ToString('N'))
  [void](New-Item -ItemType Directory -Path $folder -ErrorAction Stop)
  try {
    $baseFile=Join-Path $folder 'actual-base.apk'
    $armFile=Join-Path $folder 'actual-arm64.apk'
    Pull $base $baseFile $folder 'BASE'
    Pull $arm $armFile $folder 'ARM64'
    $baseHash=Sha $baseFile
    $armHash=Sha $armFile
    if($afterInstall) {
      Guard ($baseHash -ceq $BaseCandidateSha) 'Post-install BASE SHA does not match signed M8 candidate'
    } else {
      Guard ($baseHash -ceq $BaseSha) 'Installed original signed v0.5a BASE SHA mismatch'
    }
    Guard ((Signer $baseFile) -ceq $CertSha) 'Installed BASE signing certificate mismatch'
    Guard ((Signer $armFile) -ceq $CertSha) 'Installed ARM64 signing certificate mismatch'
    if($afterInstall) {
      Guard ($armHash -ceq $CandidateSha) 'Post-install ARM64 bytes do not match signed M8 candidate'
    } else {
      Guard ($armHash -ceq $OriginalR5Sha) ('Unexpected previous ARM64 SHA '+$armHash+'; refusing to overwrite an unknown installation or reinstall this candidate')
    }
    Write-Host ('PASS: exact nine splits; BASE '+$baseHash+'; ARM64 '+$armHash)
    return [pscustomobject]@{Paths=$installed;ArmSha=$armHash;BaseSha=$baseHash}
  }
  finally {Remove-Item -LiteralPath $folder -Recurse -Force -ErrorAction SilentlyContinue}
}
Guard ([bool]($ReviewOnly -xor $Apply)) 'Specify EXACTLY -ReviewOnly OR -Apply'
Guard (Test-Path -LiteralPath $Adb -PathType Leaf) ('Missing adb.exe: '+$Adb)
Guard ($null -ne (Get-Command keytool -ErrorAction SilentlyContinue)) 'Java JDK keytool missing from PATH'
Guard ((Sha $Candidate) -ceq $CandidateSha) 'Signed candidate APK SHA256 mismatch'
Guard ((Signer $Candidate) -ceq $CertSha) 'Signed candidate certificate differs from installed game'
Guard ((Sha $BaseCandidate) -ceq $BaseCandidateSha) 'Signed M8 BASE SHA mismatch'
Guard ((Signer $BaseCandidate) -ceq $CertSha) 'Signed M8 BASE certificate mismatch'
if($Apply){Guard (-not (Test-Path -LiteralPath $AttemptMarker)) 'An M8 install was already attempted. Do not retry; keep logs.'}
Write-Host 'Both M8 SIGNED TEST candidates verified; NO installation has been attempted.'
$before=Preflight $false
if($ReviewOnly) {
  Write-Host 'PASS: READ-ONLY REVIEW. No APK installation, no backend/player/save changes.'
  Write-Host 'To test this candidate, separately run this script with -Apply. Do not run -Apply more than once.'
  exit 0
}
Write-Warning 'M8 TEST BUILD: real Android Scout menu and new-owner gameplay remain unverified. Server paid Scout is disabled for the first preview.'
Write-Warning 'This updates BASE plus ARM64 in one inherited session; the other seven splits and app data must remain intact.'
Write-Warning 'The installer NEVER uninstalls, clears data, retries or rolls back. Close the game from the BlueStacks interface first.'
$phrase='INSTALL SAOMD M8 SCOUT PREVIEW ON 5595'
$approval=Read-Host ('Type EXACTLY ['+$phrase+'] to authorize ONE inherited BASE plus ARM64 update')
Guard ($approval -ceq $phrase) 'Typed installation authorization was not given; no install attempted'
Guard ((Sha $Candidate) -ceq $CandidateSha -and (Signer $Candidate) -ceq $CertSha -and (Sha $BaseCandidate) -ceq $BaseCandidateSha -and (Signer $BaseCandidate) -ceq $CertSha) 'Candidate changed since review'
# Repeat a FULL BASE/ARM64 read-only hash preflight after interactive approval,
# so a delayed prompt cannot silently install over a different package state.
$gamePid=(& $Adb -s $Serial shell pidof $PackageName 2>$null | Out-String).Trim()
Guard ([string]::IsNullOrWhiteSpace($gamePid)) 'Close SAOMD before installation; game process is still running'
$fresh=Preflight $false
$preUpdatePaths=@($fresh.Paths)
$priorNames=@($preUpdatePaths | ForEach-Object {($_ -split '/')[-1]} | Sort-Object)
$reports=Join-Path $PSScriptRoot 'reports'
if(-not (Test-Path -LiteralPath $reports -PathType Container)) {
  [void](New-Item -ItemType Directory -Path $reports -ErrorAction Stop)
}
$identifier=(Get-Date -Format 'yyyyMMdd-HHmmss')+'-'+[guid]::NewGuid().ToString('N').Substring(0,8)
$out=Join-Path $reports ('M8-install-'+$identifier+'-stdout.txt')
$err=Join-Path $reports ('M8-install-'+$identifier+'-stderr.txt')
try {
  # Exactly one inherited BASE+ARM64 session. Preserve the other seven splits.
  $arguments='-s "'+$Serial+'" install-multiple -r -p "'+$PackageName+'" "'+$BaseCandidate+'" "'+$Candidate+'"'
  # Persist intent BEFORE starting adb. Never retry an uncertain installation.
  Guard (-not (Test-Path -LiteralPath $AttemptMarker)) 'M8 attempt marker already exists'
  $stream=[IO.File]::Open($AttemptMarker,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
  try {
    $markerBytes=[Text.Encoding]::UTF8.GetBytes('One M8 install attempt started. Keep installer logs. Do not delete this marker to retry.')
    $stream.Write($markerBytes,0,$markerBytes.Length)
    $stream.Flush()
  } finally {$stream.Dispose()}
  $Attempted=$true
  $result=Start-Process -FilePath $Adb -ArgumentList $arguments -NoNewWindow -Wait -PassThru -RedirectStandardOutput $out -RedirectStandardError $err
  $combined=(Get-Content -LiteralPath $out -Raw -ErrorAction SilentlyContinue)+"`n"+(Get-Content -LiteralPath $err -Raw -ErrorAction SilentlyContinue)
  Guard ($null -ne $result -and $result.ExitCode -eq 0 -and $combined -match '(?m)^\s*Success\s*$' -and $combined -notmatch '(?i)Failure\s*\[') 'One install did not uniquely report SUCCESS; DO NOT RETRY, keep logs'
  $after=Preflight $true
  $afterNames=@($after.Paths | ForEach-Object {($_ -split '/')[-1]} | Sort-Object)
  Guard (($priorNames -join '|') -ceq ($afterNames -join '|')) 'Installed nine-split names changed after update; no automatic rollback'
  Write-Host 'PASS: ONE signed M8 test BASE plus ARM64 update installed on pinned 5595.'
  Write-Host 'PASS: nine installed split names preserved; signed M8 BASE and ARM64 hashes and certificates verified.'
  Write-Host 'Do NOT rerun -Apply. Launch SAOMD fresh, inspect Town, Kirito-only roster and default Scout menu; use Collect-SAOMD-M8-Early-Boot.ps1. Paid draws remain disabled.'
  Write-Host ('Installer output saved under '+$reports)
}
catch {
  if($Attempted) {
    Write-Warning ('ADB install MAY HAVE STARTED. NO RETRY OR UNINSTALL. Save both files: '+$out+' / '+$err)
  }
  throw
}
