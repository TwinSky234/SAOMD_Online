[CmdletBinding()]
param([string]$Adb='C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe')
$ErrorActionPreference='Stop'
$Serial='127.0.0.1:5595';$Package='com.bandainamcoent.saomdeu'
function Guard([bool]$Ok,[string]$Message){if(-not $Ok){throw ('STOP: '+$Message)}}
function Sha([string]$Path){Guard(Test-Path -LiteralPath $Path -PathType Leaf)('Missing '+$Path);(Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()}
$P=Join-Path $PSScriptRoot 'prepared\p44861'
$Source=Join-Path $P 'source-p44860-arm64.apk';$Candidate=Join-Path $P 'P4.48.61-MENU-SHOP-READONLY-PROBE-arm64.apk';$Report=Join-Path $P 'P4.48.61-CANDIDATE.json'
Guard(Test-Path $Source)'Run Prepare first';Guard(Test-Path $Candidate)'Signed candidate missing';Guard(Test-Path $Report)'Candidate manifest missing'
$m=Get-Content $Report -Raw|ConvertFrom-Json
Guard($m.status -ceq 'SIGNED_PREPARED')'Candidate status is not SIGNED_PREPARED'
Guard((Sha $Source)-ceq $m.sourceArm64Sha256)'Captured P4.48.60 source changed'
Guard((Sha $Candidate)-ceq $m.signedCandidateSha256)'Signed candidate changed'
& python (Join-Path $PSScriptRoot '..\build_p44861_menu_shop_probe.py') --source $Source --verify-candidate $Candidate --report $Report
Guard($LASTEXITCODE -eq 0)'Candidate structural review failed'
Guard(Test-Path -LiteralPath $Adb -PathType Leaf)('ADB missing '+$Adb)
$state=(& $Adb -s $Serial get-state 2>&1|Out-String).Trim();Guard($LASTEXITCODE-eq 0-and $state-ceq 'device')'5595 unavailable'
$paths=@(& $Adb -s $Serial shell pm path $Package 2>&1|ForEach-Object{([string]$_).Trim()})
$arm=@($paths|Where-Object{$_ -cmatch '^package:(/.*/split_config\.arm64_v8a\.apk)$'}|ForEach-Object{$matches[1]})
Guard($arm.Count -eq 1)'Installed ARM64 path ambiguous'
$tmp=Join-Path $env:TEMP ('p44861-review-'+[guid]::NewGuid().ToString('N')+'.apk')
try{
 & $Adb -s $Serial pull $arm[0] $tmp|Out-Null;Guard($LASTEXITCODE-eq 0)'Installed ARM64 pull failed'
 Guard((Sha $tmp)-ceq $m.sourceArm64Sha256)'Installed ARM64 changed since Prepare; rerun Prepare instead of installing this candidate'
}finally{Remove-Item $tmp -Force -ErrorAction SilentlyContinue}
Write-Host 'PASS: exact current installed P4.48.60 source still matches the captured baseline.'
Write-Host 'PASS: P4.48.61 changes only libsaomd_boot.js.so by preserving the exact installed boot as a byte-for-byte prefix and appending one READ-ONLY probe.'
Write-Host 'PASS: libcocos/Gadget/config/manifest are unchanged; BASE is not part of this update.'
Write-Host 'PASS: probe does NOT replace retval/registers/arguments or write game/backend/save/wallet/ownership/Scout/MULTI state.'
Write-Host 'REVIEW ONLY: no installation occurred.'
