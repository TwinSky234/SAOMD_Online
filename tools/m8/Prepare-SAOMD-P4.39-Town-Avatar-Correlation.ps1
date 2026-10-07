[CmdletBinding()]param(
    [string]$Adb='C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe',
    [string]$Serial='127.0.0.1:5595',
    [string]$Python='python'
)

$ErrorActionPreference='Stop'
$Package='com.bandainamcoent.saomdeu'
$RepoRoot=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$Builder=Join-Path $RepoRoot 'tools\build_p439_town_avatar_correlation_arm64.py'
$Prepared=Join-Path $RepoRoot 'prepared\p439'
$Unsigned=Join-Path $Prepared 'unsigned\p439-arm64.apk'
$Candidate=Join-Path $Prepared 'p439-arm64.apk'
$Manifest=Join-Path $Prepared 'P4.39-CANDIDATE.json'

$SignerSha='e1299fd6fcf4da527dd53735b56127e8ea922a321128123b9c32d619bba1d835'
$SignerUrl='https://github.com/patrickfav/uber-apk-signer/releases/download/v1.3.0/uber-apk-signer-1.3.0.jar'

function Guard([bool]$Ok,[string]$Message) {
    if (!$Ok) { throw "STOP: $Message" }
}

function Get-Sha256([string]$Path) {
    (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}

Guard (Test-Path $Adb) 'ADB missing'
Guard (Test-Path $Builder) 'P4.39 builder missing'

if (Test-Path $Manifest) {
    throw 'STOP: P4.39 completed candidate already exists; do not mix candidates'
}

Remove-Item $Prepared -Recurse -Force -ErrorAction SilentlyContinue

$state=((& $Adb -s $Serial get-state 2>$null | Out-String).Trim())
Guard ($state -eq 'device') 'BlueStacks 5595 not connected'

$dump=& $Adb -s $Serial shell dumpsys package $Package | Out-String
Guard ($dump -match 'versionCode=555') 'Wrong package/version'

$paths=@(& $Adb -s $Serial shell pm path $Package)
Guard ($paths.Count -eq 9) 'Expected nine installed APK paths'

$arm=($paths | Where-Object { $_ -match 'split_config.arm64_v8a.apk' })
Guard ($null -ne $arm) 'ARM64 split missing'
$arm=$arm.Substring(8)

New-Item -ItemType Directory -Force -Path (Split-Path $Unsigned) | Out-Null
$source=Join-Path $env:TEMP ('p439-source-'+[guid]::NewGuid()+'.apk')

try {
    & $Adb -s $Serial pull $arm $source | Out-Null
    Guard ($LASTEXITCODE -eq 0) 'Pull ARM64 failed'

    & $Python $Builder --source-arm64 $source --output-unsigned $Unsigned
    Guard ($LASTEXITCODE -eq 0) 'Build P4.39 failed'

    $tool=Join-Path $RepoRoot '.p426-tools'
    New-Item -ItemType Directory -Force -Path $tool | Out-Null
    $jar=Join-Path $tool 'uber-apk-signer-1.3.0.jar'

    if (!(Test-Path $jar)) {
        Invoke-WebRequest -UseBasicParsing $SignerUrl -OutFile $jar
    }
    Guard ((Get-Sha256 $jar) -eq $SignerSha) 'Signer jar SHA mismatch'

    $signedDir=Join-Path $Prepared 'signed'
    Remove-Item $signedDir -Recurse -Force -ErrorAction SilentlyContinue
    New-Item -ItemType Directory -Force -Path $signedDir | Out-Null

    $process=Start-Process -FilePath 'java' -ArgumentList @(
        '-jar',$jar,
        '--apks',(Split-Path $Unsigned),
        '--out',$signedDir,
        '--allowResign'
    ) -Wait -PassThru -NoNewWindow

    Guard ($process.ExitCode -eq 0) 'Signing failed'

    $signed=@(Get-ChildItem $signedDir -Filter '*.apk' -Recurse)
    Guard ($signed.Count -eq 1) 'Expected one signed APK'
    Copy-Item $signed[0].FullName $Candidate

    $verifyReport=Join-Path $Prepared 'P4.39-VERIFY.json'
    & $Python $Builder --source-arm64 $source --verify-candidate $Candidate --report $verifyReport
    Guard ($LASTEXITCODE -eq 0) 'Signed verification failed'

    $vr=Get-Content $verifyReport -Raw | ConvertFrom-Json

    [ordered]@{
        scope='SAOMD-P4.39-read-only-town-avatar-correlation'
        build=555
        targetSerial=$Serial
        sourceArm64Sha256=(Get-Sha256 $source)
        candidateSha256=(Get-Sha256 $Candidate)
        sourceBootSha256=$vr.sourceBootSha256
        patchedBootSha256=$vr.patchedBootSha256
        probeSha256=$vr.probeSha256
        readOnly=$true
        changedInstalledMembers=@('split_config.arm64_v8a')
        baseChanged=$false
        libcocosChanged=$false
    } | ConvertTo-Json -Depth 5 | Set-Content $Manifest -Encoding UTF8

    Write-Host 'PASS: exact installed P4.38 ARM64 lineage accepted.'
    Write-Host 'PASS: P4.39 appends READ-ONLY Town-avatar correlation probe only.'
    Write-Host 'PASS: BASE and P4.33 libcocos are unchanged.'
    Write-Host ('PASS: signed ARM64 SHA256 '+(Get-Sha256 $Candidate))
    Write-Host 'PASS: ZERO installation/game-state changes during preparation.'
    Write-Host 'NEXT: Install-SAOMD-P4.39-Town-Avatar-Correlation.ps1 -ReviewOnly'
}
finally {
    Remove-Item $source -Force -ErrorAction SilentlyContinue
}
