[CmdletBinding()]param(
    [switch]$ReviewOnly,
    [switch]$Apply,
    [string]$Adb='C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe',
    [string]$Serial='127.0.0.1:5595',
    [string]$Python='python'
)

$ErrorActionPreference='Stop'
$Package='com.bandainamcoent.saomdeu'
$RepoRoot=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$Prepared=Join-Path $RepoRoot 'prepared\p439'
$ManifestPath=Join-Path $Prepared 'P4.39-CANDIDATE.json'
$Apk=Join-Path $Prepared 'p439-arm64.apk'
$Builder=Join-Path $RepoRoot 'tools\build_p439_town_avatar_correlation_arm64.py'
$Marker=Join-Path $Prepared 'P4.39-INSTALL-ATTEMPTED.txt'

function Guard([bool]$Ok,[string]$Message) {
    if (!$Ok) { throw "STOP: $Message" }
}

function Get-Sha256([string]$Path) {
    (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}

Guard ([bool]($ReviewOnly -xor $Apply)) 'Specify exactly -ReviewOnly OR -Apply'
Guard (Test-Path $ManifestPath) 'Prepare P4.39 first'
Guard (Test-Path $Apk) 'P4.39 candidate missing'

$manifest=Get-Content $ManifestPath -Raw | ConvertFrom-Json
Guard (
    $manifest.scope -eq 'SAOMD-P4.39-read-only-town-avatar-correlation' -and
    $manifest.readOnly -eq $true
) 'Manifest safety mismatch'
Guard ((Get-Sha256 $Apk) -eq $manifest.candidateSha256) 'Candidate SHA mismatch'

$state=((& $Adb -s $Serial get-state 2>$null | Out-String).Trim())
Guard ($state -eq 'device') 'BlueStacks 5595 not connected'

$paths=@(& $Adb -s $Serial shell pm path $Package)
Guard ($paths.Count -eq 9) 'Expected nine installed APK paths'

$arm=($paths | Where-Object { $_ -match 'split_config.arm64_v8a.apk' })
Guard ($null -ne $arm) 'ARM64 split missing'
$arm=$arm.Substring(8)

$source=Join-Path $env:TEMP ('p439-review-'+[guid]::NewGuid()+'.apk')

try {
    & $Adb -s $Serial pull $arm $source | Out-Null
    Guard ($LASTEXITCODE -eq 0) 'Pull failed'
    Guard ((Get-Sha256 $source) -eq $manifest.sourceArm64Sha256) 'Installed source changed since Prepare'

    & $Python $Builder --source-arm64 $source --verify-candidate $Apk
    Guard ($LASTEXITCODE -eq 0) 'Candidate verification failed'
}
finally {
    Remove-Item $source -Force -ErrorAction SilentlyContinue
}

Write-Host 'PASS: exact installed P4.38 ARM64 source verified against P4.39 candidate.'
Write-Host 'PASS: candidate appends read-only boot JS only; BASE/libcocos/seven other splits remain unchanged.'
Write-Host 'PASS: probe performs no backend/wallet/ownership/story mutation.'

if ($ReviewOnly) {
    Write-Host 'PASS: REVIEW ONLY. ZERO installation/game-state changes.'
    exit
}

Guard (-not (Test-Path $Marker)) 'P4.39 install-attempt marker exists; do not retry blindly'

$gamePid=(& $Adb -s $Serial shell pidof $Package 2>$null | Out-String).Trim()
Guard ([string]::IsNullOrWhiteSpace($gamePid)) 'Completely close SAOMD before installation'

$phrase='INSTALL SAOMD P4.39 READ ONLY TOWN AVATAR CORRELATION ON 5595'
$authorization=Read-Host "Type EXACTLY [$phrase]"
Guard ($authorization -eq $phrase) 'Authorization not given'

$remote='/data/local/tmp/saomd-p439-arm64.apk'

try {
    & $Adb -s $Serial push $Apk $remote | Out-Null
    Guard ($LASTEXITCODE -eq 0) 'Push failed'

    $size=(Get-Item $Apk).Length
    'ONE P4.39 install started. DO NOT BLIND RETRY.' | Set-Content $Marker

    $created=& $Adb -s $Serial shell pm install-create -r -t -p $Package -S $size | Out-String
    $match=[regex]::Match($created,'\[(\d+)\]')
    Guard ($match.Success -and $created -match 'Success') 'install-create failed'

    $sessionId=$match.Groups[1].Value
    Write-Host "Created PackageManager inherit session $sessionId"

    $write=& $Adb -s $Serial shell pm install-write -S $size $sessionId split_config.arm64_v8a $remote | Out-String
    Guard ($write -match 'Success') 'install-write failed'

    $commit=& $Adb -s $Serial shell pm install-commit $sessionId | Out-String
    Guard ($commit -match 'Success') 'install-commit failed'

    Write-Host 'PASS: exact P4.39 READ-ONLY ARM64 probe installed through ONE inherited PackageManager session.'
    Write-Host 'PASS: BASE + seven other splits remain inherited unchanged.'
    Write-Host 'DO NOT rerun -Apply.'
    Write-Host 'NEXT: launch SAOMD and run Collect-SAOMD-P4.39-Town-Avatar-Correlation.ps1.'
}
finally {
    & $Adb -s $Serial shell rm -f $remote 2>$null | Out-Null
}
