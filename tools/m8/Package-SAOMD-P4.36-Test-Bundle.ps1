[CmdletBinding()]
param(
  [string]$RepoRoot=(Split-Path -Parent (Split-Path -Parent $PSScriptRoot))
)
$ErrorActionPreference='Stop'
$Prepared=Join-Path $RepoRoot 'prepared\p436'
$Base=Join-Path $Prepared 'p436-base.apk'
$Arm=Join-Path $Prepared 'p436-arm64.apk'
$Manifest=Join-Path $Prepared 'P4.36-CANDIDATE.json'
$Install=Join-Path $RepoRoot 'tools\m8\Install-SAOMD-P4.36-Registered-Story.ps1'
$Collect=Join-Path $RepoRoot 'tools\m8\Collect-SAOMD-P4.36-Registered-Story.ps1'
$Bundle=Join-Path $Prepared 'SAOMD-P4.36-REGISTERED-STORY-TEST-BUNDLE.zip'

function Guard([bool]$Ok,[string]$Message){if(-not $Ok){throw ('STOP: '+$Message)}}
function Sha([string]$Path){Guard(Test-Path -LiteralPath $Path -PathType Leaf)('Missing file: '+$Path);(Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()}

foreach($path in @($Base,$Arm,$Manifest,$Install,$Collect)){
  Guard(Test-Path -LiteralPath $path -PathType Leaf)('Missing prepared P4.36 artifact: '+$path)
}
Guard(-not(Test-Path -LiteralPath $Bundle))'P4.36 bundle already exists; refuse overwrite'

$m=Get-Content -LiteralPath $Manifest -Raw|ConvertFrom-Json
Guard($m.scope -ceq 'SAOMD-P4.36-registered-main-story')'P4.36 manifest scope mismatch'
Guard((Sha $Base) -ceq [string]$m.baseCandidateSha256)'P4.36 BASE hash mismatch'
Guard((Sha $Arm) -ceq [string]$m.arm64CandidateSha256)'P4.36 ARM64 hash mismatch'
Guard($m.backendSchemaDeployed -eq $true -and [int]$m.backendApiVersion -eq 28)'P4.36 backend deployment metadata mismatch'
Guard($m.directLocalStorage -eq $false)'P4.36 must not use direct LocalStorage'
Guard($m.walletModified -eq $false -and $m.ownershipModified -eq $false -and
      $m.scoutModified -eq $false -and $m.rosterModified -eq $false)'P4.36 unrelated-system scope mismatch'

$readme=Join-Path $Prepared 'TEST-BUNDLE-README.txt'
@"
SAOMD P4.36 Registered Main Story — TEST BUNDLE

This bundle was generated from the exact currently installed stable P4.26 BASE
and recovered P4.34.1/P4.33 ARM64 lineage on BlueStacks 5595.

Files:
- p436-base.apk
- p436-arm64.apk
- P4.36-CANDIDATE.json
- Install-SAOMD-P4.36-Registered-Story.ps1
- Collect-SAOMD-P4.36-Registered-Story.ps1

IMPORTANT
- Do not uninstall SAOMD.
- Do not Clear Data.
- Install only through the guarded inherited-package installer.
- Run ReviewOnly first.
- The other seven installed splits are inherited from the current package.
- P4.36 uses registered backend story progression; it does not use the failed
  P4.35 direct LocalStorage Mission-unlock path.

BASE SHA256: $($m.baseCandidateSha256)
ARM64 SHA256: $($m.arm64CandidateSha256)
Certificate SHA256: $($m.certificateSha256)
Backend API: saomd-api v$($m.backendApiVersion)
"@ | Set-Content -LiteralPath $readme -Encoding UTF8

try{
  Compress-Archive -LiteralPath @($Base,$Arm,$Manifest,$Install,$Collect,$readme) -DestinationPath $Bundle -CompressionLevel Optimal
  Guard(Test-Path -LiteralPath $Bundle -PathType Leaf)'Bundle was not created'
  Write-Host 'PASS: P4.36 signed candidate hashes verified against manifest.'
  Write-Host ('PASS: test bundle created: '+$Bundle)
  Write-Host ('PASS: bundle SHA256 '+(Sha $Bundle))
}finally{
  Remove-Item -LiteralPath $readme -Force -ErrorAction SilentlyContinue
}
