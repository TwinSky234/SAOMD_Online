param(
    [Parameter(Mandatory=$true)][string]$TokenFile,
    [string]$Serial = '127.0.0.1:5555',
    [string]$Adb = "$env:ProgramFiles\BlueStacks_nxt\HD-Adb.exe",
    [string]$Python = 'python',
    [string]$Output = 'client-capture.jsonl',
    [ValidateRange(10,1800)][int]$Seconds = 180,
    [string]$StopFile = '',
    [switch]$NativeCodecTest,
    [switch]$QuestProgressProbe,
    [switch]$ScoutPreview,
    [switch]$ScoutResultPreview,
    [switch]$LiveScout,
    [switch]$BannerArtPreview,
    [ValidateRange(0,1000)][int]$ArtPage = 0,
    [string]$JournalFile = 'scout-live-journal.sqlite'
)
$ErrorActionPreference = 'Stop'

# Always resolve the Python package from this helper's own repository root.
# Without this, "python -m tools.capture_client" can silently import an older
# tools package from the caller's working directory.
$CallerRoot = (Get-Location).Path
$HelperRoot = Split-Path -Parent $PSScriptRoot

function Resolve-CallerPath([string]$Value) {
    if ([IO.Path]::IsPathRooted($Value)) { return [IO.Path]::GetFullPath($Value) }
    return [IO.Path]::GetFullPath((Join-Path $CallerRoot $Value))
}

$Output = Resolve-CallerPath $Output
$JournalFile = Resolve-CallerPath $JournalFile
if ($StopFile) { $StopFile = Resolve-CallerPath $StopFile }

if ($ArtPage -gt 0 -and -not $LiveScout) { $BannerArtPreview = $true }
if ($BannerArtPreview -and ($LiveScout -or $ScoutResultPreview)) {
    throw 'Artwork preview cannot be combined with draw modes.'
}
if ($QuestProgressProbe -and ($ScoutPreview -or $ScoutResultPreview -or $LiveScout -or $BannerArtPreview -or $NativeCodecTest)) {
    throw 'Quest progress probe cannot be combined with Scout/art/native-codec modes.'
}
if ($BannerArtPreview) { $ScoutPreview = $true }
if ($LiveScout -and $ScoutResultPreview) { throw 'Choose live Scout or fixed preview, not both.' }
if ($ScoutResultPreview -or $LiveScout) { $ScoutPreview = $true }

$NeedsFreshGadget = ($ScoutPreview -or $QuestProgressProbe)

if (-not (Test-Path -LiteralPath $Adb)) { throw 'BlueStacks ADB executable was not found.' }
if (-not (Test-Path -LiteralPath $TokenFile)) { throw 'Gadget token file was not found.' }
if (Test-Path -LiteralPath $Output) { throw 'Choose a new capture output path.' }
if (-not $StopFile) { $StopFile = "$Output.stop" }
if (Test-Path -LiteralPath $StopFile) { throw 'Stop file already exists; choose a new capture output or StopFile path.' }

& $Adb connect $Serial
if ($LASTEXITCODE -ne 0) { throw 'ADB connection failed.' }

& $Adb -s $Serial forward --no-rebind tcp:27042 tcp:27042
if ($LASTEXITCODE -ne 0) {
    throw 'Port 27042 is already forwarded or unavailable; no existing mapping was changed.'
}

