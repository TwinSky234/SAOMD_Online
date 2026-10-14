[CmdletBinding()]
param(
  [string]$Adb='C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe',
  [string]$KitFolder=(Join-Path $env:USERPROFILE 'Downloads\SAOMD-P4.48.61.3-Menu-Shop-Probe-Position-Fix1')
)
$ErrorActionPreference='Stop'
$Serial='127.0.0.1:5595'
$Package='com.bandainamcoent.saomdeu'
$ExpectedSourceArm='acf00d1aeab11f29963aafb55dc913414fd6fc62a3df3438616470b9c00e6879'
$ExpectedSourceBoot='bfe93d8e2a02a96cbbe3b2029fd88ca9592463aa9091d1c6b1d9d6e785124d55'
$ExpectedCandidateBoot='14567961ea9598de0f0c757409448fc45e997b90ee9e58c1aa29a8edf4b0a449'
$ExpectedCandidateApk='b73116a2493f29851a82508f114d88d3a7d553590bb1662995daa786d0250e4a'
function Guard([bool]$Ok,[string]$Message){if(-not $Ok){throw ('STOP: '+$Message)}}
function Sha([string]$Path){Guard(Test-Path -LiteralPath $Path -PathType Leaf)('Missing '+$Path);(Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()}
Guard (Test-Path -LiteralPath $KitFolder -PathType Container) ('Fix1 kit folder missing: '+$KitFolder)
$PreparedDir=Join-Path $KitFolder 'prepared'
$SourceArm=Join-Path $PreparedDir 'source-p448612-arm64.apk'
$CandidateApk=Join-Path $PreparedDir 'P4.48.61.3-MENU-SHOP-PROBE-POSITION-FIX-arm64.apk'
$ReportPath=Join-Path $PreparedDir 'P4.48.61.3-CANDIDATE.json'
$BuilderPath=Join-Path $KitFolder 'tools\build_p448613_position_fix.py'
Guard (Test-Path -LiteralPath $SourceArm -PathType Leaf) 'Prepared source ARM64 missing.'
Guard (Test-Path -LiteralPath $CandidateApk -PathType Leaf) 'Prepared signed candidate missing.'
Guard (Test-Path -LiteralPath $ReportPath -PathType Leaf) 'Prepared candidate manifest missing.'
Guard (Test-Path -LiteralPath $BuilderPath -PathType Leaf) 'Builder missing.'
$Manifest=Get-Content -LiteralPath $ReportPath -Raw | ConvertFrom-Json
Guard ($Manifest.status -ceq 'SIGNED_PREPARED') 'Candidate manifest is not SIGNED_PREPARED.'
Guard ($Manifest.sourceArm64Sha256 -ceq $ExpectedSourceArm) 'Unexpected source ARM64 in manifest.'
Guard ($Manifest.sourceBootSha256 -ceq $ExpectedSourceBoot) 'Unexpected source boot in manifest.'
Guard ($Manifest.candidateBootSha256 -ceq $ExpectedCandidateBoot) 'Unexpected candidate boot in manifest.'
Guard ($Manifest.signedCandidateSha256 -ceq $ExpectedCandidateApk) 'Unexpected signed candidate in manifest.'
Guard ((Sha $SourceArm) -ceq $ExpectedSourceArm) 'Prepared source ARM64 file hash changed.'
Guard ((Sha $CandidateApk) -ceq $ExpectedCandidateApk) 'Prepared candidate APK hash changed.'
& python $BuilderPath --source $SourceArm --verify-candidate $CandidateApk --report $ReportPath
Guard ($LASTEXITCODE -eq 0) 'Structural verification failed.'
Guard (Test-Path -LiteralPath $Adb -PathType Leaf) ('ADB missing: '+$Adb)
$state=(& $Adb -s $Serial get-state 2>&1 | Out-String).Trim()
Guard ($LASTEXITCODE -eq 0 -and $state -ceq 'device') 'BlueStacks 5595 unavailable.'
$paths=@(& $Adb -s $Serial shell pm path $Package 2>&1 | ForEach-Object {([string]$_).Trim()})
$remoteArmPaths=@($paths | Where-Object {$_ -cmatch '^package:(/.*/split_config\.arm64_v8a\.apk)$'} | ForEach-Object {$matches[1]})
Guard ($remoteArmPaths.Count -eq 1) 'Installed ARM64 path ambiguous.'
$tmp=Join-Path $env:TEMP ('p448613-review-fix2-'+[guid]::NewGuid().ToString('N')+'.apk')
try {
  & $Adb -s $Serial pull $remoteArmPaths[0] $tmp | Out-Null
  Guard ($LASTEXITCODE -eq 0 -and (Test-Path -LiteralPath $tmp -PathType Leaf)) 'Installed ARM64 pull failed.'
  Guard ((Sha $tmp) -ceq $ExpectedSourceArm) 'Installed ARM64 changed since Prepare.'
} finally { Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue }
Write-Host 'PASS: exact installed P4.48.61.2 ARM64 still matches the prepared source.'
Write-Host ('PASS: source ARM64 SHA256 '+$ExpectedSourceArm)
Write-Host ('PASS: source boot SHA256  '+$ExpectedSourceBoot)
Write-Host ('PASS: candidate boot SHA256 '+$ExpectedCandidateBoot)
Write-Host ('PASS: candidate APK SHA256  '+$ExpectedCandidateApk)
Write-Host 'PASS: structural verification completed using the actual report PATH (Fix2).'
Write-Host 'PASS: P4.48.61.3 remains READ-ONLY and is inserted before the proven P4.48.59 execution anchor.'
Write-Host 'REVIEW ONLY: ZERO installation/game-state/backend changes.'