try {
    if ($NeedsFreshGadget) {
        # Gadget uses interaction.type=listen and on_load=wait. Once a previous
        # diagnostic session resumes the process, that startup wait is gone.
        # Always start interactive probes from a newly launched SAOMD process.
        & $Adb -s $Serial shell am force-stop com.bandainamcoent.saomdeu
        if ($LASTEXITCODE -ne 0) { throw 'Could not stop SAOMD before fresh Gadget startup.' }
        Start-Sleep -Milliseconds 500

        $stillRunning = (& $Adb -s $Serial shell pidof com.bandainamcoent.saomdeu 2>$null | Out-String).Trim()
        if ($stillRunning) {
            throw ('SAOMD did not fully stop before Gadget startup: ' + $stillRunning)
        }
    }

    if ($ScoutPreview) {
        if ($LiveScout) {
            $DreamStage = Join-Path $HelperRoot 'assets\dream_stage_default.jpg'
            if (-not (Test-Path -LiteralPath $DreamStage)) {
                throw 'Dream Stage image is missing; extract the complete helper overlay.'
            }
            $DreamStageDir = '/sdcard/Android/data/com.bandainamcoent.saomdeu/files/personal-scout'
            & $Adb -s $Serial shell mkdir -p $DreamStageDir
            if ($LASTEXITCODE -ne 0) { throw 'Could not create the Dream Stage artwork directory.' }
            & $Adb -s $Serial push $DreamStage "$DreamStageDir/dream_stage_default.jpg"
            if ($LASTEXITCODE -ne 0) { throw 'Could not install the Dream Stage artwork.' }
            Write-Host 'Live Scout restarts the test app. Each Personal Scout confirmation can spend backend diamonds.'
            Write-Host 'Dream Stage is always available. All currently scheduled Scouts are shown together; ArtPage is ignored in live mode.'
        }
        else {
            Write-Host 'Preview mode restarts the app on the selected instance. Backend draws are disabled.'
        }
    }

    if ($QuestProgressProbe) {
        Write-Host 'P4.34 quest progression probe is READ ONLY. No APK installation/backend/save/wallet/ownership change is performed.'
        Write-Host 'SAOMD was force-stopped only to recreate Gadget''s on_load=wait listener.'
        Write-Host 'Launching the original AppActivity automatically so there is no manual startup race.'
        & $Adb -s $Serial shell am start -n 'com.bandainamcoent.saomdeu/org.cocos2dx.cpp.AppActivity'
        if ($LASTEXITCODE -ne 0) { throw 'Could not launch SAOMD AppActivity for the fresh Gadget session.' }

        $probePid = ''
        $pidDeadline = (Get-Date).AddSeconds(8)
        do {
            Start-Sleep -Milliseconds 250
            $probePid = (& $Adb -s $Serial shell pidof com.bandainamcoent.saomdeu 2>$null | Out-String).Trim()
        } while ($probePid -notmatch '^[0-9]+
    $captureOptions = @()
    if ($ScoutPreview) { $captureOptions += '--scout-preview' }
    if ($ScoutResultPreview) { $captureOptions += '--scout-result-preview' }
    if ($LiveScout) { $captureOptions += @('--live-scout', '--journal-file', $JournalFile, '--device-profile', $Serial) }
    if ($ArtPage -gt 0) { $captureOptions += @('--art-page', [string]$ArtPage) }
    if ($BannerArtPreview) { $captureOptions += '--banner-art-preview' }
    if ($NativeCodecTest) { $captureOptions += '--native-codec-test' }
    if ($QuestProgressProbe) { $captureOptions += '--quest-progress-probe' }

    Write-Host "Helper root: $HelperRoot"
    Push-Location $HelperRoot
    try {
        & $Python -X utf8 -m tools.capture_client --gadget --remote 127.0.0.1:27042 --token-file $TokenFile --output $Output --seconds $Seconds --stop-file $StopFile @captureOptions
        if ($LASTEXITCODE -ne 0) { throw 'Diagnostic connection failed; see the error above.' }
    }
    finally {
        Pop-Location
    }
}
finally {
    if ($ScoutPreview) {
        & $Adb -s $Serial shell am force-stop com.bandainamcoent.saomdeu
    }
    & $Adb -s $Serial forward --remove tcp:27042
}
 -and (Get-Date) -lt $pidDeadline)

        if ($probePid -notmatch '^[0-9]+
    $captureOptions = @()
    if ($ScoutPreview) { $captureOptions += '--scout-preview' }
    if ($ScoutResultPreview) { $captureOptions += '--scout-result-preview' }
    if ($LiveScout) { $captureOptions += @('--live-scout', '--journal-file', $JournalFile, '--device-profile', $Serial) }
    if ($ArtPage -gt 0) { $captureOptions += @('--art-page', [string]$ArtPage) }
    if ($BannerArtPreview) { $captureOptions += '--banner-art-preview' }
    if ($NativeCodecTest) { $captureOptions += '--native-codec-test' }
    if ($QuestProgressProbe) { $captureOptions += '--quest-progress-probe' }

    Write-Host "Helper root: $HelperRoot"
    Push-Location $HelperRoot
    try {
        & $Python -X utf8 -m tools.capture_client --gadget --remote 127.0.0.1:27042 --token-file $TokenFile --output $Output --seconds $Seconds --stop-file $StopFile @captureOptions
        if ($LASTEXITCODE -ne 0) { throw 'Diagnostic connection failed; see the error above.' }
    }
    finally {
        Pop-Location
    }
}
finally {
    if ($ScoutPreview) {
        & $Adb -s $Serial shell am force-stop com.bandainamcoent.saomdeu
    }
    & $Adb -s $Serial forward --remove tcp:27042
}
) {
            throw 'SAOMD process did not appear after automatic launch.'
        }
        Write-Host ('Fresh SAOMD PID: ' + $probePid + '. Waiting for Gadget listener...')
        Start-Sleep -Milliseconds 700
    }
    else {
        Write-Host 'Start the diagnostic test app in the selected test instance. No APK installation is performed.'
        [void](Read-Host 'Press Enter only after SAOMD has been launched and is waiting at startup')

        if ($NeedsFreshGadget) {
            $probePid = (& $Adb -s $Serial shell pidof com.bandainamcoent.saomdeu 2>$null | Out-String).Trim()
            if ($probePid -notmatch '^[0-9]+
    $captureOptions = @()
    if ($ScoutPreview) { $captureOptions += '--scout-preview' }
    if ($ScoutResultPreview) { $captureOptions += '--scout-result-preview' }
    if ($LiveScout) { $captureOptions += @('--live-scout', '--journal-file', $JournalFile, '--device-profile', $Serial) }
    if ($ArtPage -gt 0) { $captureOptions += @('--art-page', [string]$ArtPage) }
    if ($BannerArtPreview) { $captureOptions += '--banner-art-preview' }
    if ($NativeCodecTest) { $captureOptions += '--native-codec-test' }
    if ($QuestProgressProbe) { $captureOptions += '--quest-progress-probe' }

    Write-Host "Helper root: $HelperRoot"
    Push-Location $HelperRoot
    try {
        & $Python -X utf8 -m tools.capture_client --gadget --remote 127.0.0.1:27042 --token-file $TokenFile --output $Output --seconds $Seconds --stop-file $StopFile @captureOptions
        if ($LASTEXITCODE -ne 0) { throw 'Diagnostic connection failed; see the error above.' }
    }
    finally {
        Pop-Location
    }
}
finally {
    if ($ScoutPreview) {
        & $Adb -s $Serial shell am force-stop com.bandainamcoent.saomdeu
    }
    & $Adb -s $Serial forward --remove tcp:27042
}
) {
                throw 'SAOMD is not running. Launch it first, then rerun this helper.'
            }
            Start-Sleep -Milliseconds 1200
        }
    }

    $captureOptions = @()
    if ($ScoutPreview) { $captureOptions += '--scout-preview' }
    if ($ScoutResultPreview) { $captureOptions += '--scout-result-preview' }
    if ($LiveScout) { $captureOptions += @('--live-scout', '--journal-file', $JournalFile, '--device-profile', $Serial) }
    if ($ArtPage -gt 0) { $captureOptions += @('--art-page', [string]$ArtPage) }
    if ($BannerArtPreview) { $captureOptions += '--banner-art-preview' }
    if ($NativeCodecTest) { $captureOptions += '--native-codec-test' }
    if ($QuestProgressProbe) { $captureOptions += '--quest-progress-probe' }

    Write-Host "Helper root: $HelperRoot"
    Push-Location $HelperRoot
    try {
        & $Python -X utf8 -m tools.capture_client --gadget --remote 127.0.0.1:27042 --token-file $TokenFile --output $Output --seconds $Seconds --stop-file $StopFile @captureOptions
        if ($LASTEXITCODE -ne 0) { throw 'Diagnostic connection failed; see the error above.' }
    }
    finally {
        Pop-Location
    }
}
finally {
    if ($ScoutPreview) {
        & $Adb -s $Serial shell am force-stop com.bandainamcoent.saomdeu
    }
    & $Adb -s $Serial forward --remove tcp:27042
}
